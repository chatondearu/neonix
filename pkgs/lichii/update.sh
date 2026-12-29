#!/usr/bin/env nix-shell
#!nix-shell -i bash -p curl jq coreutils nix
# shellcheck shell=bash
# Pin the latest stable (non-nightly) release.
set -euo pipefail

cd -- "$(dirname "${BASH_SOURCE[0]}")"

release=$(curl -fsSL "https://api.github.com/repos/zortos293/Lichii/releases/latest")
tag=$(jq -r '.tag_name' <<< "$release")
version=$(jq -r '.name | ltrimstr("Lichii ")' <<< "$release")

[[ "$tag" =~ ^build-[0-9]+$ ]] || { echo "Unexpected tag: $tag" >&2; exit 1; }
[[ "$version" =~ ^[0-9]+(\.[0-9]+)+$ ]] || { echo "Unexpected release name: $version" >&2; exit 1; }
[[ "$tag" == "$(jq -r '.tag' sources.json)" ]] && { echo "Already up to date ($version)"; exit 0; }

url="https://github.com/zortos293/Lichii/releases/download/$tag/lichii-linux-x86_64.AppImage"
hash=$(nix-prefetch-url "$url")
sri=$(nix-hash --type sha256 --to-sri "$hash")

jq -n --arg v "$version" --arg t "$tag" --arg h "$sri" \
  '{version: $v, tag: $t, hash: $h}' > sources.json
echo "Updated to $version ($tag)"
