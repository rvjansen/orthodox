#!/bin/sh
# Shared defaults for Make and Ninja. Keep compilation on the normal rxc.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd -P)
case "$1" in
    checkout)
        sibling=$(dirname "$root")/DSL-Syntax-Highlighter
        if [ -f "$sibling/codebuffer/dslsyntax_editor.h" ]; then
            echo "$sibling"
        else
            echo "$root/build/DSL-Syntax-Highlighter"
        fi
        ;;
    parser)
        if [ -n "${NEPM_RXC:-}" ]; then
            command -v "$NEPM_RXC"
        elif [ -x "$root/build/parser/bin/nepm-parser" ]; then
            echo "$root/build/parser/bin/nepm-parser"
        else
            . "$root/tools/crexx-paths.sh"
            if [ -x "$bin/rxc-legacy" ] && "$bin/rxc-legacy" -h 2>&1 | grep -q -- --syntaxhighlight; then
                echo "$bin/rxc-legacy"
            else
                echo "$rxc_path"
            fi
        fi
        ;;
esac
