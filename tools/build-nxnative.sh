#!/bin/sh
set -eu
bin=$(dirname "$(command -v rxc)")
build=${CREXX_BUILD_DIR:-$(cd "$bin/.." && pwd)}
source=${CREXX_SOURCE_DIR:-$(sed -n 's/^CMAKE_HOME_DIRECTORY:INTERNAL=//p' "$build/CMakeCache.txt")}
mkdir -p build
if [ "${1:-}" = host ]; then
    exec "${CC:-cc}" -Wall -O2 -DTOOLS="\"$bin\"" -I"$source/interpreter" src/terminal/nxhost.c -L"$bin" -lcrexxsaa -Wl,-rpath,"$bin" -o build/nxhost
fi
"${CC:-cc}" -fPIC -std=gnu99 -Wall -O2 -DBUILD_DLL -DPLUGIN_ID=rxnxnative -I. -I"$source/rxpa" -I"$build/generated" -c src/terminal/nxnative.c -o build/nxnative.o
