#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
app="dist/DockDock.app"
codesign --verify --strict "$app"
version="$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")"
name="DockDock-$version"
mkdir -p dist
stage="$(mktemp -d "$PWD/.build/archive.XXXXXXXX")"
mkdir -p "$stage/$name/Source"
ditto "$app" "$stage/$name/DockDock.app"
for file in .github .gitignore Package.swift LICENSE README.md CONTRIBUTING.md Sources Tests Scripts Resources docs; do
    cp -R "$file" "$stage/$name/Source/"
done
rm -f "$stage/$name/Source/docs/yapay-zeka.md"
cp LICENSE "$stage/$name/"
ditto -c -k --norsrc --keepParent "$stage/$name" "$stage/$name.zip"
mv "$stage/$name/DockDock.app" "$stage/archived.backup"
mv "$stage/$name.zip" dist/
unzip -tq "dist/$name.zip"
