#! /usr/bin/env nix-shell
#! nix-shell -i bash -p curl gnused nix nix-prefetch-github nix-prefetch-git jq
# shellcheck shell=bash
# Updates Discord Phoenix (AppImage from sunbird.tools) and the Sunbird loader.
set -euo pipefail

ROOT="$(dirname "$(readlink -f "$0")")"
cd "$ROOT"

html="$(curl -fsSL https://sunbird.tools/)"

# Prefer the Linux x64 AppImage href + the sha256 listed next to it.
# Filename has changed over time (linux-x64.AppImage → discord-phoenix-linux-x64.AppImage).
build_url="$(
  printf '%s\n' "$html" |
    grep -oE 'https://dl\.redeem\.saarland/desktop/[a-zA-Z0-9]+/(discord-phoenix-)?linux-x64\.AppImage' |
    head -n1
)"
if [[ -z "$build_url" ]]; then
  echo "Could not find linux-x64 AppImage URL on https://sunbird.tools/" >&2
  exit 1
fi
build_id="$(printf '%s\n' "$build_url" | sed -n 's#.*/desktop/\([^/]*\)/.*#\1#p')"
appimage_name="$(basename "$build_url")"

# The site prints the hex digest immediately after the download link.
appimage_sha="$(
  printf '%s\n' "$html" |
    tr '\n' ' ' |
    sed -n "s#.*${build_url}[^0-9a-f]*\([0-9a-f]\{64\}\).*#\1#p"
)"
if [[ -z "$appimage_sha" ]]; then
  echo "Could not parse AppImage sha256 from https://sunbird.tools/; prefetching instead." >&2
  appimage_sha="$(nix-prefetch-url "$build_url")"
fi
appimage_hash="$(nix-hash --to-sri --type sha256 "$appimage_sha")"

# Best-effort X-AppImage-Version from the downloaded store path (after prefetch).
store_path="$(nix-prefetch-url --print-path "$build_url" "$appimage_sha" 2>/dev/null | tail -n1 || true)"
app_version=""
if [[ -n "${store_path:-}" && -f "$store_path" ]]; then
  app_version="$(
    strings "$store_path" | sed -n 's/^X-AppImage-Version=\(.*\)$/\1/p' | head -n1 || true
  )"
fi
if [[ -z "$app_version" ]]; then
  app_version="$(sed -n 's/.*appVersion = "\([^"]*\)".*/\1/p' default.nix | head -n1)"
  echo "Could not read X-AppImage-Version; keeping appVersion=${app_version}" >&2
fi

# Pin Sunbird to current main (loader source).
sunbird_json="$(nix-prefetch-github sunbird-tools sunbird --rev main --json)"
sunbird_rev="$(jq -r .rev <<<"$sunbird_json")"
sunbird_hash="$(jq -r .hash <<<"$sunbird_json")"
sunbird_short="$(printf '%s' "$sunbird_rev" | cut -c1-7)"
# Approximate PHOENIX_VERSION style: YYYY.MM.DD.HHMM-shortrev (UTC).
sunbird_date="$(curl -fsSL "https://api.github.com/repos/sunbird-tools/sunbird/commits/${sunbird_rev}" | jq -r '.commit.committer.date')"
sunbird_stamp="$(TZ=UTC date -d "$sunbird_date" +%Y.%m.%d.%H%M)"
# Workspace package version from Cargo.toml on that commit.
crate_version="$(curl -fsSL "https://raw.githubusercontent.com/sunbird-tools/sunbird/${sunbird_rev}/Cargo.toml" | sed -n 's/^version = "\([^"]*\)"/\1/p' | head -n1)"
libphoenix_version="${crate_version}-${sunbird_stamp}-${sunbird_short}"

# Refresh sunhook output hash from that commit's Cargo.lock.
lock="$(curl -fsSL "https://raw.githubusercontent.com/sunbird-tools/sunbird/${sunbird_rev}/Cargo.lock")"
sunhook_rev="$(printf '%s\n' "$lock" | tr '\n' ' ' | sed -n 's/.*name = "sunhook-sys"[^]]*source = "git+[^#]*#\([0-9a-f]*\)".*/\1/p')"
if [[ -z "$sunhook_rev" ]]; then
  echo "Could not parse sunhook-sys rev from Cargo.lock" >&2
  exit 1
fi
sunhook_hash="$(nix-prefetch-git --quiet --url https://github.com/sunbird-tools/sunhook --rev "$sunhook_rev" | jq -r .hash)"

sed -i \
  -e "s#buildId = \"[^\"]*\"#buildId = \"${build_id}\"#" \
  -e "s#appImageName = \"[^\"]*\"#appImageName = \"${appimage_name}\"#" \
  -e "s#appVersion = \"[^\"]*\"#appVersion = \"${app_version}\"#" \
  -e "/url = \"https:\/\/dl.redeem.saarland/,/hash = /s#hash = \"sha256-[^\"]*\";#hash = \"${appimage_hash}\";#" \
  default.nix

sed -i \
  -e "s#version = \"[^\"]*\";#version = \"${libphoenix_version}\";#" \
  -e "s#rev = \"[^\"]*\";#rev = \"${sunbird_rev}\";#" \
  -e "s#sunhookHash = \"sha256-[^\"]*\";#sunhookHash = \"${sunhook_hash}\";#" \
  libphoenix.nix

# The first hash= in libphoenix.nix is sunbird src; sunhookHash is separate.
sed -i "/owner = \"sunbird-tools\"/,/hash = /s#hash = \"sha256-[^\"]*\";#hash = \"${sunbird_hash}\";#" libphoenix.nix

echo "Updated discord-phoenix AppImage to ${app_version} (${build_id} / ${appimage_name})"
echo "Updated libphoenix to ${libphoenix_version}"
