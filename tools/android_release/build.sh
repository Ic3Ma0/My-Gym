#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
export PATH="${ANDROID_HOME:-$HOME/Library/Android/sdk}/build-tools/36.0.0:$PATH"
version=$(awk '/^version:/{print $2}' pubspec.yaml)
[[ $version =~ ^([0-9]+\.[0-9]+\.[0-9]+)\+([1-9][0-9]*)$ ]]
name=${BASH_REMATCH[1]}
code=${BASH_REMATCH[2]}
if [[ ${2:-} == --local-test ]]; then
  name=${3:?test version}
  code=${4:?test code}
  [[ $name =~ ^[0-9]+\.[0-9]+\.[0-9]+$ && $code =~ ^[1-9][0-9]*$ ]]
elif [[ $# != 1 ]]; then
  exit 2
fi
out=${1:?Provide a new output directory}
mkdir "$out"
if [[ ${2:-} == --local-test ]]; then touch "$out/LOCAL-TEST-ONLY"; fi
dir=build/app/outputs/flutter-apk
args=(apk --release --no-pub --build-name="$name" --build-number="$code")
verify() {
  local apk=$1 abi=$2 dest=$3
  apksigner verify --print-certs "$apk" > "$out/$abi.cert"
  grep -Fxq 'Signer #1 certificate SHA-256 digest: d9e0ebd88bf04688f94e3a15b9d731dc70fccef9e2523313a14838f3d60dd704' "$out/$abi.cert"
  aapt dump badging "$apk" > "$out/$abi.badging"
  grep -Fq "package: name='app.fortyfivelb.forty_five_lb' versionCode='$code' versionName='$name'" "$out/$abi.badging"
  if grep -q 'application-debuggable' "$out/$abi.badging"; then exit 1; fi
  if [[ $abi == universal ]]; then
    for arch in arm64-v8a armeabi-v7a x86_64; do
      grep '^native-code:' "$out/$abi.badging" | grep -Fq "'$arch'"
    done
  else
    [[ $(awk '/^native-code:/{print NF,$2}' "$out/$abi.badging") == "2 '$abi'" ]]
    cmp "$out/universal.cert" "$out/$abi.cert"
  fi
  cp "$apk" "$out/$dest"
}
flutter build "${args[@]}"
verify "$dir/app-release.apk" universal "My-Gym-$code.apk"
env 'ORG_GRADLE_PROJECT_force-version-code-ignoring-abi=true' flutter build "${args[@]}" --split-per-abi
for arch in arm64-v8a armeabi-v7a x86_64; do
  verify "$dir/app-$arch-release.apk" "$arch" "My-Gym-$code-$arch.bin"
done
(cd "$out"; shasum -a 256 My-Gym-* | tee SHA256; wc -c My-Gym-*)
echo "v$name"
