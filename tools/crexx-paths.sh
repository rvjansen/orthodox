# Source from the native builds. A PATH entry may be a symlink to rxc.
rxc_path=$(command -v rxc) || { echo "Missing rxc on PATH" >&2; exit 1; }
rxc_path=$(realpath "$rxc_path")
bin=$(dirname "$rxc_path")
build=${CREXX_BUILD_DIR:-$(dirname "$bin")}
source=${CREXX_SOURCE_DIR:-}
if [ -z "$source" ] && [ -f "$build/CMakeCache.txt" ]; then
    source=$(sed -n 's/^CMAKE_HOME_DIRECTORY:INTERNAL=//p' "$build/CMakeCache.txt")
fi
