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

Eso **solo devuelve datos si la app corre fuera de su sandbox**: instalación tipo
**TrollStore** (`platform-application` + `com.apple.private.security.no-sandbox`, ver
`CorvExternal.entitlements`) o firma con `ldid` metiendo esos permisos. En un sideload normal
(AltStore/Sideloadly) el sistema responde vacío o «permiso denegado»: es el entorno, no el
código. Las mismas cadenas que usa la referencia (`libsystem_containermanager`,
`/var/mobile/Containers/Data/Application`, `MCMMetadataIdentifier`) están en nuestro código.

### 2.1 Cadena de kernel — sin jailbreak (lo que hace 3106 de verdad)

Los entitlements de arriba son el camino de TrollStore. La referencia **3106** no los usa:
arranca un **kernel exploit** (familia DarkSword) y desde ahí reescribe las extensiones del
sandbox de su propio proceso. Corv External replica ese camino en `Kernel/`:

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

Estado en la app: **Settings → Acceso** y la píldora del panel de Features. El intento se lanza
solo al arrancar si no hay contenedor visible, y se puede repetir a mano.

Límite real: los offsets públicos llegan hasta **26.0.x** y no cubren iOS 16.x. Para 26.1+ o 16.x
hacen falta offsets propios (los que 3106 lleva privados).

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

**Instalar**: TrollStore (arrastra el `.ipa`), o `ldid -SCorvExternal/CorvExternal.entitlements`
sobre el binario y volver a empaquetar si necesitas firmar los permisos a mano.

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
    CorvExternal.entitlements    platform-application + no-sandbox (el bypass)
  project.yml                    definición XcodeGen
  Scripts/build_unsigned_ipa.sh  xcodebuild sin firma + empaquetado
  .github/workflows/build-ipa.yml
```

**Nota de verificación**: este entorno es Windows, sin toolchain de Apple, así que el
proyecto no se compiló aquí; se compila y se valida en el runner macOS del workflow (o en un
Mac local). Si algo no compila, dime el error exacto y lo corrijo.
