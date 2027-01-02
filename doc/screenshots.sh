#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
sh doc/terminal-figures.sh
ninja build/check
# Place the documentation driver after menu setup in a throwaway host.
awk '
  /^_ = NSDocumentController.shared$/ {
    print
    while ((getline line < "doc/screenshots.swift") > 0) print line
    inserted = 1
    next
  }
  {print}
  END {if (!inserted) exit 1}
' main.swift > build/manual/main.swift
sh tools/compile-nepm.sh -module-cache-path build/cache -import-objc-header keywords.h \
  build/manual/main.swift EPM.swift XHost.swift build/ninja/syntax.a -lc++ \
  -Xlinker -sectcreate -Xlinker __TEXT -Xlinker __info_plist -Xlinker Info.plist -o build/doc-capture
build/doc-capture --smoke --figures
for name in doc/nx2 doc/nx2/images doc/nepm/images docs/screenshots; do
    cp build/manual/captures/"$name"/*.png "$name"/
done
