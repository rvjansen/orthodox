#!/bin/sh
# The optional local Python test suite loads the former executable by path.
# Run it from the project root so its relative macro paths still work.
set -eu
test -f test_nx2.py || { echo "Missing local test_nx2.py" >&2; exit 1; }
sed 's|"build/nx2"|"build/nx2-python"|' test_nx2.py | python3 -
