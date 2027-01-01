#!/bin/bash
# Build a source-only archive without developer credentials or local app bundles.
set -euo pipefail
cd "$(dirname "$0")/.."
version="$(plutil -extract CFBundleShortVersionString raw Resources/Info.plist)"
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
name="DockDock-$version-Source"
mkdir -p dist .build
stage="$(mktemp -d "$PWD/.build/source.XXXXXXXX")"
trap 'rm -rf "$stage"' EXIT
mkdir "$stage/$name"
export COPYFILE_DISABLE=1
for path in .github .gitignore Package.swift LICENSE README.md CONTRIBUTING.md Sources Tests Scripts Resources docs; do
    cp -R "$path" "$stage/$name/"
done
rm -f "$stage/$name/docs/yapay-zeka.md"
find "$stage/$name" -name .DS_Store -delete
if find "$stage/$name" \( -type l -o -name '*.app' -o -name '.local' -o -name '*.p12' -o -name '*.pem' -o -name '.env*' -o -name 'signing-identity' \) -print | grep -q .; then
    echo "Unexpected local files in archive" >&2
    exit 1
fi
ditto -c -k --norsrc --keepParent "$stage/$name" "$stage/$name.zip"
unzip -tq "$stage/$name.zip"
mv "$stage/$name.zip" dist/
echo "dist/$name.zip"
