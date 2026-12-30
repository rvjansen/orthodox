#!/bin/sh
# Keep Ninja's discovery files stable when the toolchain has not changed.
set -eu
out=build/ninja
mkdir -p "$out"
write_setting() {
    printf '%s' "$2" >"$1.tmp"
    if cmp -s "$1.tmp" "$1"; then
        rm -f "$1.tmp"
    else
        mv "$1.tmp" "$1"
    fi
}
if [ "${1:-}" != native ]; then
    for tool in rxc rxas rxvm; do
        command -v "$tool" >/dev/null || { echo "Missing $tool on PATH" >&2; exit 1; }
    done
    checkout=${DSLSH-$(sh tools/dslsh-config.sh checkout)}
    source=
    if [ -n "$checkout" ]; then
        case "$checkout" in '~/'*) checkout="$HOME/${checkout#??}" ;; esac
        if [ -f "$checkout/codebuffer/dslsyntax_editor.h" ]; then
            source=$(cd "$checkout/codebuffer" && pwd)
        elif [ -n "${DSLSH:-}" ]; then
            echo "DSLSH checkout not found at $checkout" >&2
            exit 1
        fi
    fi
    parser=$(sh tools/dslsh-config.sh parser)
    write_setting "$out/config" "$parser
$source"
    write_setting build/toolpath "$(cd "$(dirname "$(command -v rxvm)")" && pwd)/"
    write_setting build/projectpath "$PWD"
    exit 0
fi

compiler=$(sed -n '1p' "$out/config")
source=$(sed -n '2p' "$out/config")
archive="$out/syntax.a"
printf '%s:' "$archive" >"$archive.d"
set --
if [ -n "$source" ]; then
    key=$(printf '%s' "$source" | cksum | cut -d' ' -f1)
    dir="$out/dslsh-$key"
    cmake -S "$source" -B "$dir" -G Ninja -DDSLSH_BUILD_TESTS=OFF -DDSLSH_INSTALL=OFF -DCMAKE_BUILD_TYPE=Release
    cmake --build "$dir" --target dslsyntax_editor --parallel 4
    /usr/bin/clang -O2 -Wall -isystem "$source" -c dsl.c -o "$out/dsl.o"
    set -- -DHAVE_DSLSH "-DNEPM_RXC=\"$compiler\""
    for file in "$source/CMakeLists.txt" "$source"/*.[ch]; do
        printf " %s" "$(printf %s "$file" | sed 's/ /\\ /g')" >>"$archive.d"
    done
fi
printf '\n' >>"$archive.d"
/usr/bin/clang++ -std=c++17 -Wall -O2 "$@" -c keywords.cpp -o "$out/keywords.o"
set -- "$out/keywords.o"
if [ -n "$source" ]; then set -- "$@" "$out/dsl.o" "$dir/libdslsyntax_editor.a"; fi
/usr/bin/libtool -static -o "$archive" "$@"
