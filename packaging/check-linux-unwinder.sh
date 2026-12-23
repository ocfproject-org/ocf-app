#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Verify exact bundle link order and exercise a real C++ exception inside a
# native plugin linked into a process with the exact bundled Flutter engine.
set -euo pipefail
bundle=$(realpath -e -- "${1:?usage: check-linux-unwinder.sh FLUTTER_BUNDLE}")
engine="$bundle/lib/libflutter_linux_gtk.so"
runner="$bundle/ocf_preview"
die() { printf 'OCF Linux unwinder: %s\n' "$*" >&2; exit 1; }
[[ -f $engine && -f $runner ]] || die 'Missing exact engine or executable'
exports=$(nm --dynamic --defined-only "$engine") || die 'Cannot inspect engine exports'
grep -Eq '[[:space:]]fl_dart_project_new([@[:space:]]|$)' <<<"$exports" ||
    die 'Engine export table is missing its public entry point'
dynamic=$(readelf --dynamic "$runner") || die 'Cannot inspect runner link order'
first=$(awk '/\(NEEDED\)/ && !first { first=1; print }' <<<"$dynamic")
[[ -n $first ]] || die 'Runner has no readable dynamic dependencies'
link_flags=()
if grep -Eq '[[:space:]]_Unwind_[[:alnum:]_]+' <<<"$exports"; then
    [[ $first == *'[libgcc_s.so.1]'* ]] ||
        die 'Flutter exports _Unwind_* but libgcc_s.so.1 is not the first runner dependency'
    link_flags+=(-Wl,--push-state,--no-as-needed,-lgcc_s,--pop-state)
    echo 'Exact bundled Flutter exports unwind symbols; runner selects GCC unwinder first.'
else
    echo 'Exact bundled Flutter keeps unwind symbols private.'
fi
# The plugin throws and catches in the same C++ function, as in the
# upstream minimal reproduction. Not a mock: both actual ELF binaries
# are loaded into a fresh process with the exact shipped Flutter engine.
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
compiler=${CXX:-clang++}
command -v "$compiler" >/dev/null || die 'C++ compiler is required for native unwinder probe'
cat > "$work/plugin.cc" <<'PROBE'
#include <cstring>
#include <stdexcept>
extern "C" int ocf_unwind_probe() noexcept {
  try {
    throw std::runtime_error("synthetic native unwind");
  } catch (const std::runtime_error& error) {
    return std::strcmp(error.what(), "synthetic native unwind") == 0 ? 0 : 1;
  } catch (...) {
    return 2;
  }
}
PROBE
cat > "$work/runner.cc" <<'PROBE'
extern "C" int ocf_unwind_probe() noexcept;
int main() { return ocf_unwind_probe(); }
PROBE
"$compiler" -O0 -shared -fPIC "$work/plugin.cc" -Wl,-soname,libocf_unwind_probe.so \
    -o "$work/libocf_unwind_probe.so"
"$compiler" -O0 "${link_flags[@]}" "$work/runner.cc" -Wl,--no-as-needed \
    "$engine" "$work/libocf_unwind_probe.so" -Wl,--as-needed \
    "-Wl,-rpath,$bundle/lib" "-Wl,-rpath,$work" -o "$work/probe"
# This does not change the system or app's environment. It also prevents
# inherited preload paths from masking the native regression in the probe.
timeout 15 env -u LD_PRELOAD -u LD_LIBRARY_PATH "$work/probe" ||
    die 'Native plugin exception was not caught with the exact packaged engine'
echo 'Real native plugin caught a C++ exception with the exact Flutter engine.'
