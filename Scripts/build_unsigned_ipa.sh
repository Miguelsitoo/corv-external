#!/usr/bin/env bash
#
# build_unsigned_ipa.sh — compila Corv External sin firma y empaqueta la .ipa
#
#   uso:  bash Scripts/build_unsigned_ipa.sh [Debug|Release]
#
# Notas:
#  - CODE_SIGNING_ALLOWED=NO evita pedir certificados: el resultado es una .ipa SIN firmar,
#    lista para TrollStore o para firmarla aparte con ldid y los entitlements del proyecto.
#  - Requiere macOS con Xcode (o el runner macos del workflow de GitHub Actions).
#
set -euo pipefail

CONFIG="${1:-Release}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUILD="$ROOT/build"
APP_NAME="CorvExternal"
OUT="$ROOT/${APP_NAME}-unsigned.ipa"

echo "==> proyecto: $ROOT"
cd "$ROOT"

if [ ! -d "CorvExternal.xcodeproj" ]; then
  if command -v xcodegen >/dev/null 2>&1; then
    echo "==> generando proyecto con XcodeGen"
    xcodegen generate
  else
    echo "!! falta CorvExternal.xcodeproj y no hay xcodegen (brew install xcodegen)" >&2
    exit 1
  fi
fi

echo "==> limpiando $BUILD"
rm -rf "$BUILD" "$OUT"
mkdir -p "$BUILD"

echo "==> xcodebuild ($CONFIG, sin firma)"
xcodebuild \
  -project CorvExternal.xcodeproj \
  -scheme "$APP_NAME" \
  -configuration "$CONFIG" \
  -sdk iphoneos \
  -destination "generic/platform=iOS" \
  -derivedDataPath "$BUILD/DerivedData" \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  CODE_SIGN_ENTITLEMENTS="CorvExternal/CorvExternal.entitlements" \
  ENABLE_BITCODE=NO \
  build

APP="$BUILD/DerivedData/Build/Products/$CONFIG-iphoneos/$APP_NAME.app"
[ -d "$APP" ] || { echo "!! no se encontró $APP" >&2; exit 1; }

echo "==> empaquetando Payload"
STAGE="$BUILD/ipa"
mkdir -p "$STAGE/Payload"
cp -R "$APP" "$STAGE/Payload/"

# si hay ldid, se firman los entitlements (TrollStore no lo necesita; AltStore sí)
if command -v ldid >/dev/null 2>&1; then
  echo "==> ldid -S sobre el binario (entitlements del proyecto)"
  ldid -S"CorvExternal/CorvExternal.entitlements" "$STAGE/Payload/$APP_NAME.app/$APP_NAME"
else
  echo "==> ldid no está instalado: la .ipa queda SIN firmar"
fi

( cd "$STAGE" && zip -qry "$OUT" Payload )
echo "==> listo: $OUT"
ls -lh "$OUT"
