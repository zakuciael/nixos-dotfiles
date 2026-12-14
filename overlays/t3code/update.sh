#!/usr/bin/env nix-shell
#!nix-shell -i bash -p curl jq nurl nix git gnused gnupatch coreutils
# shellcheck shell=bash
set -euo pipefail

ROOT="$(dirname "$(readlink -f "$0")")"
NIX_DRV="$ROOT/default.nix"
PATCHES_DIR="$ROOT/patches"
REPO_ROOT="$(git -C "$ROOT" rev-parse --show-toplevel)"

if [[ ! -f "$NIX_DRV" ]]; then
  echo "ERROR: cannot find default.nix in $ROOT" >&2
  exit 1
fi

old_version="$(grep -oP '^\s+version = "\K[^"]+' "$NIX_DRV" | head -n1)"
# Public GitHub API via curl — avoids requiring `gh` auth for the version check.
version="$(
  curl -fsSL https://api.github.com/repos/pingdotgg/t3code/releases/latest \
    | jq -r '.tag_name' \
    | sed 's/^v//'
)"

if [[ -z "$version" || "$version" == "null" ]]; then
  echo "ERROR: could not determine latest t3code stable version" >&2
  exit 1
fi

has_placeholder_hash=0
if grep -qE '(srcHash|pnpmDepsHash|hyprlandCargoHash|kdeCargoHash|resourceMonitorCargoHash) = "sha256-AAAA' "$NIX_DRV"; then
  has_placeholder_hash=1
fi

if [[ "${UPDATE_NIX_OLD_VERSION:-$old_version}" == "$version" && "$has_placeholder_hash" -eq 0 ]]; then
  echo "Already up to date!"
  exit 0
fi

echo "Updating t3code: ${old_version} -> ${version}"

src_hash="$(
  nurl --hash --expr "(import <nixpkgs> { }).fetchFromGitHub {
    owner = \"pingdotgg\";
    repo = \"t3code\";
    tag = \"v${version}\";
  }" | grep -oE 'sha256-[A-Za-z0-9+/=]+' | tail -n1
)"

if [[ -z "$src_hash" ]]; then
  echo "ERROR: could not determine src hash for v${version}" >&2
  exit 1
fi

fake_hash="sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA="

# Use '|' delimiters so base64 '/' in SRI hashes cannot break sed.
sed -i \
  -e "s|version = \"${old_version}\"|version = \"${version}\"|" \
  -e "s|srcHash = \"sha256-[^\"]*\"|srcHash = \"${src_hash}\"|" \
  -e "s|pnpmDepsHash = \"sha256-[^\"]*\"|pnpmDepsHash = \"${fake_hash}\"|" \
  -e "s|hyprlandCargoHash = \"sha256-[^\"]*\"|hyprlandCargoHash = \"${fake_hash}\"|" \
  -e "s|kdeCargoHash = \"sha256-[^\"]*\"|kdeCargoHash = \"${fake_hash}\"|" \
  -e "s|resourceMonitorCargoHash = \"sha256-[^\"]*\"|resourceMonitorCargoHash = \"${fake_hash}\"|" \
  "$NIX_DRV"

work_dir="$(mktemp -d)"
build_log="$(mktemp)"
# Trial trees may still be mode-restricted if a copy fails mid-way; make cleanup best-effort.
trap 'chmod -R u+w "$work_dir" 2>/dev/null || true; rm -rf "$work_dir"; rm -f "$build_log"' EXIT

# Unpack the new source once so patches can be refreshed against it.
echo "Refreshing patches against v${version}..."
src_store="$(
  nix-build --no-out-link -E "(import <nixpkgs> { }).fetchFromGitHub {
    owner = \"pingdotgg\";
    repo = \"t3code\";
    tag = \"v${version}\";
    hash = \"${src_hash}\";
  }"
)"

# Nix store paths are root-owned; preserve mode/timestamps but not ownership so
# CI sandboxes (no chown) can copy, chmod, and later rm the trial tree.
copy_src_tree() {
  local src="$1" dest="$2"
  rm -rf "$dest"
  mkdir -p "$dest"
  cp -a --no-preserve=ownership "$src/." "$dest/"
  chmod -R u+w "$dest"
}

refresh_patches() {
  local src="$1"
  local patch name status
  local -a obsolete=()

  shopt -s nullglob
  for patch in "$PATCHES_DIR"/*.patch; do
    name="$(basename "$patch")"
    local trial="$work_dir/trial-$name"
    copy_src_tree "$src" "$trial"

    # Already present in upstream → drop the patch.
    if patch -p1 -R --dry-run -d "$trial" <"$patch" >/dev/null 2>&1; then
      echo "  obsolete (upstreamed): $name"
      obsolete+=("$name")
      continue
    fi

    # Clean apply → keep as-is.
    if patch -p1 --dry-run -d "$trial" <"$patch" >/dev/null 2>&1; then
      echo "  ok: $name"
      continue
    fi

    # Context drifted → apply with fuzz and regenerate a clean patch.
    copy_src_tree "$src" "$trial"
    (
      cd "$trial"
      git init -q
      git add -A
      git -c user.email=t3code-update@local -c user.name=t3code-update commit -q -m base
    )

    if ! patch -p1 --fuzz=3 -d "$trial" <"$patch" >/dev/null 2>&1; then
      echo "ERROR: patch $name no longer applies to v${version} (even with fuzz)" >&2
      echo "       Rebase or remove it under $PATCHES_DIR" >&2
      exit 1
    fi

    (
      cd "$trial"
      git add -A
      git diff --cached --no-color >"$patch"
    )
    echo "  refreshed: $name"

    # Confirm the regenerated patch applies cleanly.
    copy_src_tree "$src" "$trial"
    if ! patch -p1 --dry-run -d "$trial" <"$patch" >/dev/null 2>&1; then
      echo "ERROR: regenerated patch $name still does not apply cleanly" >&2
      exit 1
    fi
  done
  shopt -u nullglob

  for name in "${obsolete[@]+"${obsolete[@]}"}"; do
    rm -f "$PATCHES_DIR/$name"
    # Drop the patches list entry ("./patches/<name>" line) from default.nix.
    sed -i "\|./patches/${name}|d" "$NIX_DRV"
  done
}

refresh_patches "$src_store"

prefetch_got_hash() {
  local attr="$1"
  local label="$2"

  # Progress must go to stderr: stdout is captured into the hash variable.
  echo "Prefetching ${label} (this may take a while)..." >&2
  set +e
  nix build --impure --no-link "${REPO_ROOT}#pkgs.${attr}" >"$build_log" 2>&1
  local build_status=$?
  set -e

  if [[ $build_status -eq 0 ]]; then
    echo "ERROR: ${attr} built successfully with the fake hash" >&2
    exit 1
  fi

  local got_hash
  got_hash="$(grep -oE 'got:[[:space:]]+sha256-[A-Za-z0-9+/=]+' "$build_log" | head -n1 | awk '{print $2}' || true)"

  if [[ -z "$got_hash" ]]; then
    cat "$build_log" >&2
    echo "ERROR: failed to extract ${label} hash from nix build output" >&2
    exit 1
  fi

  printf '%s\n' "$got_hash"
}

pnpm_hash="$(prefetch_got_hash "t3code.unwrapped.pnpmDeps" "pnpmDeps")"
sed -i "s|pnpmDepsHash = \"${fake_hash}\"|pnpmDepsHash = \"${pnpm_hash}\"|" "$NIX_DRV"

hyprland_hash="$(prefetch_got_hash "t3-hyprland-snap-shot" "hyprland capture helper cargoHash")"
sed -i "s|hyprlandCargoHash = \"${fake_hash}\"|hyprlandCargoHash = \"${hyprland_hash}\"|" "$NIX_DRV"

kde_hash="$(prefetch_got_hash "t3-kde-snap-shot" "kde capture helper cargoHash")"
sed -i "s|kdeCargoHash = \"${fake_hash}\"|kdeCargoHash = \"${kde_hash}\"|" "$NIX_DRV"

resource_monitor_hash="$(prefetch_got_hash "t3code.resourceMonitor" "resource-monitor cargoHash")"
sed -i "s|resourceMonitorCargoHash = \"${fake_hash}\"|resourceMonitorCargoHash = \"${resource_monitor_hash}\"|" "$NIX_DRV"

echo "Updated t3code to ${version}"
echo "  src hash:              ${src_hash}"
echo "  pnpm hash:             ${pnpm_hash}"
echo "  hyprland cargo:        ${hyprland_hash}"
echo "  kde cargo:             ${kde_hash}"
echo "  resource-monitor cargo: ${resource_monitor_hash}"
