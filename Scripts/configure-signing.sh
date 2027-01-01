#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .local
file=.local/signing-identity
if [[ -e "$file" ]]; then
    echo "A local signing identity is already configured." >&2
    exit 1
fi
identities="$(security find-identity -v -p codesigning |
    awk '/"Apple Development: / {print $2}')"
identity="${1:-$identities}"
if [[ ! "$identity" =~ ^[0-9A-Fa-f]{40}$ ]] || ! grep -Fxiq "$identity" <<< "$identities"; then
    echo "Choose one valid Apple Development certificate using its fingerprint." >&2
    exit 1
fi
umask 077
set -o noclobber
printf '%s\n' "$identity" > "$file"
echo "Local Apple Development signing configured."
