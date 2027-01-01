#!/bin/bash
# Check the actual code requirements in both directions before replacing a signed app.
set -euo pipefail
check_identity() {
    local requirement
    codesign --verify --strict --all-architectures "$1"
    requirement="$(codesign -d -r- "$1" 2>&1 | sed -n 's/^.*designated => //p')"
    if [[ -z "$requirement" ]] || ! codesign --verify --strict --all-architectures -R="$requirement" "$2"; then
        echo "Signing identity changed. Existing app was not replaced." >&2
        exit 1
    fi
}
check_identity "$1" "$2"
check_identity "$2" "$1"
echo "Both versions satisfy each other's designated requirement."
