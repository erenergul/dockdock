#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mode="${MODE:-release}"
args=(-c "$mode")
if [[ "${UNIVERSAL:-0}" == 1 ]]; then
    args+=(--arch arm64 --arch x86_64)
fi
bundle_id=org.dockdock.launcher
default_output=dist/DockDock.app
if [[ "$mode" == debug ]]; then
    bundle_id=org.dockdock.launcher.debug
    default_output=.local/Debug/DockDock.app
fi
app="${OUTPUT:-$default_output}"
identity=-
if [[ -e .local/signing-identity ]]; then
    identity="$(cat .local/signing-identity)"
    if [[ ! "$identity" =~ ^[0-9A-Fa-f]{40}$ ]] ||
        ! security find-identity -v -p codesigning |
            awk '/"Apple Development: / {print $2}' | grep -Fxiq "$identity"; then
        echo "Configured Apple Development identity unavailable. Keeping the existing build." >&2
        exit 1
    fi
fi

# Stage the entire bundle so a build or signing failure leaves the old app intact.
if [[ -L "$app" ]] ||
    [[ -e "$app" && "$(plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist")" != "$bundle_id" ]]; then
    echo "Output must match the selected bundle ID ($bundle_id). Choose another OUTPUT path." >&2
    exit 1
fi
swift build "${args[@]}"
bin="$(swift build "${args[@]}" --show-bin-path)/DockDock"
stage="$(mktemp -d "$PWD/.build/bundle.XXXXXXXX")"
bundle="$stage/DockDock.app"
icons="$stage/DockDock.iconset"
mkdir -p "$bundle/Contents/MacOS" "$bundle/Contents/Resources" "$icons" "$(dirname "$app")"
swift Scripts/Icon.swift "$icons"
iconutil -c icns "$icons" -o "$bundle/Contents/Resources/DockDock.icns"
cp Resources/Info.plist "$bundle/Contents/"
if [[ "$mode" == debug ]]; then
    plutil -replace CFBundleIdentifier -string "$bundle_id" "$bundle/Contents/Info.plist"
    plutil -replace CFBundleName -string "DockDock Debug" "$bundle/Contents/Info.plist"
    plutil -replace CFBundleDisplayName -string "DockDock Debug" "$bundle/Contents/Info.plist"
fi
cp LICENSE "$bundle/Contents/Resources/"
cp "$bin" "$bundle/Contents/MacOS/DockDock"
codesign --force --sign "$identity" --timestamp=none "$bundle"
codesign --verify --strict --all-architectures "$bundle"
lipo -archs "$bundle/Contents/MacOS/DockDock"

if [[ -d "$app" ]]; then
    if ! codesign -dv "$app" 2>&1 | grep -q '^Signature=adhoc$'; then
        Scripts/verify-update.sh "$app" "$bundle"
    fi
    mv "$app" "$stage/previous.backup"
fi
if ! mv "$bundle" "$app"; then
    if [[ -d "$stage/previous.backup" && ! -e "$app" ]]; then
        mv "$stage/previous.backup" "$app"
    fi
    exit 1
fi
echo "$app"
