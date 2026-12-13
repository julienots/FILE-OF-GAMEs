#!/usr/bin/env bash
# Construit casse-cou.apk sans Gradle : aapt2 + javac + d8 + apksigner.
# Usage : ANDROID_SDK=/chemin/sdk ./build_apk.sh [sortie.apk]
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"; game="$(dirname "$here")"
sdk="${ANDROID_SDK:?définir ANDROID_SDK}"; bt="$sdk/build-tools/35.0.0"; jar="$sdk/platforms/android-35/android.jar"
out="${1:-$here/build/casse-cou.apk}"; b="$here/build"
rm -rf "$b/tmp"; mkdir -p "$b/tmp/assets/www" "$b/tmp/gen" "$b/tmp/classes"
# fichiers du jeu (sans les bancs d'essai ni la doc)
( cd "$game" && cp --parents index.html src/*.js vendor/rapier/rapier.mjs $(find vendor/three -name '*.js') "$b/tmp/assets/www/" )
"$bt/aapt2" compile --dir "$here/res" -o "$b/tmp/res.zip"
"$bt/aapt2" link -I "$jar" --manifest "$here/AndroidManifest.xml" -A "$b/tmp/assets" --java "$b/tmp/gen" \
  -o "$b/tmp/base.apk" "$b/tmp/res.zip" -0 wasm
javac --release 8 -nowarn -encoding UTF-8 -cp "$jar" -d "$b/tmp/classes" \
  "$b/tmp/gen/fr/cassecou/jeu/R.java" "$here/src/fr/cassecou/jeu/MainActivity.java" 2>&1 | grep -v "Picked up\|obsolete\|warning" || true
"$bt/d8" --min-api 26 --lib "$jar" --output "$b/tmp" $(find "$b/tmp/classes" -name '*.class')
( cd "$b/tmp" && zip -q -j base.apk classes.dex )
"$bt/zipalign" -f -p 4 "$b/tmp/base.apk" "$b/tmp/aligned.apk"
ks="$here/build/debug.keystore"
[ -f "$ks" ] || keytool -genkeypair -keystore "$ks" -storepass android -keypass android -alias casse-cou \
  -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Casse-Cou, O=Julien" >/dev/null 2>&1
"$bt/apksigner" sign --ks "$ks" --ks-pass pass:android --key-pass pass:android --out "$out" "$b/tmp/aligned.apk"
"$bt/apksigner" verify "$out" && ls -lh "$out"
