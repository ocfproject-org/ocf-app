#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
root=$(cd "$(dirname "$0")/../.." && pwd)
gradle_home=$(cd "$(dirname "${GRADLE_BIN:?Set GRADLE_BIN to the pinned Gradle 9.5.0 executable}")/.." && pwd)
lib="$gradle_home/lib"
stdlib="$lib/kotlin-stdlib-2.3.20.jar"
test -f "$lib/kotlin-compiler-embeddable-2.3.20.jar"
test -f "$stdlib"
out=$(mktemp -d "${TMPDIR:-/tmp}/ocf-bedtime-source-check.XXXXXXXX")
trap 'rm -rf -- "$out"' EXIT
src="$root/android/app/src/main/kotlin/org/ocfproject/ocf/preview"
java -cp "$lib/*" org.jetbrains.kotlin.cli.jvm.K2JVMCompiler \
  -no-stdlib -no-reflect -classpath "$stdlib" -d "$out" \
  "$src/BedtimeCueAudio.kt" "$src/BedtimeLibrarySource.kt" "$src/OcfReminderPlan.kt" \
  "$root/packaging/test/BedtimeLibrarySourceCheck.kt"
java -cp "$out:$stdlib" org.ocfproject.ocf.preview.BedtimeLibrarySourceCheckKt
javac -cp "$out:$stdlib" -d "$out" "$root/packaging/test/BedtimeCueAudioCheck.java"
java -cp "$out:$stdlib" org.ocfproject.ocf.preview.BedtimeCueAudioCheck
