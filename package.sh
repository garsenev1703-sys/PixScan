#!/bin/bash
set -eu
cd "$(dirname "$0")"
stage=$(mktemp -d "$PWD/build/installer.XXXXXX")
mkdir "$stage/PixScan"
ditto --noextattr --norsrc PixScan.app "$stage/PixScan/PixScan.app"
ln -s /Applications "$stage/PixScan/Applications"
codesign --verify --strict --all-architectures "$stage/PixScan/PixScan.app"
hdiutil makehybrid -hfs -hfs-volume-name PixScan -o "$stage/raw.dmg" "$stage/PixScan"
hdiutil convert "$stage/raw.dmg" -format UDZO -o "$stage/PixScan-2.2.dmg"
hdiutil verify "$stage/PixScan-2.2.dmg"
cp "$stage/PixScan-2.2.dmg" build/
