#!/bin/sh
set -eu
# Pin the tested RXPA fixes from adesutherland/crxcurses#1.
rev=320290279674235fae12c0abd52e62efba903d06
src=${CRXCURSES_SOURCE_DIR:-build/crxcurses-work}
if [ -z "${CRXCURSES_SOURCE_DIR:-}" ]; then
    if [ ! -d "$src" ]; then
        git clone --no-checkout https://github.com/rvjansen/crxcurses.git "$src"
        git -C "$src" checkout --detach "$rev"
    fi
    if [ "$(git -C "$src" rev-parse HEAD)" != "$rev" ]; then
        echo "Expected crxcurses $rev. Set CRXCURSES_SOURCE_DIR to use your checkout." >&2
        exit 1
    fi
fi
bin=$(dirname "$(command -v rxc)")
build=${CREXX_BUILD_DIR:-$(cd "$bin/.." && pwd)}
source=${CREXX_SOURCE_DIR:-$(sed -n 's/^CMAKE_HOME_DIRECTORY:INTERNAL=//p' "$build/CMakeCache.txt")}
if [ ! -f "$source/rxpa/crexxpa.h" ] || [ ! -f "$build/generated/crexx_version.h" ]; then
    echo "Set CREXX_SOURCE_DIR and CREXX_BUILD_DIR to the matching cREXX trees." >&2
    exit 1
fi
cmake -S "$src" -B build/curses-build -DCREXX_SOURCE_DIR="$source" -DCREXX_BUILD_DIR="$build"
cmake --build build/curses-build --target curses
