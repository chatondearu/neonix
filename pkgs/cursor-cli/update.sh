#!/usr/bin/env nix-shell
#!nix-shell -i bash -p curl jq coreutils nix
# shellcheck shell=bash
set -euo pipefail

cd -- "$(dirname "${BASH_SOURCE[0]}")"

VERSION=$(curl -fsSL https://x.ai/cli/unified/latest | tr -d '\r' | head -n1 | tr -d '[:space:]')
if [[ ! "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "Could not read unified latest version (got: ${VERSION})" >&2
  exit 1
fi

CURRENT=$(jq -r '.version' sources.json 2>/dev/null || echo "")
CURRENT_HASH=$(jq -r '.hash // empty' sources.json 2>/dev/null || echo "")

ASSET_URL="https://x.ai/cli/unified/agent-host-${VERSION}-linux-x86_64"

if [[
  "$VERSION" == "$CURRENT"
  && -n "$CURRENT_HASH"
  && "$CURRENT_HASH" != "null"
]]; then
  echo "Already up to date ($VERSION)"
  exit 0
fi

echo "Updating to $VERSION"
echo "URL: $ASSET_URL"

{ read -r hash; read -r _path; } < <(nix-prefetch-url --print-path "$ASSET_URL")
SRI=$(nix-hash --type sha256 --to-sri "$hash")

echo "Hash: $SRI"

jq -n --arg v "$VERSION" --arg hash "$SRI" \
  '{version: $v, hash: $hash}' > sources.json
