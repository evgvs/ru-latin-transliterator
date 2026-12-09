#!/bin/sh
set -eu

cd -- "$(dirname -- "$0")"
module_cache=$(mktemp -d "${TMPDIR:-/tmp}/gost-hotkey.XXXXXXXX")
trap 'rm -rf -- "$module_cache"' EXIT
app="GOST Transliterator.app"
mkdir -p "$app/Contents/MacOS"
swiftc -O -module-cache-path "$module_cache" \
    main.swift Selection.swift Transliteration.swift -o "$app/Contents/MacOS/gost-hotkey"
cp Info.plist "$app/Contents/Info.plist"
codesign --force --sign - "$app"
