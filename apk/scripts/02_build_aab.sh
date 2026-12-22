#!/usr/bin/env bash
# Build Basa Jawa Offline AAB for Google Play (targetSdk 36).
# Pipeline: javac -> d8 -> aapt2 --proto-format -> bundletool build-bundle (signed)
# Pola disalin dari katolik-digital-offline/apk/scripts/02_build_aab.sh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SRC_WEB="/storage/emulated/0/Bhs Jawa Offline"
# SDK + bundletool dipakai ulang dari katolik-digital-offline (tanpa download ulang)
SDK="/storage/emulated/0/katolik-digital-offline/apk/sdk"
BT="$SDK/build-tools/34.0.0"
PLAT="$SDK/platforms/android-36/android.jar"
APP="$ROOT/app"
TMP="$ROOT/tmp_aab"
DIST="$ROOT/dist"
BUNDLETOOL="/storage/emulated/0/katolik-digital-offline/apk/tools/bundletool.jar"
KS="$ROOT/keystore.jks"

command -v java javac keytool zip unzip >/dev/null || { echo "missing build tools"; exit 1; }
[ -f "$PLAT" ] || { echo "android-36 platform missing"; exit 1; }
[ -f "$BUNDLETOOL" ] || { echo "bundletool missing"; exit 1; }
[ -f "$KS" ] || { echo "keystore missing"; exit 1; }

TOOLROOT=/tmp/bjtools
if [ ! -x "$TOOLROOT/aapt2" ]; then
  rm -rf "$TOOLROOT"
  mkdir -p "$TOOLROOT"
  cp -r "$BT/." "$TOOLROOT/"
  find "$TOOLROOT" -type f -exec chmod +x {} + 2>/dev/null || true
fi
BT="$TOOLROOT"

QEMU=""
if [ "$(uname -m)" != "x86_64" ]; then
  command -v qemu-x86_64 >/dev/null || { echo "qemu-x86_64 required on this arch"; exit 1; }
  QEMU="qemu-x86_64"
fi

rm -rf "$TMP"
mkdir -p "$TMP/classes" "$TMP/dex" "$TMP/module/manifest" "$TMP/module/dex" "$TMP/module/assets" "$DIST"

echo "==> 0. assets: index.html mandiri (data inline, pola Katolik)"
mkdir -p "$APP/assets"
cp "$SRC_WEB/index.html" "$APP/assets/index.html"
for f in ensiklopedi_data.js; do
  cp "$SRC_WEB/$f" "$APP/assets/$f" 2>/dev/null || true
done
rm -f "$APP/assets/kamus_data.js"
ls -la "$APP/assets/"

echo "==> 1. icon"
python3 "$ROOT/scripts/make_icon.py" --out "$APP/res/drawable/ic_launcher.png"

echo "==> 2. javac (android-36)"
mapfile -d '' JAVA_SRC < <(find "$APP/src" -name '*.java' -print0 | sort -z)
javac -source 1.8 -target 1.8 -nowarn -Xlint:-options \
      -bootclasspath "$PLAT" \
      -d "$TMP/classes" "${JAVA_SRC[@]}"

echo "==> 3. d8 (dex)"
mapfile -t DEX_CLS < <(find "$TMP/classes" -name '*.class' | sort)
"$BT/d8" --release --lib "$PLAT" --min-api 24 \
    --output "$TMP/dex" "${DEX_CLS[@]}"
ls -la "$TMP/dex/classes.dex"

echo "==> 4. aapt2 link --proto-format (targetSdk 36, vc12/2.1)"
$QEMU "$BT/aapt2" compile --dir "$APP/res" -o "$TMP/res.zip"
$QEMU "$BT/aapt2" link --proto-format -o "$TMP/base.zip" -I "$PLAT" \
    --manifest "$APP/AndroidManifest.xml" \
    -R "$TMP/res.zip" \
    --min-sdk-version 24 --target-sdk-version 36 \
    --version-code 12 --version-name 2.1 \
    --auto-add-overlay

echo "==> 5. module layout"
( cd "$TMP" && unzip -o -q base.zip )
cp "$TMP/AndroidManifest.xml" "$TMP/module/manifest/AndroidManifest.xml"
cp "$TMP/resources.pb" "$TMP/module/resources.pb"
cp -r "$TMP/res" "$TMP/module/res"
cp "$TMP/dex/classes.dex" "$TMP/module/dex/classes.dex"
cp "$APP/assets/index.html" "$TMP/module/assets/index.html"
cp "$APP/assets/ensiklopedi_data.js" "$TMP/module/assets/ensiklopedi_data.js" 2>/dev/null || true
( cd "$TMP/module" && zip -r -q "$TMP/base_module.zip" . )
ls -la "$TMP/base_module.zip"

echo "==> 6. bundletool build-bundle + jarsigner (upload key)"
rm -f "$DIST/BasaJawa-Offline-v2.1.aab"
java -jar "$BUNDLETOOL" build-bundle \
    --modules="$TMP/base_module.zip" \
    --output="$DIST/BasaJawa-Offline-v2.1.aab"
jarsigner -keystore "$KS" -storepass basajawa123 -keypass basajawa123 \
    "$DIST/BasaJawa-Offline-v2.1.aab" basajawa
jarsigner -verify "$DIST/BasaJawa-Offline-v2.1.aab" | head -3

echo "==> 7. verify"
java -jar "$BUNDLETOOL" validate --bundle="$DIST/BasaJawa-Offline-v2.1.aab"
java -jar "$BUNDLETOOL" dump manifest --bundle="$DIST/BasaJawa-Offline-v2.1.aab" | grep -E "versionCode|versionName|targetSdk|minSdk|package=" | head -8
ls -la "$DIST/BasaJawa-Offline-v2.1.aab"
echo "AAB_BUILD_OK"
