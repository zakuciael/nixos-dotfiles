#!/usr/bin/env nix-shell
#! nix-shell -i python3 -p python3 nix
"""Refresh sources.json from Discord's official Phoenix manifests.

Fetches every supported release channel into sources.json. Package builds pick
one with the `channel` override (default: stable).
"""

from __future__ import annotations

import json
import logging
import re
import subprocess
import sys
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

LOG = logging.getLogger("discord-phoenix-update")

ROOT = Path(__file__).resolve().parent
SOURCES = ROOT / "sources.json"

MANIFEST_URL = "https://updates.discord.com/distributions/phoenix/manifests/latest"
# Keep a stable order in sources.json.
CHANNELS: tuple[str, ...] = ("stable", "ptb", "canary", "development")
VERSION_RE = re.compile(r"^[0-9]+(\.[0-9]+)+$")
SHA256_HEX_RE = re.compile(r"^[0-9a-f]{64}$")

# (nix system, Discord platform, Discord arch)
TARGETS: tuple[tuple[str, str, str], ...] = (("x86_64-linux", "linux", "x64"),)

USER_AGENT = "nixos-dotfiles-discord-phoenix-update"


def setup_logging() -> None:
    logging.basicConfig(
        level=logging.INFO,
        format="%(asctime)s %(levelname)s: %(message)s",
        datefmt="%H:%M:%S",
        stream=sys.stderr,
    )


def http_get_json(url: str, *, timeout: int = 30) -> dict:
    LOG.info("GET %s", url)
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            raw = resp.read()
    except urllib.error.HTTPError as exc:
        LOG.error("HTTP %s for %s", exc.code, url)
        raise
    except urllib.error.URLError as exc:
        LOG.error("Request failed for %s: %s", url, exc.reason)
        raise

    LOG.info("Fetched %s (%d bytes)", url, len(raw))
    try:
        data = json.loads(raw.decode())
    except json.JSONDecodeError as exc:
        LOG.error("Invalid JSON from %s: %s", url, exc)
        raise
    if not isinstance(data, dict):
        raise SystemExit(f"Expected a JSON object from {url}, got {type(data).__name__}")
    return data


def nix_hash_to_sri(sha256_hex: str) -> str:
    LOG.info("Converting sha256 hex to SRI")
    try:
        completed = subprocess.run(
            ["nix", "hash", "convert", "--hash-algo", "sha256", "--to", "sri", sha256_hex],
            check=True,
            text=True,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
        )
    except FileNotFoundError:
        LOG.error("`nix` is not available on PATH")
        raise SystemExit(1) from None
    except subprocess.CalledProcessError as exc:
        LOG.error("nix hash convert failed (%s): %s", exc.returncode, (exc.stderr or "").strip())
        raise SystemExit(1) from exc
    sri = completed.stdout.strip()
    LOG.info("SRI hash=%s", sri)
    return sri


def expected_full_url(channel: str, platform: str, arch: str, version: str) -> str:
    return (
        f"https://{channel}.dl2.discordapp.net/distro/phoenix/{channel}/"
        f"{platform}/{arch}/{version}/full.distro"
    )


def fetch_target(channel: str, system: str, platform: str, arch: str) -> dict[str, str]:
    query = urllib.parse.urlencode(
        {
            "channel": channel,
            "platform": platform,
            "arch": arch,
        }
    )
    url = f"{MANIFEST_URL}?{query}"
    LOG.info("Fetching Phoenix channel=%s for %s (%s/%s)", channel, system, platform, arch)

    manifest = http_get_json(url)
    required = manifest.get("required_modules") or []
    if required:
        LOG.error(
            "%s/%s: standalone host cannot supply required_modules=%s",
            channel,
            system,
            required,
        )
        raise SystemExit(1)

    full = manifest.get("full")
    if not isinstance(full, dict):
        LOG.error("%s/%s: manifest is missing a `full` package entry", channel, system)
        raise SystemExit(1)

    host_version = full.get("host_version")
    if not isinstance(host_version, list) or not host_version:
        LOG.error("%s/%s: invalid host_version=%r", channel, system, host_version)
        raise SystemExit(1)

    version = ".".join(str(part) for part in host_version)
    if not VERSION_RE.fullmatch(version):
        LOG.error("%s/%s: refusing unexpected version %r", channel, system, version)
        raise SystemExit(1)

    package_url = full.get("url")
    expected = expected_full_url(channel, platform, arch, version)
    if package_url != expected:
        LOG.error(
            "%s/%s: refusing unexpected package URL\n  got:      %s\n  expected: %s",
            channel,
            system,
            package_url,
            expected,
        )
        raise SystemExit(1)

    sha256_hex = full.get("package_sha256")
    if not isinstance(sha256_hex, str) or not SHA256_HEX_RE.fullmatch(sha256_hex):
        LOG.error("%s/%s: invalid package_sha256=%r", channel, system, sha256_hex)
        raise SystemExit(1)

    package_size = full.get("package_size")
    LOG.info(
        "%s/%s: version=%s size=%s sha256=%s…",
        channel,
        system,
        version,
        package_size,
        sha256_hex[:16],
    )

    return {
        "version": version,
        "url": package_url,
        "hash": nix_hash_to_sri(sha256_hex),
    }


def load_old_sources() -> dict:
    if not SOURCES.is_file():
        LOG.warning("%s does not exist yet; treating as empty", SOURCES)
        return {}
    try:
        data = json.loads(SOURCES.read_text())
    except json.JSONDecodeError as exc:
        LOG.error("Could not parse existing %s: %s", SOURCES, exc)
        raise SystemExit(1) from exc
    if not isinstance(data, dict):
        LOG.error("%s must contain a JSON object", SOURCES)
        raise SystemExit(1)
    return data


def old_version(old: dict, channel: str, system: str) -> str | None:
    channel_pins = old.get(channel)
    if not isinstance(channel_pins, dict):
        return None
    pin = channel_pins.get(system)
    if not isinstance(pin, dict):
        return None
    version = pin.get("version")
    return version if isinstance(version, str) else None


def main() -> int:
    setup_logging()
    LOG.info(
        "Starting discord-phoenix update from %s (channels=%s)",
        ROOT,
        ", ".join(CHANNELS),
    )

    old = load_old_sources()
    sources: dict[str, dict[str, dict[str, str]]] = {}

    for channel in CHANNELS:
        channel_sources: dict[str, dict[str, str]] = {}
        for system, platform, arch in TARGETS:
            pin = fetch_target(channel, system, platform, arch)
            previous = old_version(old, channel, system)
            if previous == pin["version"]:
                LOG.info("%s/%s already at %s", channel, system, pin["version"])
            else:
                LOG.info(
                    "%s/%s: %s -> %s",
                    channel,
                    system,
                    previous or "(none)",
                    pin["version"],
                )
            channel_sources[system] = pin
        sources[channel] = channel_sources

    SOURCES.write_text(json.dumps(sources, indent=2) + "\n")
    LOG.info("Wrote %s", SOURCES)
    for channel, channel_sources in sources.items():
        for system, pin in channel_sources.items():
            LOG.info("%s/%s => %s (%s)", channel, system, pin["version"], pin["url"])
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except KeyboardInterrupt:
        LOG.error("Interrupted")
        raise SystemExit(130) from None
