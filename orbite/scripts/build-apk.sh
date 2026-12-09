#!/usr/bin/env bash
# Construit l'APK Android de débogage d'ORBITE (Capacitor 9).
# Prérequis : JDK 21, Android SDK (ANDROID_HOME), Node 24 pour la CLI Capacitor.
# Option : VITE_DEFAULT_SERVER=https://mon-serveur npm run apk  (adresse préremplie dans l'APK).
set -euo pipefail
cd "$(dirname "$0")/.."
: "${ANDROID_HOME:?Définir ANDROID_HOME (chemin du SDK Android)}"
npm run build
# Pas de cache PWA dans l'APK : sw.js devient un service worker d'effacement (voir sw-kill.js).
cp scripts/sw-kill.js dist/sw.js
rm -f dist/registerSW.js
npx cap sync android
echo "sdk.dir=${ANDROID_HOME}" > android/local.properties
(cd android && ./gradlew assembleDebug --no-daemon -q)
mkdir -p release
cp android/app/build/outputs/apk/debug/app-debug.apk release/orbite-debug.apk
echo "APK : $(pwd)/release/orbite-debug.apk"
