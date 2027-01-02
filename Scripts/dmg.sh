#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
app="${1:-dist/DockDock.app}"
codesign --verify --deep --strict --all-architectures "$app"
version="$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")"
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
[[ "$(plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist")" == "org.dockdock.launcher" ]]
name="DockDock-$version"
mkdir -p .build dist
stage="$(mktemp -d "$PWD/.build/dmg.XXXXXXXX")"
mkdir "$stage/disk"
ditto "$app" "$stage/disk/DockDock.app"
ln -s /Applications "$stage/disk/Applications"
cp LICENSE "$stage/disk/LICENSE.txt"
hdiutil create -volname "DockDock" -srcfolder "$stage/disk" -fs HFS+ -format UDZO "$stage/$name.dmg"
mv "$stage/disk/DockDock.app" "$stage/staged.backup"
if [[ -n "${DEVELOPER_ID:-}" ]];then
    codesign --timestamp --sign "$DEVELOPER_ID" "$stage/$name.dmg"
fi
hdiutil verify "$stage/$name.dmg"
mv "$stage/$name.dmg" "dist/$name.dmg"
echo "dist/$name.dmg"
