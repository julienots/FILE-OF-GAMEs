#!/usr/bin/env bash
# Builds the Android APK without Gradle/AGP (Google's SDK host is not reachable
# from the cloud dev container). Uses Debian/Ubuntu packages:
#   apt-get install android-sdk-platform-23 aapt apksigner zipalign dalvik-exchange
# Usage: ./build-apk.sh [path/to/web/dist]   (default: ../game/dist)
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
DIST="${1:-$HERE/../game/dist}"
SDK="${ANDROID_SDK:-/usr/lib/android-sdk}"
PLATFORM_JAR="$SDK/platforms/android-23/android.jar"
OUT="$HERE/build"
APK_NAME="${APK_NAME:-TheThingInTheWoods.apk}"
KEYSTORE="${KEYSTORE:-$HERE/debug.keystore}"

[ -f "$PLATFORM_JAR" ] || { echo "missing $PLATFORM_JAR"; exit 1; }
[ -f "$DIST/index.html" ] || { echo "missing web build in $DIST (run: cd game && npm run build)"; exit 1; }

rm -rf "$OUT"; mkdir -p "$OUT/classes" "$OUT/apk/assets/www"

echo "[1/6] icon"
python3 "$HERE/make_icon.py" "$OUT/res"
cp -r "$HERE/res/." "$OUT/res/"

echo "[2/6] javac"
javac -source 8 -target 8 -nowarn -bootclasspath "$PLATFORM_JAR" -cp "$PLATFORM_JAR" \
  -d "$OUT/classes" $(find "$HERE/src" -name '*.java') > "$OUT/javac.log" 2>&1 \
  || { cat "$OUT/javac.log"; exit 1; }

echo "[3/6] dex"
dalvik-exchange --dex --min-sdk-version=23 --output="$OUT/apk/classes.dex" "$OUT/classes"

echo "[4/6] resources + assets"
cp -r "$DIST/." "$OUT/apk/assets/www/"
aapt package -f -M "$HERE/AndroidManifest.xml" -S "$OUT/res" -I "$PLATFORM_JAR" \
  -F "$OUT/unsigned.apk" -0 ogg -0 mp3 -0 png -0 glb
( cd "$OUT/apk" && zip -q -r -9 "$OUT/unsigned.apk" classes.dex assets )

echo "[5/6] zipalign"
zipalign -f -p 4 "$OUT/unsigned.apk" "$OUT/aligned.apk"

echo "[6/6] sign"
if [ ! -f "$KEYSTORE" ]; then
  keytool -genkeypair -keystore "$KEYSTORE" -storepass android -keypass android \
    -alias thingwoods -keyalg RSA -keysize 2048 -validity 10000 \
    -dname "CN=Super Essence Studio Debug,O=Super Essence Studio,C=FR" >/dev/null 2>&1
fi
apksigner sign --ks "$KEYSTORE" --ks-pass pass:android --key-pass pass:android \
  --ks-key-alias thingwoods --min-sdk-version 23 --out "$OUT/$APK_NAME" "$OUT/aligned.apk"
apksigner verify --min-sdk-version 23 "$OUT/$APK_NAME"
ls -la "$OUT/$APK_NAME"
echo "OK -> $OUT/$APK_NAME"
