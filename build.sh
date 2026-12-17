#!/bin/bash
set -eu
cd "$(dirname "$0")"
app="PixScan.app/Contents"
mkdir -p "$app/MacOS" "$app/Resources" build/PixScan.iconset
export CLANG_MODULE_CACHE_PATH="$PWD/build/cache"
swift -module-cache-path "$CLANG_MODULE_CACHE_PATH" Tools/Icon.swift
cp build/PixScan.icns "$app/Resources/"
cp Resources/*.png "$app/Resources/"
cp -R Resources/*.lproj "$app/Resources/"
for arch in arm64 x86_64; do
  swiftc -O -target "$arch-apple-macos14.0" -parse-as-library -module-cache-path "$CLANG_MODULE_CACHE_PATH" *.swift -o "build/PixScan-$arch"
done
lipo -create build/PixScan-arm64 build/PixScan-x86_64 -output "$app/MacOS/PixScan"
cp Info.plist "$app/"
codesign --force -s - "PixScan.app"
codesign --verify --strict "PixScan.app"
