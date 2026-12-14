#! /usr/bin/env nix-shell
#! nix-shell -i bash -p curl jq nix _7zz
# shellcheck shell=bash
set -euo pipefail

ROOT="$(dirname "$(readlink -f "$0")")"
cd "$ROOT"

API_URL="https://api2.cursor.sh/updates/api/download/stable"

version="$(curl -fsSL "$API_URL/linux-x64/cursor" | jq -r '.version')"
old_version="$(jq -r '.version' sources.json)"

if [[ "${UPDATE_NIX_OLD_VERSION:-$old_version}" == "$version" ]]; then
  echo "Already up to date!"
  exit 0
fi

# Nixpkgs system attr → Cursor update API platform
declare -A platforms=(
  [x86_64-linux]=linux-x64
  [aarch64-linux]=linux-arm64
  [aarch64-darwin]=darwin-arm64
)

sources="{}"
vscode_version=""
for system in "${!platforms[@]}"; do
  meta="$(curl -fsSL "$API_URL/${platforms[$system]}/cursor")"
  platform_version="$(jq -r '.version' <<<"$meta")"

  if [[ "$platform_version" != "$version" ]]; then
    echo "ERROR: version mismatch: ${system} has ${platform_version}, expected ${version}" >&2
    exit 1
  fi

  url="$(jq -r '.downloadUrl' <<<"$meta")"
  { read -r hash; read -r path; } < <(nix-prefetch-url --print-path "$url")

  if [[ "$system" == "x86_64-linux" ]]; then
    vscode_version="$(7zz x -so "$path" usr/share/cursor/resources/app/product.json 2>/dev/null \
      | jq -r '.vscodeVersion')"
  fi

  sources="$(jq --arg system "$system" --arg url "$url" \
    --arg hash "$(nix-hash --to-sri --type sha256 "$hash")" \
    '. + {($system): {url: $url, hash: $hash}}' <<<"$sources")"
done

jq -n --arg version "$version" --arg vscodeVersion "$vscode_version" --argjson sources "$sources" \
  '{version: $version, vscodeVersion: $vscodeVersion, sources: ($sources | to_entries | sort_by(.key) | from_entries)}' \
  >sources.json

echo "Updated code-cursor to ${version}"
