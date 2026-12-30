#!/bin/bash
# Exports the signed APK. Needs Godot 4.5.1 + Android templates, a JDK 17+, and ANDROID_SDK (platform-tools, build-tools).
set -e; cd "$(dirname "$0")/../game"; mkdir -p ../builds
KEY="$PWD/../tools/sideload.keystore" # public sideload key (password "android"). Use your own private key for a store release.
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$KEY" GODOT_ANDROID_KEYSTORE_RELEASE_USER=badsigil GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=android
godot --headless --export-release Android ../builds/BadSigil.apk
