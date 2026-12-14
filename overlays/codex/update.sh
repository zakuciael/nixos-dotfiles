#! /usr/bin/env nix-shell
#! nix-shell -i bash -p curl jq coreutils
# shellcheck shell=bash
set -euo pipefail

ROOT="$(dirname "$(readlink -f "$0")")"
PACKAGE_DIR="$ROOT/package"
NIXPKGS_PATH="pkgs/by-name/co/codex"

gh_api() {
  curl ${GITHUB_TOKEN:+-u ":$GITHUB_TOKEN"} -fsSL "https://api.github.com/repos/NixOS/nixpkgs/$1"
}

get_version() {
  grep -oP '^  version = "\K[^"]+' "$1"
}

# Pin one master commit so every file comes from the same tree.
rev="$(gh_api commits/master | jq -r '.sha')"

tmp_dir="$(mktemp -d)"
trap 'rm -rf "$tmp_dir"' EXIT

gh_api "contents/${NIXPKGS_PATH}?ref=${rev}" \
  | jq -r '.[] | select(.type == "file") | "\(.name)\t\(.download_url)"' \
  | while IFS=$'\t' read -r name url; do
    curl -fsSL "$url" -o "$tmp_dir/$name"
  done

old_version="$(get_version "$PACKAGE_DIR/package.nix")"
version="$(get_version "$tmp_dir/package.nix")"

if [[ "${UPDATE_NIX_OLD_VERSION:-$old_version}" == "$version" ]]; then
  echo "Already up to date!"
  exit 0
fi

# Never replace a newer vendored copy with an older nixpkgs one.
if [[ "$(printf '%s\n%s\n' "$old_version" "$version" | sort -V | tail -n1)" != "$version" ]]; then
  echo "nixpkgs master has ${version}, older than vendored ${old_version}; skipping"
  exit 0
fi

rm -rf "$PACKAGE_DIR"
mkdir -p "$PACKAGE_DIR"
cp "$tmp_dir"/* "$PACKAGE_DIR"/
chmod +x "$PACKAGE_DIR"/*.sh

echo "Updated codex to ${version} (nixpkgs ${rev})"
