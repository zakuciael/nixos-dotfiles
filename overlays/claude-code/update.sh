#! /usr/bin/env nix-shell
#! nix-shell -i bash -p curl jq
# shellcheck shell=bash
set -euo pipefail

ROOT="$(dirname "$(readlink -f "$0")")"
cd "$ROOT"

BASE_URL="https://downloads.claude.ai/claude-code-releases"

version="$(curl -fsSL "$BASE_URL/latest")"
old_version="$(jq -r '.version' manifest.zst.json)"

if [[ "${UPDATE_NIX_OLD_VERSION:-$old_version}" == "$version" ]]; then
  echo "Already up to date!"
  exit 0
fi

curl -fsSL "$BASE_URL/$version/manifest.zst.json" --output manifest.zst.json

echo "Updated claude-code to ${version}"
