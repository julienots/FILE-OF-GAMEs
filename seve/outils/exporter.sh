#!/bin/bash
# Fabrique build/Seve.apk signé. La clé vit hors du dépôt, dans ~/.seve (seve.jks + mdp).
cd "$(dirname "$0")/.."; mkdir -p build
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH=~/.seve/seve.jks GODOT_ANDROID_KEYSTORE_RELEASE_USER=seve GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$(cat ~/.seve/mdp)"
godot --headless --export-release Android build/Seve.apk 2>&1 | grep -E "ERROR|WARN|rror" ; ls -la build/Seve.apk
