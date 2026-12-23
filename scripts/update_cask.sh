#!/usr/bin/env bash
set -euo pipefail

VERSION="${1:?Usage: update_cask.sh <version> <sha256>}"
SHA256="${2:?Usage: update_cask.sh <version> <sha256>}"
CASK_PATH="Casks/clipv.rb"

sed -i.bak \
    -e "s/version \".*\"/version \"${VERSION}\"/" \
    -e "s/sha256 \".*\"/sha256 \"${SHA256}\"/" \
    "${CASK_PATH}"
rm -f "${CASK_PATH}.bak"

echo "Updated ${CASK_PATH} to v${VERSION} (${SHA256})"
