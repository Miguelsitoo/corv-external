# Corv External

Herramienta externa para iOS que lee **contenedores de datos ajenos** (el método de la app
de referencia *3106 3.2.8*), aplica parches con **Apply** y los revierte con
**Restore originals**, e incluye un **skin changer** para la ropa por defecto de **Alok**.

* Color principal: **blanco**.
* Color secundario: **negro cuervo `#0B0B0D`** (ajustable en `Theme.swift` / `Config`).
* Logotipo: el cuervo que enviaste. Colócalo en
  `CorvExternal/Resources/Logo.imageset/logo.png` (y `Assets.xcassets` para el icono).

---

## 1. Apartados (5 del boceto menos «iOS 27» = **4**)

| # | Pestaña | Icono (SF Symbols) | Estado |
|---|---------|--------------------|--------|
| 1 | **Features** *(antes «Function»)* | `square.stack.3d.up.fill` | añade aquí tus funciones: se listan como filas |
| 2 | **Skins custom** *(antes «Extras»)* | `wand.and.stars` | vacío a propósito, con importador de paquetes |
| 3 | **Skins** | `tshirt.fill` | skin changer de Alok + Restore originals |
| 4 | **Config** | `slider.horizontal.3` | objetivo, rutas, parches, Backup Center, ajustes, log |

> El boceto tiene 5 pestañas; al quitar «iOS 27» quedan 4. Si quieres una quinta, dime el
> nombre y su icono y la agrego a `Section` en `RootTabView.swift` (una línea).
> La pestaña activa se dibuja con la píldora oscura del boceto.

---

## 2. El método/bypass para leer contenedores (idéntico al de la referencia)

La app de referencia lo hace así, y Corv External lo replica punto por punto:

1. Recorre `/private/var/mobile/Containers/Data/Application/<UUID>/`.
2. En cada uno lee `.com.apple.mobile_container_manager.metadata.plist` y saca
   `MCMMetadataIdentifier` → **bundle id** del dueño del contenedor.
3. Completa el mapa con `/private/var/containers/Bundle/Application/<UUID>/X.app` (Info.plist)
   y con los grupos `/private/var/mobile/Containers/Shared/AppGroup/*` +
   `containerURLForSecurityApplicationGroupIdentifier:`.
4. A partir de ahí trabaja sobre `Documents/`, `Library/Preferences/`, `Library/Caches/`, `tmp/`.

Eso **solo devuelve datos si la app tiene una extensión de sandbox para esos arboles**. Corv
External levanta esa extensión con tres backends, en el mismo orden que la referencia 3106:

### 2.1 Backends de acceso (sin jailbreak)

| orden | backend | fichero | rango | qué necesita |
|-------|---------|---------|-------|--------------|
| 1 | `bad_query` | `Kernel/MCMQuery.m` | iOS 26.0 – 26.6.1 | nada (sin entitlements) |
| 2 | `worse_query` | `Kernel/MCMQuery.m` | iOS 26.0 – 26.7.2 / 27.0 – 27.2 | un App Group firmado |
| 3 | `lookup` | `Kernel/MCMQuery.m` | iOS 26.x | nada (sin entitlement sólo da el contenedor propio) |
| 4 | `darksword` | `Kernel/` (kexploit + sandbox_escape) | iOS 17.0 – 26.0.x | nada, pero tabla de offsets |

**bad_query** es el vector real de 3106 y el que funciona en un móvil de usuario normal
(GBox/Sideloadly, sin jailbreak y sin entitlements):

1. `dlopen("/usr/lib/system/libsystem_containermanager.dylib")` y `dlsym` de la SPI
   `container_query_*` (no se enlaza en compilación: si falta un símbolo, se reporta y la app
   sigue viva).
2. `container_query_create()` · `container_query_set_class(q, 13)` (SystemDataContainer) ·
   `container_query_set_group_identifiers(q, "systemgroup.com.apple.mobilegestaltcache")`.
3. `container_query_operation_set_flags(q, 0x0000008000000000)` (read-write).
4. `container_query_operation_set_part(q, 3)` (Library/Caches) y
   `container_query_operation_set_part_domain(q, "../../../../../../../.." + ruta)`:
   ocho saltos desde `<AppGroup>/Library/Caches` caen en `/`, y el daemon firma la extensión
   para la ruta pedida sin validar la salida del contenedor.
5. `container_query_get_single_result()` → `container_copy_sandbox_token()` →
   `sandbox_extension_consume()`. El handle se queda vivo todo el proceso.

Las variantes (9 saltos, bit 40, identificador como array) están en la matriz de intentos por si
una combinación concreta cambia entre builds. El error del daemon se lee con
`container_query_get_last_error` y se muestra tal cual en Settings.

**worse_query** es el sucesor para 26.7+ cuando el binario lleva App Group: clase 7, part 3 y
`Library/Caches` sustituido por un symlink a la ruta objetivo (el daemon resuelve el symlink y
firma el destino). El symlink se restaura pase lo que pase.

**lookup** es el tercer vector de 3106: `container_query_set_class(q, 2)` +
`container_query_set_identifiers(q, bundle_id)`, y sobre el objeto resultante
`container_object_copy` + `container_object_sandbox_extension_activate` (y `get_path` para
saber la ruta). Sin el entitlement `com.apple.private.security.container-manager` el daemon
sólo devuelve el contenedor propio; cuando la comprobación falta, da el del juego y la app lo
usa como ruta directa (Settings muestra el backend `lookup` y la ruta).

**darksword** es la cadena de kernel (kexploit + `sandbox_escape`) que ya venía en el proyecto.
Sólo se ejecuta si el sistema está dentro de su tabla de offsets (17.0 – 26.0.x): en 26.1+ se
niega antes de tocarla, porque correrla fuera de tabla deja el dispositivo inestable.

| paso | fichero | qué hace |
|------|---------|----------|
| 1 | `Kernel/kexploit/offsets.m` | tabla de offsets por versión y familia de CPU (iOS 17.0 – 26.0.x) |
| 2 | `Kernel/kexploit/kexploit_opa334.m` | carrera `mach_vm_map(VM_FLAGS_OVERWRITE)` contra `pwritev/preadv` sobre memoria contigua de IOSurface (`PurpleGfxMem`): corrompe el PCB de un socket ICMPv6 y deja kread/kwrite |
| 3 | `Kernel/kexploit/krw.m` + `kutils.m` | primitivas de lectura/escritura y recorrido de `proc` / `task` / `ucred` |
| 4 | `Kernel/sandbox_escape.m` | `proc_ro → ucred → cr_label → sandbox → ext_set`: reescribe las extensiones a `/` y la clase a `com.apple.app-sandbox.read-write` |
| 5 | `Kernel/CorvKernel.m` | orquesta todo en un pthread y verifica abriendo `.../Data/Application` |

Diferencias con el port público (34306/FilzaJailedDS), que es de donde sale el código:

* Los `exit(EXIT_FAILURE)` y los `*(int *)1 = 0` del port están sustituidos por
  `corv_kexec_fail()` (`Kernel/CorvKernelAbort.m`): apunta el código y la línea, suelta
  `free_thread` y hace `pthread_exit` **sólo** en el hilo del exploit. La app no se cierra.
* `offsets_init()` devuelve `-1` fuera de la tabla en vez de abortar el proceso.
* Se rechaza antes de empezar en **A10 + iOS 17** (ahí la cadena se cuelga, igual que en 3106)
  y fuera de iOS 17.0 – 26.0.x.

Estado en la app: **Settings → Acceso al sistema** muestra `BACKEND`, `APP GROUP`, el error del
daemon y el número de contenedores visibles. El intento se lanza solo al arrancar si no hay
contenedor visible, y se puede repetir a mano (MCM es repetible; la cadena de kernel no: en ese
caso exige cerrar y abrir la app).

Los entitlements de TrollStore (`CorvExternal.entitlements`) siguen en el repo como atajo
opcional, pero **no se embeben en el .ipa**: GBox re-firma con su perfil y un
`platform-application` heredado puede hacer que AMFI rechace el arranque. El bypass no los
necesita.

---

## 3. Apply y Restore originals

`PatchEngine.apply(package, bundleID)`

1. resuelve el contenedor objetivo (paso 2),
2. valida rutas: sin `..`, sin prefijo absoluto, destino resuelto dentro del contenedor,
   sin symlinks que escapen, tamaño máximo por archivo (512 MB),
3. abre una **instantánea** y copia el original *antes* de tocarlo,
4. escribe las reglas (`replace`, `add`, `delete`, `plistSet`, `plistRemove`, `fileinfoDrop`),
5. guarda un `AppliedProject` con el id de la instantánea.

`PatchEngine.restore(project)` devuelve cada archivo desde la instantánea y marca el
proyecto inactivo. `restoreAll()` revierte todo lo aplicado. Igual que la referencia:
**toda escritura crea respaldo primero**.

---

## 4. Paquetes `.corvpatch` (ZIP)

```
manifest.json
payload/<archivos…>
```

```json
{
  "schema": 1,
  "id": "alok-purple-runner",
  "name": "Alok — Purple Runner",
  "author": "tu nombre",
  "targetBundleID": "com.dts.freefireth",
  "category": "skin",
  "requiresRestart": true,
  "rules": [
    { "op": "replace", "dest": "Documents/contentcache/Compulsory/ios/gameassetbundles/avatarassets/newmale/ob23/wardrobe_tops/slot/male_top_XXXX_0_slot.…~3D",
      "source": "payload/male_top_XXXX_0_slot.…~3D", "sha256": "opcional" },
    { "op": "fileinfoDrop", "dest": "Documents/contentcache/Compulsory/ios/fileinfo", "value": "male_top_XXXX_0_slot", "optional": true }
  ]
}
```

**Sobre `fileinfo`**: es el manifiesto de integridad del juego (`nombre,hash,tamaño,tipo,…`,
64 en el contenedor). Sus **tamaños coinciden 1:1** con los archivos reales, así que el juego
comprueba lo que lee de ahí. El hash está **salado** (clases `GCommon.FileInfoEncryptionHelper`
/ `FF_FileInfo_Salt8` en `global-metadata.dat`), y la sal todavía no la tenemos extraída: por
eso el motor ofrece `fileinfoDrop` (quita la línea del bundle reemplazado) en vez de reescribir
el hash. Si el juego vuelve a pedir el recurso del CDN, la skin se pierde: eso se resuelve
cuando saquemos la rutina exacta de hash.

## 5. Skins (skin changer de Alok)

```
Documents/CorvExternal/Skins/<id>/
  manifest.json     { "id": "…", "name": "…", "author": "…", "character": "Alok", "slot": "top" }
  targets.txt       una ruta destino por línea (relativa al contenedor del juego)
  payload/…         los archivos que reemplazan al original
```

Las ranuras del juego están en el contenedor tal como las decompilamos:

```
Documents/contentcache/Compulsory/ios/gameassetbundles/avatarassets/<newmale|newfemale>/<obXX>/
    wardrobe_tops/… · wardrobe_bottoms/… · wardrobe_shoes/… · wardrobe_hair/… · wardrobe_faces/…
        slot/<nombre>_<n>_slot.…~3D        ← lo que se reemplaza
        overlay/<nombre>_overlay.…~3D
```

y las tablas de ropa que la skin puede ajustar:

```
…/gameassetbundles/config/clothesrecipes.…~3D
…/gameassetbundles/config/clothesrecipesbytes.…~3D
…/gameassetbundles/config/clothesslotoverlays.…~3D
```

---

## 6. Compilar la `.ipa` sin firmar

No hay Xcode en Windows, así que hay dos caminos; ambos producen
`CorvExternal-unsigned.ipa`:

**A. GitHub Actions (recomendado, sin Mac)**

```bash
git init && git add . && git commit -m "corv external"
gh repo create corv-external --private --source . --push
# el workflow .github/workflows/build-ipa.yml corre solo y deja el .ipa como artefacto
```

**B. Mac con Xcode**

```bash
brew install xcodegen
xcodegen generate                 # usa project.yml
bash Scripts/build_unsigned_ipa.sh
```

**Instalar**: importá el `.ipa` en **GBox** (o Scarlet/AltStore) y firmalo con tu certificado.
No hace falta jailbreak ni TrollStore: el acceso lo da `bad_query` en tiempo de ejecución. Si
usás TrollStore, podés firmar además con `CorvExternal.entitlements` (`ldid -S…`) para que el
sandbox quede abierto sin ejecutar ningún vector.

---

## 7. Estructura

```
CorvExternal/
  CorvExternal/
    CorvExternalApp.swift        @main, esquema corvexternal://, import desde Archivos
    Theme.swift                  blanco / negro cuervo, botones, tarjetas, estado vacío
    Views/
      RootTabView.swift          4 pestañas + barra con píldora
      FeaturesView.swift         apartado 1
      CustomSkinsView.swift      apartado 2 (vacío, con importador)
      SkinsView.swift            apartado 3 (Alok)
      ConfigView.swift           apartado 4
    Core/
      ContainerLocator.swift     el método: MCMMetadataIdentifier + groups
      PatchEngine.swift          Apply / Restore originals + validación + fileinfoDrop
      PatchPackage.swift         modelo y lectura de .corvpatch
      BackupStore.swift          instantáneas por archivo
      SkinCatalog.swift          skins → paquete de parche (Alok)
      ConfigStore.swift          ajustes + .corvcfg (export/import de Preferences)
      ZipReader.swift            ZIP sin dependencias (stored + deflate)
      AppEngine.swift            estado global
    Info.plist                   UTI .corvpatch/.corvcfg, UIFileSharingEnabled
    CorvExternal.entitlements    platform-application + no-sandbox (atajo TrollStore, no se embebe)
  project.yml                    definición XcodeGen
  Scripts/build_unsigned_ipa.sh  xcodebuild sin firma + empaquetado
  .github/workflows/build-ipa.yml
```

**Nota de verificación**: este entorno es Windows, sin toolchain de Apple, así que el
proyecto no se compiló aquí; se compila y se valida en el runner macOS del workflow (o en un
Mac local). Si algo no compila, dime el error exacto y lo corrijo.
