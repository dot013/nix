#!/usr/bin/env -S nix shell nixpkgs#python3 --command python3
"""Generate Modrinth URLs and sha512 hashes for the server's mod sets.

Edit MINECRAFT_VERSION and SETS below, then run:

    ./scripts/modrinth-mods.py

It writes modules/services/minecraft-mods.json shaped like:

    {
      "common": { "mods/foo.jar": { "url": "...", "sha512": "..." } },
      "smp": { ... },
      "proxy": { "plugins/bar.jar": { ... } }
    }

Import only the sets each server needs from minecraft-servers.nix:

    let
      mods = builtins.fromJSON (builtins.readFile ./minecraft-mods.json);
      fetch = builtins.mapAttrs
        (_: file: pkgs.fetchurl { inherit (file) url sha512; });
    in
      # favelasmp
      collectFilesAt modpack "mods"
      // fetch mods.common
      // fetch mods.smp
      // fetch mods.favelasmp

`minecraft_version` can be set per set. If it is omitted, MINECRAFT_VERSION
is used; if it is None, Modrinth is not filtered by game version (useful for
proxy plugins). Each set picks the newest matching version, including beta or
alpha releases, so review the generated diff before importing it. If no version
declares the requested Minecraft version, the script warns and falls back to the
latest version for that loader so the mod is still included.
"""

import json
import sys
import urllib.parse
import urllib.request
from datetime import datetime
from pathlib import Path

MINECRAFT_VERSION = "26.3"
OUTPUT = Path(__file__).parent.parent / "modules" / "services" / "minecraft-mods.json"

# Modrinth project IDs (or slugs). Each set becomes a top-level JSON key.
SETS = {
    "favelasmp": {
        "loader": "fabric",
        "prefix": "mods",
        "mods": [
            "8dI2tmqs", # FabricProxy-Lite
            "bWrNNfkb", # Floodgate
            "29nX8CUQ", # Bedrock Simple Voice
            "swbUV1cr", # bluemap
            "S1jG5YV5", # voicechat-discord
            "PV38O99l", # git-pack-manager
            "6HncyfPB", # mesh-lib
            "gYap5A8T", # monkeylib538
            "eXts2L7r", # placeholder-api
            "VlR3taCz", # unplugged_afk
        ],
    },
    "favelarpg": {
        "loader": "fabric",
        "prefix": "mods",
        "mods": [
            "8dI2tmqs", # FabricProxy-Lite
            "bWrNNfkb", # Floodgate
            "29nX8CUQ", # Bedrock Simple Voice
            "vCtds5od", # Server ResourcePack Manager
            "1u6JkXh5", # WorldEdit
            "CMvDRgRq", # No Join
        ],
    },
    "proxy": {
        "loader": "velocity",
        "prefix": "plugins",
        "minecraft_version": None,
        "mods": [
            "aKrMZ5cC", # global-whitelist
            "cyWe0UpE", # limited-offline-mode
            "GOBGotbW", # Geyser and Floodgate auto uploader
            "29nX8CUQ", # Bedrock Simple Voice
            "EBqEP7Kk", # GeyserPackSync
            "G2AvD9yv", # AutoViaUpdater
            "9eGKb6K1", # voicechat-velocity
            "7BmrOiXl", # Autoserver
            "Gpn18C8b", # Velocity Discord
        ],
    },
}

API = "https://api.modrinth.com/v2"
USER_AGENT = "dot013/dot013-nix-modrinth-mods/1.0"


def api_get(path, **params):
    url = API + path
    if params:
        url += "?" + urllib.parse.urlencode(params)
    request = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    with urllib.request.urlopen(request, timeout=30) as response:
        return json.load(response)


def get_versions(project, minecraft_version, loader):
    params = {
        "loaders": json.dumps([loader], separators=(",", ":")),
        "include_changelog": "false",
    }
    if minecraft_version is not None:
        params["game_versions"] = json.dumps(
            [minecraft_version], separators=(",", ":")
        )

    return api_get(
        f"/project/{urllib.parse.quote(project, safe='')}/version",
        **params,
    )


def latest_version(project, minecraft_version, loader):
    versions = get_versions(project, minecraft_version, loader)
    fallback = False

    # Modrinth metadata is often incomplete/stale around new Minecraft
    # releases, so fall back to the latest version for the loader.
    if not versions and minecraft_version is not None:
        versions = get_versions(project, None, loader)
        fallback = True

    if not versions:
        qualifier = (
            f" for Minecraft {minecraft_version}"
            if minecraft_version is not None
            else ""
        )
        raise SystemExit(f"{project}: no {loader} version{qualifier}")

    versions.sort(
        key=lambda version: datetime.fromisoformat(
            version["date_published"].replace("Z", "+00:00")
        ),
        reverse=True,
    )
    return versions[0], fallback


def main():
    result = {}

    for set_name, config in SETS.items():
        minecraft_version = config.get("minecraft_version", MINECRAFT_VERSION)
        loader = config["loader"]
        prefix = config.get("prefix", "mods")
        result[set_name] = {}

        for project in config["mods"]:
            version, fallback = latest_version(
                project, minecraft_version, loader
            )
            if fallback:
                supported = ", ".join(version.get("game_versions", []))
                print(
                    f"warning: {set_name}/{project}: no version lists "
                    f"Minecraft {minecraft_version}; using "
                    f"{version['version_number']} (supports: {supported})",
                    file=sys.stderr,
                )

            files = version["files"]
            file = next(
                (file for file in files if file.get("primary")),
                files[0],
            )

            name = file["filename"]
            key = f"{prefix}/{name}" if prefix else name
            result[set_name][key] = {
                "url": file["url"],
                "sha512": file["hashes"]["sha512"],
            }

            print(
                f"{set_name}/{project}: {version['version_number']} -> {key}",
                file=sys.stderr,
            )

    OUTPUT.write_text(json.dumps(result, indent=2, sort_keys=True) + "\n")
    print(f"wrote {OUTPUT}", file=sys.stderr)


if __name__ == "__main__":
    main()
