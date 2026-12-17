#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
export PATH="${ANDROID_HOME:-$HOME/Library/Android/sdk}/build-tools/36.0.0:$PATH"
version=$(awk '/^version:/{print $2}' pubspec.yaml)
[[ $version =~ ^([0-9]+\.[0-9]+\.[0-9]+)\+([1-9][0-9]*)$ ]]
name=${BASH_REMATCH[1]}
code=${BASH_REMATCH[2]}
out=${1:?Provide a new output directory}
mkdir "$out"
flutter build apk --release --no-pub --build-name="$name" --build-number="$code"
apk=build/app/outputs/flutter-apk/app-release.apk
apksigner verify --print-certs "$apk" > "$out/certificate.txt"
grep -Fxq 'Signer #1 certificate SHA-256 digest: d9e0ebd88bf04688f94e3a15b9d731dc70fccef9e2523313a14838f3d60dd704' "$out/certificate.txt"
aapt dump badging "$apk" > "$out/badging.txt"
grep -Fq "package: name='app.fortyfivelb.forty_five_lb' versionCode='$code' versionName='$name'" "$out/badging.txt"
if grep -q 'application-debuggable' "$out/badging.txt"; then exit 1; fi
cp "$apk" "$out/My-Gym-$code.apk"
(cd "$out"; shasum -a 256 "My-Gym-$code.apk" | tee SHA256)
echo "v$name"
