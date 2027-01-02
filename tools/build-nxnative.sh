#!/bin/sh
set -eu
. "$(dirname "$0")/crexx-paths.sh"
mkdir -p build
if [ "${1:-}" = host ]; then
    exec "${CC:-cc}" -Wall -O2 -DTOOLS="\"$bin\"" -I"$source/interpreter" src/terminal/nxhost.c -L"$bin" -lcrexxsaa -Wl,-rpath,"$bin" -o build/nxhost
fi
"${CC:-cc}" -fPIC -std=gnu99 -Wall -O2 -include tools/nx2-manifest.h -DBUILD_DLL -DPLUGIN_ID=rxnxnative -I. -I"$source/rxpa" -I"$build/generated" "$@" -c src/terminal/nxnative.c -o build/nxnative.o
