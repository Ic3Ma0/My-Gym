#!/bin/bash
set -eu
cd "$(dirname "$0")/../.."
lib=$(find "${GRADLE_USER_HOME:-$HOME/.gradle}/wrapper/dists" -path '*/lib/kotlin-compiler-embeddable-*.jar' | sort | tail -1)
lib=$(dirname "${lib:?Run the Android build first}")
stdlib=$(find "$lib" -maxdepth 1 -name 'kotlin-stdlib-[0-9]*.jar' | head -1)
out=$(mktemp -d)
trap 'rm -f "$out/test.jar"; rmdir "$out"' EXIT
java -cp "$lib/*" org.jetbrains.kotlin.cli.jvm.K2JVMCompiler -no-stdlib -no-reflect -cp "$stdlib" \
  android/app/src/main/kotlin/app/fortyfivelb/forty_five_lb/UpdateSources.kt \
  android/app/src/main/kotlin/app/fortyfivelb/forty_five_lb/UpdateDownload.kt \
  android/app/src/test/kotlin/app/fortyfivelb/forty_five_lb/UpdateDownloadTest.kt -d "$out/test.jar"
java -cp "$out/test.jar:$stdlib" app.fortyfivelb.forty_five_lb.UpdateDownloadTestKt
