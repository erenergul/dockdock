#!/bin/bash
# Fetch the pinned upstream SDK only when building an update-enabled bundle.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .local/sparkle
cd .local/sparkle
if [[ ! -f package.tar.xz ]];then
    curl -fLsS --proto '=https' --proto-redir '=https' --retry 2 'https://github.com/sparkle-project/Sparkle/releases/download/2.11.2/Sparkle-2.11.2.tar.xz' -o package.tmp
    mv package.tmp package.tar.xz
fi
echo '5bf1bedbee125ed4de7fa2499969976ba5bd8e2a5bd0c2e3a6ad8757178ac528  package.tar.xz' | shasum -a 256 -c -
tar xf package.tar.xz
