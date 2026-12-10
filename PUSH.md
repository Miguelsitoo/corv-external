# PUSH — de este ZIP a la `.ipa` en 4 pasos (desde el teléfono también sirve)

No hace falta Mac ni Xcode en tu PC: el `.ipa` lo produce el runner de GitHub Actions
(macOS), y vos lo firmás con GBox.

## 1. Subir el proyecto a un repo

Desde el teléfono, en GitHub:

1. **New repository** → nombre `corv-external` → **Private** → Create.
2. **Add file ▸ Upload files** → subí todo el contenido de este ZIP
   (importante: la carpeta **`.github/`** con `workflows/build-ipa.yml`).
3. **Commit changes**.

Desde una PC con git es lo mismo:

```bash
unzip CorvExternal-src.zip -d corv-external && cd corv-external
git init && git add . && git commit -m "Corv External"
git branch -M main
git remote add origin https://github.com/<tu-usuario>/corv-external.git
git push -u origin main
```

## 2. Esperar el build

Al hacer push, el workflow **build-ipa** corre solo (pestaña **Actions**).
Tarda ~4–6 minutos la primera vez. Si querés dispararlo a mano: **Actions ▸ build-ipa ▸ Run workflow**.

## 3. Bajar la `.ipa`

En la corrida terminada: **Artifacts ▸ CorvExternal-unsigned-ipa** → descargás
`CorvExternal-unsigned.ipa`.

## 4. Firmar con GBox

1. Abrí GBox → **Sign / 签名** → elegí el `.ipa`. 
2. Si el firmador permite meter **entitlements**, pegá el XML de
   `CorvExternal/CorvExternal.entitlements` (son los permisos con los que se leen
   contenedores ajenos: `platform-application` + `com.apple.private.security.no-sandbox`).
   Si no lo permite, la app igual abre, pero el catálogo de contenedores saldrá vacío.
3. Firmá e instalá. Al abrir, en **Config** debe aparecer la lista de apps con contenedor
   visible; ahí elegís `com.dts.freefireth`.

---

## Si el build falla

Pegame el fragmento del log de Actions con el error (sale en rojo, unas 15 líneas) y lo
corrijo en el mismo día. Los puntos más probables: un símbolo de SwiftUI mal nombrado en los
`View`, o el `project.yml` pidiendo un `Assets.xcassets` que aún no tenga `icon-1024.png`.
Si todavía no tenés el icono, el build avisa pero no falla; el cuervo va en
`CorvExternal/Assets.xcassets/AppIcon.appiconset/icon-1024.png`.

## Nota sobre el entorno

Esta PC es Windows sin toolchain de Apple (sin `swiftc`, sin SDK de iPhoneOS, sin Xcode, sin
distro Linux para theos), así que el binario Mach-O no se puede producir acá: el proyecto se
entrega como fuente y la compilación la hace el runner macOS. Es el único paso que no puedo
ejecutar yo en tu máquina.
