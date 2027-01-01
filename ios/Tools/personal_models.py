"""Build a private Emerald overlay from loose GLBs or compiled model folders.

Use --plan first. Numbered GLBs use National IDs. For a local name lookup pass
--rom. Compiled models keep their own IDs. See EMERALD-MODELS.md for examples.
"""
import argparse
import hashlib
import io
import json
import math
import os
from pathlib import Path
import re
import shutil
import struct
import subprocess
import sys
import tempfile
import unicodedata

from merge_models import merge
import prism_pack as pack
from prism_pack import require

TOOLS = Path(__file__).resolve().parent
IOS = TOOLS.parent
REVISION = "f3ae088181bf583e55daf962a92bb46f4f1d07b7"
MIB = 1 << 20
FIELDS = ("key", "species", "national", "actor", "heightDm", "form", "shiny")


def regular(path, limit):
    require(path.is_file() and not path.is_symlink(), f"Missing regular file {path}")
    require(0 < path.stat().st_size <= limit, f"Empty or oversized file {path}")
    return path


def unique(items):
    obj = dict(items)
    require(len(obj) == len(items), "Duplicate JSON field")
    return obj


def read_json(path, limit=65536):
    return json.loads(regular(path, limit).read_bytes(), object_pairs_hook=unique)


def catalog(archive, pin=None):
    """Read just the indexed catalog for planning. Verify all members at build time."""
    name = "dex/manifest.json"
    with regular(archive, 8 * 1024 * MIB).open("rb") as f:
        if pin is not None:
            checksum = hashlib.sha256()
            for block in iter(lambda: f.read(MIB), b""):
                checksum.update(block)
            require(checksum.hexdigest() == pin, "Public archive SHA-256 mismatch")
            f.seek(0)
        magic = f.read(8)
        length = int.from_bytes(f.read(4), "little")
        require(magic in (pack.MAGIC, pack.COMPACT) and 0 < length <= pack.MAX_INDEX,
                "Expected a .dreampack or .prismpack archive")
        meta, files = pack._directory(f.read(length))
        require(meta["kind"] == "base" and meta["revision"] == REVISION and name in files,
                "Choose the matching English Emerald public pack")
        if pin is None:
            recorded = read_json(IOS.parent / "assets/Emerald/inventory.json", MIB)
            require(meta["generation"] == recorded["generation"],
                    "Different public pack. Supply its trusted archive digest with --sha256.")
        sizes = [v["bytes"] for v in files.values()]
        if magic == pack.COMPACT:
            sizes = struct.unpack(f"<{len(files)}I", f.read(4 * len(files)))
        index = list(files).index(name)
        require(0 < sizes[index] == files[name]["bytes"] <= MIB, "Invalid catalog length")
        f.seek(sum(sizes[:index]), 1)
        raw = f.read(sizes[index])
        require(hashlib.sha256(raw).hexdigest() == files[name]["sha256"], "Damaged catalog")
    return meta["generation"], json.loads(raw, object_pairs_hook=unique)


def species_names(rom):
    if not rom:
        return {}
    data = regular(rom, 16 * MIB).read_bytes()
    require(hashlib.sha1(data).hexdigest() == REVISION, "Expected unmodified English Emerald revision 0")
    alphabet = {0xBB + i: chr(65 + i) for i in range(26)}
    alphabet.update({0: " ", 0xA3: "2", 0xAD: ".", 0xAE: "-", 0xB4: "'", 0xB5: "M", 0xB6: "F"})
    names = {}
    for i in (*range(1, 252), *range(277, 412)):
        start = 0x3185C8 + 11 * i
        names[i] = "".join(alphabet[c] for c in data[start:start + 11].split(b"\xff")[0])
    return names


def token(text):
    text = unicodedata.normalize("NFKD", text.replace("♀", "f").replace("♂", "m"))
    return re.sub("[^a-z0-9]", "", text.casefold()).lstrip("0")


def aliases(index, names):
    slots = {}
    for key, row in index["packs"].items():
        species, number = row["species"], str(row["national"])
        # National numbers and internal game slots diverge after 251.
        suffixes = [key[len(str(species)):]]
        if number == "386" and row["form"] == "speed":
            suffixes.append("-speed" + suffixes[0])
        labels = [number]
        if species in names:
            labels.extend([names[species], number + names[species]])
        for label in labels:
            for suffix in suffixes:
                slots.setdefault(token(label + suffix), set()).add(key)
    return slots


def identity(row):
    """Exact private identities supported by SpeciesAppearance and ArtworkCheck."""
    entry = {k: row[k] for k in FIELDS}
    n, form, shiny = row["national"], row["form"], row["shiny"]
    require(row["key"] not in {"277", "280", "283", "288"},
            "Opening actor needs the linked rescue scene. Exclude it with a null mapping.")
    if n == 386 and form != "normal":
        i = ("normal", "attack", "defense", "speed").index(form)
        source = (f"multiShinyForm/Deoxys_{form.title()}_Form.glb" if shiny else f"multiform/386-{i}.glb")
    else:
        expected = ("o" if shiny else "f") if n == 201 else "normal"
        require(form == expected, f"This form has no personal slot. Expected {expected}.")
        source = ("shiny/" if shiny else "regular/") + str(n) + ".glb"
    return dict(entry, source=source)


def discover(root):
    require(root.is_dir() and not root.is_symlink(), "Choose a real models folder")
    sources = set()
    for path in root.rglob("*"):
        require(not path.is_symlink(), f"Remove links from the inputs: {path}")
        if path.is_file() and path.suffix.lower() == ".glb":
            sources.add(path)
        elif path.name == "scene.bin" or path.name == "scene.json":
            sources.add(path.parent)
        elif path.name == "manifest.json":
            if "key" in read_json(path, MIB):
                sources.add(path.parent)
    return sorted(sources)


def plan(root, index, names, overrides):
    require(isinstance(overrides, dict), "Use a JSON object of relative paths and selectors")
    slots = aliases(index, names)
    sources = {p.relative_to(root).as_posix(): p for p in discover(root)}
    missing = overrides.keys() - sources.keys()
    require(not missing, f"Unknown mapping paths: {sorted(missing)}")
    found, errors = {}, []
    for label, path in sources.items():
        if label in overrides and overrides[label] is None:
            print(f"Skipped {label}", file=sys.stderr)
            continue
        try:
            model = read_json(path / "manifest.json") if path.is_dir() else None
            if model is not None and label not in overrides:
                key = model["key"]
            else:
                value = overrides.get(label, path.stem)
                require(type(value) in (str, int), "Expected a selector or null")
                selector = str(value).casefold()
                if selector.startswith("i:"):
                    key = selector[2:]
                else:
                    alias = token(selector)
                    folders = [root.name, *path.relative_to(root).parts[:-1]]
                    if alias.startswith("shiny"):
                        alias = token(alias[5:]) + "shiny"
                    elif label not in overrides and "shiny" in map(token, folders) and not alias.endswith("shiny"):
                        alias += "shiny"
                    choices = slots.get(alias, set())
                    require(len(choices) == 1, "No unique match. Use --rom for names or --map to assign or skip.")
                    key = next(iter(choices))
            require(re.fullmatch(r"[1-9][0-9]{0,2}(?:-[a-z]+)*", key) and key in index["packs"] and
                    index["packs"][key]["key"] == key, f"Unknown model slot {key}")
            entry = identity(index["packs"][key])
            if model is not None:
                require(all(model[k] == v for k, v in entry.items()), "Compiled identity does not match this slot")
            else:
                regular(path, 128 * MIB)
            if key in found:
                raise ValueError(f"Duplicate slot {key} with {found[key][0].relative_to(root)}")
            found[key] = (path, entry)
        except (ValueError, KeyError, TypeError) as error:
            errors.append(f"{label}: {error}")
    for key, (path, entry) in found.items():
        print(f"{path.relative_to(root)} -> National {entry['national']} -> dex/{key}", file=sys.stderr)
    require(not errors, "\n".join(errors))
    require(found, "No replacements. Provide .glb files or compiled dex model folders.")
    return found


def copy_compiled(source, target):
    """Stage only the runtime files. Expand an on-device compact mesh once."""
    target.mkdir()
    detail = read_json(source / "manifest.json")
    count = len(detail["atlases"])
    require(count < 64, "Too many texture slots")
    for name in ["manifest.json", "scene.json", "face.png"] + [f"t{i + 1}.png" for i in range(count)]:
        source_file = regular(source / name, 65536 if name.endswith(".json") else 24 * MIB)
        shutil.copyfile(source_file, target / name)
    with regular(source / "scene.bin", 8 * MIB).open("rb") as src, (target / "scene.bin").open("xb") as out:
        length, compact = pack._local_header(src, "scene.bin")
        require(length <= 8 * MIB, "Mesh exceeds 8 MiB")
        for block in pack._member_blocks(src.read, length, compact):
            out.write(block)
        require(not src.read(1), "Trailing mesh bytes")


def texture():
    """Convert one embedded base color to a plain, profile-free PNG for Metal."""
    from PIL import Image, ImageOps
    copies = int(sys.argv[1])
    with Image.open(io.BytesIO(sys.stdin.buffer.read()), formats=["PNG", "JPEG", "WEBP"]) as image:
        require(image.width * copies <= 4096 and image.height <= 4096 and not getattr(image, "is_animated", False),
                "Use a still texture up to 4096 square after mirroring")
        pixels = image.convert("RGBA")
    output = Image.new("RGBA", (pixels.width * copies, pixels.height))
    output.paste(pixels)
    if copies == 2:
        output.paste(ImageOps.mirror(pixels), (pixels.width, 0))
    output.save(sys.stdout.buffer, "PNG")


def check_images(folder, atlases):
    """Check the decoded pixels as well as the native validator's PNG structure."""
    from PIL import Image
    require(len(atlases) < 64, "Too many textures")
    for i, atlas in enumerate([None, *atlases]):
        name = f"t{i}.png" if i else "face.png"
        path = regular(folder / name, 24 * MIB)
        with Image.open(path, formats=["PNG"]) as image:
            if i:
                require(image.size == (atlas["width"], atlas["height"]) and max(image.size) <= 4096,
                        f"{name} differs from its atlas size")
            else:
                require(image.width == image.height <= 1024, "face.png must be a square up to 1024 pixels")
            image.load()
            if not i and image.mode == "RGBA":
                require(image.getchannel("A").getbbox(), "Empty portrait in face.png")


def describe(folder, entry):
    """Recompute catalog fields instead of trusting a previous global dex index."""
    meta, scene = (read_json(folder / name) for name in ("manifest.json", "scene.json"))
    require(all(meta[k] == v for k, v in entry.items()), "Inconsistent model identity")
    require("layout" not in scene and "://" not in json.dumps([meta, scene]), "Unsupported metadata")
    check_images(folder, meta["atlases"])
    binary = regular(folder / "scene.bin", 8 * MIB).read_bytes()
    require(hashlib.sha256(binary).hexdigest() == meta["geometry"], "Wrong geometry digest")
    require(1 <= len(scene["chunks"]) <= 256, "Missing or excessive draw calls")
    lo, hi = [math.inf] * 3, [-math.inf] * 3
    for part in scene["chunks"]:
        begin, end = part["vertex"], part["start"]
        require(part["material"] == 8 and 0 <= part["tex"] < scene["textures"] and
                0 <= begin < end <= len(binary) and end - begin == part["stride"], "Invalid model draw")
        coords = struct.iter_unpack("<hhh14x", memoryview(binary)[begin:end])
        for xyz in coords:
            for axis, value in enumerate(xyz):
                lo[axis] = min(lo[axis], value)
                hi[axis] = max(hi[axis], value)
    require(all(a < b for a, b in zip(lo, hi)), "Flat or empty geometry")
    bounds = [[v / 768 for v in point] for point in (lo, hi)]
    joints = meta["joints"]
    if joints == 0 or joints > 64:
        print(f"  {entry['key']}: {joints} joints, bind pose only", file=sys.stderr)
    return dict(entry, geometry=meta["geometry"], joints=joints, bounds=bounds)


def prepare(work, index, selected):
    tree = work / "personal"
    dex = tree / "dex"
    dex.mkdir(parents=True)
    jobs = []
    for key, (source, entry) in selected.items():
        if source.is_dir():
            copy_compiled(source, dex / key)
        else:
            jobs.append(dict(file=str(source.resolve()), entry=entry))
    if jobs:
        require(shutil.which("node"), "GLBs need Node 22.2+ and Three.js 0.180.0")
        subprocess.run(["node", TOOLS / "personalGlb.mjs", sys.executable, dex],
                       input=pack.encode(jobs), check=True)
    models = {}
    for key, (source, entry) in selected.items():
        try:
            models[key] = describe(dex / key, entry)
        except (KeyError, ValueError, TypeError, struct.error) as error:
            raise ValueError(f"{source.name}: {error}") from error
    (dex / "manifest.json").write_bytes(pack.encode(dict(index, packs=models)))
    return tree


def verify(work, merged):
    """Run the app's actual artwork, skeleton, texture and attachment checks."""
    title = IOS / "Packages/Emerald"
    program = work / "verify"
    subprocess.run(["swiftc", "-O", "-whole-module-optimization", "-module-cache-path", work / "cache",
                    IOS / "Console/InstalledContent.swift", title / "ArtworkCheck.swift",
                    *(title / "Sources" / (name + ".swift")
                      for name in ["OpeningArt", "PrintedArt", "Markings", "ChartArt"]),
                    TOOLS / "checkModels.swift", "-lz", "-o", program], check=True)
    subprocess.run([program, merged], check=True)


def build(args, generation, index, selected):
    output = args.out
    require(output.suffix.lower() in (".dreampack", ".prismpack"), "Use .dreampack or .prismpack for --out")
    require(not os.path.lexists(output), "Choose a new output path")
    require(not output.resolve().is_relative_to(args.models.resolve()), "Write outside the input folder")
    require(shutil.which("swiftc"), "Install Xcode or its command line tools to check the artwork")
    output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=output.parent) as scratch:
        work = Path(scratch)
        public, merged = work / "public", work / "combined"
        print("Preparing personal models…", file=sys.stderr)
        personal = prepare(work, index, selected)
        print("Verifying and unpacking the public pack…", file=sys.stderr)
        meta, _, _ = pack.extract(args.base, public, expected_sha256=args.sha256)
        require(meta["generation"] == generation, "Public pack changed")
        summary = merge(public, personal, merged, keys=selected)
        print("Checking the combined artwork with the game validator…", file=sys.stderr)
        verify(work, merged)
        candidate = work / "changes.prismpack"
        info, files, pin = pack.build("overlay", merged, candidate, REVISION, base=public, complete=True)
        allowed = {f"dex/{key}/" for key in selected} | {f"dex/{key}-template/" for key in selected}
        require(all(name == "dex/manifest.json" or name.startswith(tuple(allowed))
                    for name in [*files, *info["remove"]]), "Unexpected change outside the selected slots")
        if output.suffix.lower() == ".dreampack":
            packed = work / "compact.dreampack"
            _, _, pin = pack.compact(candidate, packed, ["dex/*/scene.bin"], expected_digest=pin)
            candidate = packed
        checked, _, digest = pack.inspect(candidate, public)
        require(checked == info and digest == pin and checked["base"] == generation, "Overlay verification failed")
        os.link(candidate, output)  # Atomic, and never overwrite any existing file.
    print(json.dumps(dict(output=str(output), base=generation, generation=info["generation"],
                          bytes=output.stat().st_size, sha256=digest, **summary), indent=2))


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--base", type=Path, required=True, help="Public .dreampack or .prismpack installed in the app")
    cli.add_argument("--models", type=Path, required=True, help="Local folder to search recursively")
    cli.add_argument("--rom", type=Path, help="Your English Emerald .gba file, for name matching only")
    cli.add_argument("--map", type=Path, help="JSON of relative file or folder names to selectors, null to skip")
    cli.add_argument("--sha256", help="Trusted digest for a different public pack release")
    mode = cli.add_mutually_exclusive_group(required=True)
    mode.add_argument("--plan", action="store_true", help="Preview mappings without compiling or extracting")
    mode.add_argument("--out", type=Path, help="New .dreampack (compact) or .prismpack (plain) outside --models")
    args = cli.parse_args()
    try:
        generation, index = catalog(args.base, args.sha256)
        selected = plan(args.models, index, species_names(args.rom), read_json(args.map, MIB) if args.map else {})
        if args.plan:
            print(f"{len(selected)} replacements planned. No files written.")
        else:
            build(args, generation, index, selected)
    except subprocess.CalledProcessError as error:
        cli.error(f"{Path(error.cmd[0]).name} failed. No overlay was published.")
    except (ValueError, OSError, TypeError, KeyError, AttributeError, struct.error, ImportError) as error:
        cli.error(str(error))


if __name__ == "__main__":
    main()
