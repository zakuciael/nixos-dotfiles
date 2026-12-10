#!/usr/bin/env nix-shell
#! nix-shell -i python3 -p python3 nix nix-prefetch-github nix-prefetch-git
"""Update Discord Phoenix pins and the Sunbird/libphoenix loader.

Modeled on sunbird-tools/sunbird scripts/install-discord.sh: prefer the
Sunbird-recommended official Discord CDN distro for linux-x86_64.
"""

from __future__ import annotations

import json
import logging
import os
import re
import subprocess
import sys
import urllib.error
import urllib.request
from datetime import datetime, timezone
from pathlib import Path

LOG = logging.getLogger("discord-phoenix-update")

ROOT = Path(__file__).resolve().parent
UNWRAPPED_NIX = ROOT / "unwrapped.nix"
LIBPHOENIX_NIX = ROOT / "libphoenix.nix"

SITE = os.environ.get("SUNBIRD_SITE", "https://assets.sunbird.tools")
CHANNEL = os.environ.get("SUNBIRD_CHANNEL", "stable")
OS_NAME = "linux"
ARCH = "x86_64"
PIN_KEY = f"{OS_NAME}-{ARCH}"


def setup_logging() -> None:
    logging.basicConfig(
        level=logging.INFO,
        format="%(asctime)s %(levelname)s: %(message)s",
        datefmt="%H:%M:%S",
        stream=sys.stderr,
    )


def http_get(url: str, *, timeout: int = 60) -> bytes:
    LOG.info("GET %s", url)
    req = urllib.request.Request(url, headers={"User-Agent": "nixos-dotfiles-discord-phoenix-update"})
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            data = resp.read()
    except urllib.error.HTTPError as exc:
        LOG.error("HTTP %s for %s", exc.code, url)
        raise
    except urllib.error.URLError as exc:
        LOG.error("Request failed for %s: %s", url, exc.reason)
        raise
    LOG.info("Fetched %s (%d bytes)", url, len(data))
    return data


def http_get_text(url: str, *, timeout: int = 60) -> str:
    return http_get(url, timeout=timeout).decode()


def allowed_discord_url(url: str) -> bool:
    # Mirror install-discord.sh: only Discord's own package host.
    return bool(
        re.fullmatch(
            r"https://[^/]*\.dl2\.discordapp\.net/distro/phoenix/.+",
            url,
        )
    )


def fetch_pins() -> tuple[dict, str]:
    if CHANNEL not in ("stable", "prerelease"):
        raise SystemExit(
            f"There is no Sunbird channel named {CHANNEL!r}. Use stable or prerelease."
        )

    builds = f"{SITE}/discord.json" if CHANNEL == "stable" else f"{SITE}/{CHANNEL}/discord.json"
    LOG.info("Using Sunbird channel=%s pins URL=%s", CHANNEL, builds)

    try:
        pins = json.loads(http_get_text(builds))
        return pins, builds
    except Exception as first_exc:
        LOG.warning("Primary pins fetch failed: %s", first_exc)
        if CHANNEL != "stable":
            raise
        builds = "https://update.sunbird.tools/discord.json"
        LOG.info("Falling back to %s", builds)
        pins = json.loads(http_get_text(builds))
        return pins, builds


def run(cmd: list[str], *, quiet: bool = False) -> str:
    LOG.info("Running: %s", " ".join(cmd))
    try:
        completed = subprocess.run(
            cmd,
            check=True,
            text=True,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE if quiet else None,
        )
    except subprocess.CalledProcessError as exc:
        LOG.error("Command failed (%s): %s", exc.returncode, " ".join(cmd))
        if quiet and exc.stderr:
            LOG.error("%s", exc.stderr.strip())
        raise
    return completed.stdout


def nix_hash_to_sri(sha256_hex: str) -> str:
    LOG.info("Converting sha256 hex to SRI")
    out = run(["nix-hash", "--to-sri", "--type", "sha256", sha256_hex], quiet=True)
    return out.strip()


def replace_first(path: Path, pattern: str, replacement: str, *, label: str) -> None:
    text = path.read_text()
    new_text, count = re.subn(pattern, replacement, text, count=1, flags=re.MULTILINE)
    if count != 1:
        LOG.error("Failed to update %s in %s (matches=%d)", label, path.name, count)
        raise SystemExit(1)
    path.write_text(new_text)
    LOG.info("Updated %s in %s", label, path.name)


def replace_all_in_range(
    path: Path,
    start_pattern: str,
    end_pattern: str,
    replace_pattern: str,
    replacement: str,
    *,
    label: str,
) -> None:
    text = path.read_text()
    start = re.search(start_pattern, text)
    if not start:
        LOG.error("Could not find start of %s in %s", label, path.name)
        raise SystemExit(1)
    end = re.search(end_pattern, text[start.start() :])
    if not end:
        LOG.error("Could not find end of %s in %s", label, path.name)
        raise SystemExit(1)
    region_start = start.start()
    region_end = start.start() + end.end()
    region = text[region_start:region_end]
    new_region, count = re.subn(replace_pattern, replacement, region, count=1)
    if count != 1:
        LOG.error("Failed to rewrite %s in %s (matches=%d)", label, path.name, count)
        raise SystemExit(1)
    path.write_text(text[:region_start] + new_region + text[region_end:])
    LOG.info("Updated %s in %s", label, path.name)


def update_unwrapped_nix(*, version: str, url: str, src_hash: str) -> None:
    LOG.info("Writing Discord Phoenix pin into %s", UNWRAPPED_NIX)
    replace_first(
        UNWRAPPED_NIX,
        r'^(\s*)version = "[^"]*";',
        rf'\1version = "{version}";',
        label="version",
    )
    replace_first(
        UNWRAPPED_NIX,
        r'url = "https://[^"]*dl2\.discordapp\.net/distro/phoenix/[^"]*";',
        f'url = "{url}";',
        label="src url",
    )
    replace_all_in_range(
        UNWRAPPED_NIX,
        r'url = "https://[^"]*dl2\.discordapp\.net/distro/phoenix/',
        r'hash = "sha256-[^"]*";',
        r'hash = "sha256-[^"]*";',
        f'hash = "{src_hash}";',
        label="src hash",
    )


def update_libphoenix(
    *,
    version: str,
    rev: str,
    src_hash: str,
    sunhook_hash: str,
) -> None:
    LOG.info("Writing libphoenix pin into %s", LIBPHOENIX_NIX)
    replace_first(
        LIBPHOENIX_NIX,
        r'^(\s*)version = "[^"]*";',
        rf'\1version = "{version}";',
        label="libphoenix version",
    )
    replace_first(
        LIBPHOENIX_NIX,
        r'^(\s*)rev = "[^"]*";',
        rf'\1rev = "{rev}";',
        label="libphoenix rev",
    )
    replace_first(
        LIBPHOENIX_NIX,
        r'^(\s*)sunhookHash = "sha256-[^"]*";',
        rf'\1sunhookHash = "{sunhook_hash}";',
        label="sunhookHash",
    )
    replace_all_in_range(
        LIBPHOENIX_NIX,
        r'owner = "sunbird-tools"',
        r'hash = "sha256-[^"]*";',
        r'hash = "sha256-[^"]*";',
        f'hash = "{src_hash}";',
        label="sunbird src hash",
    )


def prefetch_sunbird() -> tuple[str, str, str]:
    LOG.info("Prefetching sunbird-tools/sunbird@main")
    raw = run(
        ["nix-prefetch-github", "sunbird-tools", "sunbird", "--rev", "main", "--json"],
        quiet=True,
    )
    data = json.loads(raw)
    rev = data["rev"]
    src_hash = data["hash"]
    short = rev[:7]
    LOG.info("Sunbird rev=%s hash=%s", rev, src_hash)

    commit = json.loads(
        http_get_text(f"https://api.github.com/repos/sunbird-tools/sunbird/commits/{rev}")
    )
    commit_date = commit["commit"]["committer"]["date"]
    stamp = (
        datetime.fromisoformat(commit_date.replace("Z", "+00:00"))
        .astimezone(timezone.utc)
        .strftime("%Y.%m.%d.%H%M")
    )
    LOG.info("Sunbird commit date=%s stamp=%s", commit_date, stamp)

    cargo_toml = http_get_text(
        f"https://raw.githubusercontent.com/sunbird-tools/sunbird/{rev}/Cargo.toml"
    )
    match = re.search(r'^version = "([^"]+)"', cargo_toml, re.MULTILINE)
    if not match:
        LOG.error("Could not parse workspace version from Cargo.toml")
        raise SystemExit(1)
    crate_version = match.group(1)
    libphoenix_version = f"{crate_version}-{stamp}-{short}"
    LOG.info("libphoenix version=%s", libphoenix_version)
    return libphoenix_version, rev, src_hash


def prefetch_sunhook(sunbird_rev: str) -> str:
    LOG.info("Parsing sunhook-sys rev from Cargo.lock at %s", sunbird_rev)
    lock = http_get_text(
        f"https://raw.githubusercontent.com/sunbird-tools/sunbird/{sunbird_rev}/Cargo.lock"
    )
    match = re.search(
        r'name = "sunhook-sys".*?source = "git\+[^\"]*#([0-9a-f]+)"',
        lock,
        re.DOTALL,
    )
    if not match:
        LOG.error("Could not parse sunhook-sys rev from Cargo.lock")
        raise SystemExit(1)
    sunhook_rev = match.group(1)
    LOG.info("Prefetching sunbird-tools/sunhook@%s", sunhook_rev)
    raw = run(
        [
            "nix-prefetch-git",
            "--quiet",
            "--url",
            "https://github.com/sunbird-tools/sunhook",
            "--rev",
            sunhook_rev,
        ],
        quiet=True,
    )
    sunhook_hash = json.loads(raw)["hash"]
    LOG.info("sunhook hash=%s", sunhook_hash)
    return sunhook_hash


def main() -> int:
    setup_logging()
    LOG.info("Starting discord-phoenix update from %s", ROOT)

    if not UNWRAPPED_NIX.is_file() or not LIBPHOENIX_NIX.is_file():
        LOG.error("Expected %s and %s", UNWRAPPED_NIX, LIBPHOENIX_NIX)
        return 1

    pins, builds = fetch_pins()
    distros = pins.get("distros") or {}
    pin = distros.get(PIN_KEY)
    if not pin:
        LOG.error("No %s pin in %s", PIN_KEY, builds)
        return 1

    url = pin.get("url")
    version = pin.get("version")
    sha256_hex = pin.get("sha256")
    LOG.info("Pin %s version=%s url=%s sha256=%s", PIN_KEY, version, url, sha256_hex)

    if not url or not version:
        LOG.error("Incomplete %s pin in %s", PIN_KEY, builds)
        return 1
    if not allowed_discord_url(url):
        LOG.error("Refusing non-Discord CDN URL from pin: %s", url)
        return 1
    if not re.fullmatch(r"[0-9a-f]{64}", sha256_hex or ""):
        LOG.error("Invalid sha256 in pin: %s", sha256_hex)
        return 1

    old_version_match = re.search(r'^(\s*)version = "([^"]*)";', UNWRAPPED_NIX.read_text(), re.M)
    old_version = old_version_match.group(2) if old_version_match else None
    env_old = os.environ.get("UPDATE_NIX_OLD_VERSION", old_version)
    if env_old == version:
        LOG.info("Discord Phoenix already at %s; still refreshing libphoenix", version)
    else:
        LOG.info("Discord Phoenix %s -> %s", old_version, version)

    src_hash = nix_hash_to_sri(sha256_hex)
    update_unwrapped_nix(version=version, url=url, src_hash=src_hash)

    libphoenix_version, sunbird_rev, sunbird_hash = prefetch_sunbird()
    sunhook_hash = prefetch_sunhook(sunbird_rev)
    update_libphoenix(
        version=libphoenix_version,
        rev=sunbird_rev,
        src_hash=sunbird_hash,
        sunhook_hash=sunhook_hash,
    )

    LOG.info("Updated discord-phoenix to %s (%s)", version, url)
    LOG.info("Updated libphoenix to %s", libphoenix_version)
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except KeyboardInterrupt:
        LOG.error("Interrupted")
        raise SystemExit(130)
