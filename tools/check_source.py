"""Check the file inventory of a source checkout, or refresh existing digests."""

import argparse
import hashlib
import json
import os
import re
import subprocess
import sys
from pathlib import Path, PurePosixPath

ROOT = Path(__file__).resolve().parents[1]
INDEX = "FILE_LICENSES.json"
MARK = "branding/superdream/Mark.png"
COVER = "docs/superdream.png"
ICON_LAYERS = {
    "branding/superdream/AppIcon.icon/Assets/Keys.svg": "6e875cefe071731b29803efac8e2934014b50bd26ffd24de7e69f5a129dc2d10",
    "branding/superdream/AppIcon.icon/Assets/Shell.svg": "bbd99acae545303e00dc09574e4e842861efcc8a4c62227b52f8f50b93b5ec1a",
    "branding/superdream/AppIcon.icon/Assets/Sky.svg": "47c1741b13b5d0b27bd78d1c5e2ce2eae646c07a1c905d4d1029ba3378e5e99d",
    "branding/superdream/AppIcon.icon/icon.json": "285f73d5a1655a6870019646e27db9ca4f30cf2ecd2b780378b8c1d601e3bcc8"
}
REVIEWED = {
    **ICON_LAYERS,
    MARK: "da4433f0e21046a4e336146ad5fd96990b93c87181662eb22c3ce85b616e627c",
    COVER: "9ae935387b7678b193f459f48fdd844026932d9a9b7764f9b28b4a2ea1ba9c49",
}
REJECT = re.compile(
    r"(^|/)(\.env[^/]*|private|saves?|artifacts|roms?|packs?|\.local|xcuserdata|generated)(/|$)"
    r"|\.(gb[ac]?|rom|sav|state[0-9]*|srm|ss[0-9]+|prism(pack)?|dreampack|dreamshell|zip|p8|p12|key|pem|"
    r"mobileprovision|profile|ipa|mp4|mov|blend|glb)(\.|$)",
    re.IGNORECASE,
)


def require(ok, why):
    if not ok:
        raise ValueError(why)


def unique(entries):
    obj = dict(entries)
    require(len(obj) == len(entries), "Duplicate inventory field")
    return obj


def check_brand(name, source, license_id, digest, official):
    # Reject renamed artwork too, even if an inventory refresh is requested.
    reserved = "LicenseRef-superdream-brand"
    if (
        any(path.startswith("branding/") or path == COVER for path in (name, source))
        or license_id == reserved
        or digest in REVIEWED.values()
    ):
        require(
            official
            and name == source
            and (name == MARK or name in ICON_LAYERS)
            and license_id == reserved
            and digest == REVIEWED[name],
            f"Unexpected branding in {name}",
        )


def checked(root, name):
    p = PurePosixPath(name)
    require(
        name
        and name != "."
        and not p.is_absolute()
        and str(p) == name
        and ".." not in p.parts
        and ".git" not in p.parts
        and "\\" not in name
        and not REJECT.search(name),
        f"Unexpected source path {name!r}",
    )
    file = root / p
    require(
        file.resolve() == file and file.is_file(), f"Missing or linked file {name!r}"
    )
    return file


def validate(root, refresh=False):
    root = root.resolve()
    index = checked(root, INDEX)
    manifest = json.loads(index.read_bytes(), object_pairs_hook=unique)
    edition = manifest["edition"]
    files = manifest["files"]
    official = manifest["branding"] == "official"
    require(
        manifest["branding"] in ("official", "independent")
        and (not official or edition == "enhanced")
        and (MARK in files) == official
        and all((name in files) == official for name in ICON_LAYERS),
        "Unexpected brand selection",
    )
    require(
        manifest["version"] == 1
        and edition in ("classic", "grove", "enhanced")
        and manifest["inventory"] == {"file": INDEX, "license": "MIT"}
        and INDEX not in files
        and {
            "LICENSE",
            "REVISION",
            "LICENSING.md",
            "setup",
            ".gitignore",
            "tools/check_source.py",
        }
        <= files.keys(),
        "Missing source kit records",
    )
    if (root / ".git").exists():
        names = (
            subprocess.check_output(["git", "ls-files", "-z"], cwd=root)
            .decode()
            .split("\0")[:-1]
        )
        extra = set(names) ^ (files.keys() | {INDEX})
        require(
            not extra, f"Files missing or outside the inventory: {sorted(extra)[:8]}"
        )
    require(
        re.fullmatch("[a-f0-9]{40}", manifest["revision"])
        and checked(root, "REVISION").read_text() == manifest["revision"] + "\n",
        "Mismatched source revision",
    )
    seen = set()
    changed = []
    for name, record in files.items():
        path = checked(root, name)
        require(name.casefold() not in seen, f"Case collision {name!r}")
        seen.add(name.casefold())
        license_id = record["license"]
        require(
            isinstance(license_id, str)
            and license_id.strip()
            and isinstance(record["source"], str)
            and record["source"]
            and re.fullmatch("[0-9a-f]{64}", record["sha256"]),
            f"Incomplete terms for {name}",
        )
        if name.startswith(
            ("ios/Console/", "ios/Platform/", "ios/Rendering/", "ios/Packages/Grove/")
        ):
            require(license_id == "MIT", f"Wrong platform grant for {name}")
        if edition != "enhanced":
            require(
                license_id in ("MIT", "BSD-3-Clause", "LGPL-2.1-or-later", "MPL-2.0"),
                f"Unexpected terms for {name}",
            )
        if edition == "classic":
            require(not name.startswith("ios/Packages/"), "Unexpected game in Classic")
        digest = hashlib.sha256(path.read_bytes()).hexdigest()
        check_brand(name, record["source"], license_id, digest, official)
        if record["sha256"] != digest:
            changed.append(name)
            record["sha256"] = digest
    require(os.access(root / "setup", os.X_OK), "setup needs its executable bit")
    if changed:
        require(
            refresh,
            f"Changed source files: {changed[:8]}. Review them before refreshing.",
        )
        tmp = root / (INDEX + ".new")
        with tmp.open("x", encoding="utf-8") as stream:
            json.dump(manifest, stream, indent=2, sort_keys=True)
            stream.write("\n")
        tmp.replace(index)
        print(
            f"Refreshed {len(changed)} existing digests. License assignments unchanged."
        )
    print(f"{edition} · {len(files) + 1} files including the license inventory")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--refresh",
        action="store_true",
        help="Update hashes of reviewed files without adding paths or assigning rights",
    )
    try:
        validate(ROOT, parser.parse_args().refresh)
    except (
        ValueError,
        KeyError,
        TypeError,
        OSError,
        subprocess.CalledProcessError,
    ) as exc:
        sys.exit(f"Source check failed. {exc}")
