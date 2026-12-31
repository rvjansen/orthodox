#!/bin/sh
# Arguments are the same syntax objects and archives used by rxnxnative.
set -eu
. "$(dirname "$0")/crexx-paths.sh"
out=build/forge
mkdir -p "$out"
curses=${CRXCURSES_SOURCE_DIR:-build/crxcurses-work}
# Without BUILD_DLL, crexxpa.h registers each provider at process startup.
compile_provider() {
    "${CC:-cc}" -std=gnu99 -O2 -I. -I"$source/rxpa" -I"$build/generated" \
        -DPLUGIN_ID="$1" -c "$2" -o "$out/$1.o"
    ar rcs "$out/$1.a" "$out/$1.o"
}
compile_provider rxcurses "$curses/rxcurses.c"
compile_provider rxnxnative src/terminal/nxnative.c
ln -sf ../curses-build/rxcurses.rxplugin "$out/rxcurses.rxplugin"
ln -sf ../rxnxnative.rxplugin "$out/rxnxnative.rxplugin"
"$bin/rxforge" --provider-path "$PWD/$out;$bin/providers" --emit-obj --package-symbol rxforge_pkg_nx2b -o "$out/editor.o" build/nx2b.rxbin
"${CC:-cc}" -Wall -O2 -I"$source/interpreter" -c src/terminal/macmain.c -o "$out/main.o"
"${CXX:-c++}" -o "$out/nx2" "$out/main.o" "$out/editor.o" "$out/rxcurses.o" \
    "$out/rxnxnative.o" "$@" -lncurses -lform -L"$bin" -lrxstdlib_forge \
    -lrxvml -lrxpashim -lrxvmplugin -lrxvmref -lrxvmmemory -lrxbin -lplatform \
    "$bin/rxvm_mc_decimal_manual.a" -ldecnumber -lavl_tree -lrxpa -lm \
    -framework Network -framework Security -framework CoreFoundation \
    -Wl,-force_load,"$bin/providers/rxfs.a"
mv "$out/nx2" build/nx2
