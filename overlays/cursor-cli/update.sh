#! /usr/bin/env nix-shell
#! nix-shell -i bash -p curl jq nix
# shellcheck shell=bash
set -euo pipefail

ROOT="$(dirname "$(readlink -f "$0")")"
cd "$ROOT"

# Installer embeds the current release as lab/YYYY.MM.DD-<commit>/
release="$(curl -fsSL https://cursor.com/install | grep -oP 'lab/\K[^/]+' | head -n1)"

if [[ ! "$release" =~ ^([0-9]{4})\.([0-9]{2})\.([0-9]{2})-[a-f0-9]+$ ]]; then
  echo "ERROR: unexpected cursor-cli release format: ${release}" >&2
  exit 1
fi

version="0-unstable-${BASH_REMATCH[1]}-${BASH_REMATCH[2]}-${BASH_REMATCH[3]}"
old_version="$(jq -r '.version' sources.json)"

if [[ "${UPDATE_NIX_OLD_VERSION:-$old_version}" == "$version" ]]; then
  echo "Already up to date!"
  exit 0
fi

# Nixpkgs system attr → download path segment
declare -A platforms=(
  [x86_64-linux]=linux/x64
  [aarch64-linux]=linux/arm64
  [aarch64-darwin]=darwin/arm64
)

sources="{}"
for system in "${!platforms[@]}"; do
  url="https://downloads.cursor.com/lab/${release}/${platforms[$system]}/agent-cli-package.tar.gz"
  hash="$(nix-hash --to-sri --type sha256 "$(nix-prefetch-url "$url")")"
  sources="$(jq --arg system "$system" --arg url "$url" --arg hash "$hash" \
    '. + {($system): {url: $url, hash: $hash}}' <<<"$sources")"
done

jq -n --arg version "$version" --argjson sources "$sources" \
  '{version: $version, sources: ($sources | to_entries | sort_by(.key) | from_entries)}' \
  >sources.json

echo "Updated cursor-cli to ${version}"
