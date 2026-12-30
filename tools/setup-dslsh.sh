#!/bin/sh
# Build the editor service separately from the cREXX installation on PATH.
set -eu
. "$(dirname "$0")/crexx-paths.sh"
if [ ! -f "$source/compiler/legacy.cmake" ]; then
    echo "Set CREXX_SOURCE_DIR to the matching cREXX source tree with rxc-legacy." >&2
    exit 1
fi
checkout=${DSLSH:-$(sh tools/dslsh-config.sh checkout)}
if [ -z "${DSLSH:-}" ] && [ ! -f "$checkout/codebuffer/dslsyntax_editor.h" ]; then
    checkout="$PWD/build/DSL-Syntax-Highlighter"
    rev=0ea4db815abd55cdc5db4a5c41539d7d920e9cb3
    git clone --no-checkout https://github.com/adesutherland/DSL-Syntax-Highlighter.git "$checkout"
    git -C "$checkout" checkout --detach "$rev"
fi
checkout=$(cd "$checkout" && pwd)
cmake -G Ninja -S "$source" -B build/parser -DCMAKE_BUILD_TYPE=Release \
    -DCREXX_BUILD_LEGACY_RXC=ON -DENABLE_PARSER_MODE=ON \
    -DDSLSH_LOCAL_DIR="$checkout"
cmake --build build/parser --target rxc-legacy --parallel 4
build/parser/bin/rxc-legacy -h 2>&1 | grep -- --syntaxhighlight

# A parser-only build has no compiler exit VM libraries. Keep the setting
# scoped to highlighting, leaving regular compilation and macros alone.
cat >build/parser/bin/nepm-parser <<'SCRIPT'
#!/bin/sh
export RXCP_DISABLE_EXIT=1
exec "$(dirname "$0")/rxc-legacy" "$@"
SCRIPT
chmod +x build/parser/bin/nepm-parser
