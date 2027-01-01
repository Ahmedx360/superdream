"""Build, compact, check and extract superdream graphics packs. See --help."""

import argparse
from concurrent.futures import ThreadPoolExecutor
from fnmatch import fnmatchcase
from contextlib import nullcontext
from hashlib import sha256
import json
import os
from pathlib import Path
import re
import struct
import sys
import tempfile

MAGIC = b'PRSMN001'
COMPACT = b"SDREAM02"
BINARY = b"SDBLOCK1"
FRAME = 4 * 1024**2
MAX_INDEX = 8 << 20
MAX_COUNT = 32768
MAX_FILE = 512 << 20
MAX_CONTENT = 16 << 30
BLOCK = 1 << 20
SEGMENT = re.compile(r'[A-Za-z0-9][A-Za-z0-9._-]{0,79}')


def require(ok, why):
    if not ok:
        raise ValueError(why)


def encode(obj):
    return json.dumps(obj, sort_keys=True, separators=(',', ':')).encode('ascii')


RIGHTS_LIMITS = {
    "license": 128,
    "attribution": 4096,
    "source": 2048,
    "scope": 1024,
    "notice": 16384,
}
LABEL = r"[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?"
URL_TEXT = r"(?:[A-Za-z0-9._~:/?@!$&'()*+,;=-]|%[a-fA-F0-9]{2})*"
SOURCE = re.compile(
    rf"https?://{LABEL}(?:\.{LABEL})+(?:[/?]{URL_TEXT})?(?:#{URL_TEXT})?"
)


def validate_rights(value):
    require(
        isinstance(value, dict)
        and RIGHTS_LIMITS.keys() - {"notice"} <= value.keys() <= RIGHTS_LIMITS.keys(),
        "Invalid rights fields",
    )
    for name, text in value.items():
        require(
            isinstance(text, str)
            and text.strip()
            and len(text.encode("utf-8")) <= RIGHTS_LIMITS[name]
            and not re.search(r"[\x00-\x08\x0b-\x1f\x7f-\x9f]", text),
            f"Invalid rights.{name}",
        )
    identifier = value["license"].removeprefix("LicenseRef-")
    require(
        re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9.-]*", identifier), "Invalid rights.license"
    )
    require(SOURCE.fullmatch(value["source"]), "Invalid rights.source")
    return value


def read_rights(path):
    def unique(pairs):
        obj = dict(pairs)
        require(len(obj) == len(pairs), "Duplicate rights field")
        return obj

    return validate_rights(
        json.loads(path.read_text(encoding="utf-8"), object_pairs_hook=unique)
    )


def key(path, folder=False):
    parts = path.split('/')
    require(0 < len(path) <= 240 and len(parts) <= 8 and
            all(SEGMENT.fullmatch(p) and '..' not in p and not p.endswith('.') for p in parts)
            and (folder or path.endswith(('.json', '.png', '.bin'))), f'Invalid data path {path!r}')
    return path


def validate(files):
    require(0 < len(files) <= MAX_COUNT, 'No data files or too many files')
    require(sum(f['bytes'] for f in files.values()) <= MAX_CONTENT, 'Content exceeds 16 GiB')
    names = {}
    for name, entry in files.items():
        key(name)
        require(type(entry['bytes']) is int and 0 < entry['bytes'] <= MAX_FILE
                and re.fullmatch('[a-f0-9]{64}', entry['sha256']), f'Invalid entry {name}')
        path = ''
        for part in name.split('/'):
            path = path + '/' + part if path else part
            require(names.setdefault(path.lower(), path) == path and (path == name or path not in files),
                    f'Conflicting path {path}')


def identity(revision, files):
    validate(files)
    if len(files) == 1:
        return next(iter(files.values()))['sha256']
    return sha256(encode(dict(version=1, revision=revision, files=files))).hexdigest()


def check_revision(revision):
    require(re.fullmatch('[0-9a-f]{40}', revision), 'Expected a lowercase 40-hex cartridge revision')


def _local_header(stream, name, *, installed=True):
    """Follow CompactAsset for installed binaries. Return expanded length and framing."""
    stored = os.fstat(stream.fileno()).st_size
    require(0 < stored <= MAX_FILE, f"Invalid input {name}")
    if (
        not installed
        or not name.endswith(".bin")
        or not stream.peek(8).startswith(BINARY)
    ):
        return stored, False
    prefix = stream.read(12)
    require(len(prefix) == 12, "Truncated installed member")
    expanded = struct.unpack_from("<I", prefix, 8)[0]
    require(18 <= stored < expanded <= MAX_FILE, "Invalid installed size")
    return expanded, True


def scan(folder, *, installed=False):
    """Hash authored bytes by default, or the logical contents of a device install."""
    require(folder.is_dir() and not folder.is_symlink(), f'Expected data folder {folder}')
    files = {}
    size = 0
    for path in folder.rglob('*'):
        require(not path.is_symlink(), f'Unexpected link {path}')
        if path.is_dir():
            continue
        name = key(path.relative_to(folder).as_posix())
        require(path.is_file(), f"Invalid input {name}")
        digest = sha256()
        with path.open("rb") as stream:
            n, compact = _local_header(stream, name, installed=installed)
            size += n
            require(
                size <= MAX_CONTENT and len(files) < MAX_COUNT, "Folder exceeds limits"
            )
            for block in _member_blocks(stream.read, n, compact):
                digest.update(block)
            require(not stream.read(1), f"Trailing data in {name}")
        files[name] = dict(bytes=n, sha256=digest.hexdigest())
    validate(files)
    return files


def compose(base, files, remove, replace):
    require(set(remove) <= base.keys() - files.keys(), 'Unexpected removal')
    require(all(any(p.startswith(folder+'/') for p in files) for folder in replace),
            'Replacement folder must include a new file')
    result = {k:v for k,v in base.items() if not any(k.startswith(r+'/') for r in replace)}
    for name in remove:
        result.pop(name, None)
    result.update(files)
    return result


def header(revision, kind, generation, files, base, remove, replace, rights=None):
    check_revision(revision)
    validate(files)
    require(re.fullmatch('[0-9a-f]{64}', generation), 'Malformed generation')
    obj = dict(version=1, revision=revision, kind=kind, generation=generation,
               files=[dict(path=k, **files[k]) for k in sorted(files)],
               remove=sorted(key(p) for p in set(remove)),
               replace=sorted(key(p, folder=True) for p in set(replace)))
    if kind == 'base':
        require(base is None and not (remove or replace) and identity(revision, files) == generation,
                'Base metadata mismatch')
    else:
        require(kind == 'overlay' and re.fullmatch('[a-f0-9]{64}',base), 'Expected an overlay and base')
        require(len(remove) <= MAX_COUNT and len(replace) <= 256 and
                not set(remove).intersection(files), 'Invalid overlay rules')
        obj['base'] = base
    if rights is not None:
        require(kind == "base", "Only base packs accept rights")
        obj["rights"] = validate_rights(rights)
    index = encode(obj)
    require(len(index) <= MAX_INDEX, 'Directory exceeds 8 MiB')
    return index


def transfer(source, entries, archive, output=None, *, folder=None):
    """Stream one entry at a time into an archive, a fresh folder, or only the digest."""
    for path in sorted(entries):
        entry = entries[path]
        digest = sha256()
        if folder is None:
            sink = nullcontext(output)
        else:
            target = folder / path
            target.parent.mkdir(parents=True, exist_ok=True)
            sink = target.open("xb")
        with sink as destination, source(path) as data:
            compact = False
            if output is not None:
                # The source can be a copy of a compact installation. The
                # plain archive writer must emit the original bytes once.
                size, compact = _local_header(data, path)
                require(size == entry["bytes"], f"Changed length {path}")
            for chunk in _member_blocks(data.read, entry["bytes"], compact):
                digest.update(chunk)
                archive.update(chunk)
                if destination is not None:
                    destination.write(chunk)
            if output is not None:
                # Only the archive writer reads from separate input files.
                require(not data.read(1), f"Changed length {path}")
        require(digest.hexdigest() == entry["sha256"], f"Checksum mismatch {path}")


def frame(raw, quality=7):
    import brotli
    import numpy as np

    def encode(data):
        return brotli.compress(data, quality=quality, lgwin=22)

    # Interleaved vertex attributes tend to change slowly. Store each byte
    # lane's differences modulo 256 together. Neither the decoder nor this
    # transform needs to parse the mesh or assume the block starts on a vertex.
    width = 20
    end = len(raw) // width * width
    values = np.frombuffer(raw, dtype=np.uint8, count=end).reshape(-1, width)
    deltas = np.empty_like(values)
    deltas[:1] = values[:1]
    np.subtract(values[1:], values[:-1], out=deltas[1:])
    filtered = deltas.T.tobytes() + raw[end:]
    # Text and previously compressed images often prefer an unfiltered block.
    mode, body = min(
        ((0, raw), (1, encode(raw)), (width, encode(filtered))),
        key=lambda choice: len(choice[1]),
    )
    return struct.pack("<BI", mode, len(body)) + body


def decode_frame(mode, body, expected):
    if mode == 0:
        require(len(body) == expected, "Invalid literal length")
        return body
    require(mode in (1, 20), "Unknown frame encoding")
    import brotli
    import numpy as np

    decoder = brotli.Decompressor()
    try:
        raw = decoder.process(body, output_buffer_limit=expected + 1)
    except brotli.error as exc:
        raise ValueError("Invalid compressed frame") from exc
    require(decoder.is_finished() and len(raw) == expected, "Wrong expanded size")
    if mode == 1:
        return raw
    end = expected // mode * mode
    planes = np.frombuffer(raw, dtype=np.uint8, count=end).reshape(mode, -1)
    return np.cumsum(planes, axis=1, dtype=np.uint8).T.tobytes() + raw[end:]


def compact(source, destination, patterns, *, expected_digest=None):
    """Preserve the canonical, expanded file index and layer identity.

    A uint32 per member after that index stores its on-disk length. Equal
    lengths mean verbatim data. Only explicitly selected binary resources
    can be stored in frames, and only if doing so actually saves space.
    """
    require(source.is_file() and not source.is_symlink(), "Expected a regular file")
    require(not destination.exists() and not destination.is_symlink(), "Output exists")
    require(
        patterns and all(p.endswith(".bin") for p in patterns),
        "Select binary resources",
    )
    try:
        import brotli  # noqa: F401
        import numpy  # noqa: F401
    except ImportError as exc:
        raise ValueError("Compact packs need Python brotli and numpy") from exc
    with (
        source.open("rb") as data,
        tempfile.TemporaryDirectory(dir=destination.parent) as tmp,
    ):
        filename = Path(tmp) / "archive"
        prefix = data.read(12)
        require(prefix[:8] == MAGIC and len(prefix) == 12, "Expected a plain archive")
        length = int.from_bytes(prefix[8:], "little")
        require(0 < length <= MAX_INDEX, "Invalid directory size")
        index = data.read(length)
        require(len(index) == length, "Missing file directory")
        obj, entries = _directory(index)
        require(len(entries) <= MAX_COUNT, "Too many files")
        observed = sha256(prefix + index)
        table = bytearray(4 * len(entries))
        with filename.open("xb") as out, ThreadPoolExecutor(max_workers=4) as pool:
            out.write(COMPACT + prefix[8:] + index + table)
            for i, (path, item) in enumerate(entries.items()):
                start = data.tell()
                offset = out.tell()
                raw_size = item["bytes"]
                compress = raw_size >= 256 and any(
                    fnmatchcase(path, pattern) for pattern in patterns
                )
                if compress:
                    out.write(BINARY + struct.pack("<I", raw_size))
                check = sha256()
                left = raw_size
                pending = []
                while left or pending:
                    while left and len(pending) < 4:
                        block = data.read(min(left, FRAME))
                        require(
                            len(block) == min(left, FRAME), f"Missing data for {path}"
                        )
                        left -= len(block)
                        observed.update(block)
                        check.update(block)
                        if compress:
                            pending.append(pool.submit(frame, block, 5))
                        else:
                            out.write(block)
                    if pending:
                        out.write(pending.pop(0).result())
                require(
                    check.hexdigest() == item["sha256"], f"Checksum mismatch {path}"
                )
                if compress and out.tell() - offset >= raw_size:
                    out.seek(offset)
                    out.truncate()
                    data.seek(start)
                    left = raw_size
                    while left:
                        block = data.read(min(left, FRAME))
                        require(block, "Pack changed during compaction")
                        left -= len(block)
                        out.write(block)
                struct.pack_into("<I", table, i * 4, out.tell() - offset)
            require(not data.read(1), "Trailing bytes")
            require(
                expected_digest is None or observed.hexdigest() == expected_digest,
                "Base changed",
            )
            out.seek(12 + length)
            out.write(table)
        result = inspect(filename)
        require(result[0] == obj, "File table changed")
        os.link(filename, destination)
        return result


def _member_blocks(read, left, compact):
    """Stream one logical file from either an archive or an installed generation."""
    while left:
        count = min(left, FRAME if compact else BLOCK)
        if compact:
            header = read(5)
            require(len(header) == 5, "Truncated frame header")
            mode, length = struct.unpack("<BI", header)
            require(0 < length <= count, "Invalid frame length")
        else:
            length = count
        block = read(length)
        require(len(block) == length, "Truncated member")
        yield decode_frame(mode, block, count) if compact else block
        left -= count


def _read_compact(data, entries, archive, folder):
    table = data.read(4 * len(entries))
    require(len(table) == 4 * len(entries), "Missing stored lengths")
    archive.update(table)
    for (path, entry), (stored,) in zip(
        entries.items(), struct.iter_unpack("<I", table)
    ):
        size = entry["bytes"]
        require(0 < stored <= size, f"Invalid stored length {path}")
        compressed = stored < size
        if compressed:
            require(path.endswith(".bin") and stored >= 18, "Invalid compact member")
        sink = nullcontext(None)
        if folder is not None:
            target = folder / path
            target.parent.mkdir(parents=True, exist_ok=True)
            sink = target.open("xb")
        digest = sha256()
        boundary = data.tell() + stored

        def read(n, boundary=boundary):
            require(n <= boundary - data.tell(), "Truncated frame")
            block = data.read(n)
            require(len(block) == n, "Truncated member")
            archive.update(block)
            return block

        with sink as output:
            if compressed:
                require(
                    read(12) == BINARY + struct.pack("<I", size), "Wrong member header"
                )
            for block in _member_blocks(read, size, compressed):
                digest.update(block)
                if output is not None:
                    output.write(block)
            require(data.tell() == boundary, "Trailing frame bytes")
            require(digest.hexdigest() == entry["sha256"], f"Checksum mismatch {path}")


def _directory(index):
    obj = json.loads(index)
    entries = {
        p["path"]: {"bytes": p["bytes"], "sha256": p["sha256"]} for p in obj["files"]
    }
    require(
        header(
            obj["revision"],
            obj["kind"],
            obj["generation"],
            entries,
            obj.get("base"),
            obj["remove"],
            obj["replace"],
            obj.get("rights"),
        )
        == index,
        "Malformed or noncanonical directory",
    )
    return obj, entries


def inspect(archive, base=None):
    return _read_archive(archive, base)


def _read_archive(archive, base=None, *, folder=None):
    require(archive.is_file() and not archive.is_symlink(), 'Expected a regular file')
    with archive.open('rb') as f:
        prefix = f.read(12)
        require(
            len(prefix) == 12 and prefix[:8] in (MAGIC, COMPACT), "Invalid pack format"
        )
        n, = struct.unpack_from('<I', prefix, 8)
        require(0 < n <= MAX_INDEX, 'Invalid directory size')
        index = f.read(n)
        obj, entries = _directory(index)
        if folder is not None:
            require(obj["kind"] == "base", "Only base archives can be extracted")
        if base is not None:
            original = base_files(base, obj['revision'])
            require(identity(obj['revision'], original) == obj.get('base'), 'Wrong base')
            result = compose(original, entries, obj['remove'], obj['replace'])
            require(identity(obj['revision'], result) == obj['generation'], 'Overlay result mismatch')
        digest = sha256(prefix+index)
        if prefix[:8] == COMPACT:
            _read_compact(f, entries, digest, folder)
        else:
            transfer(lambda _: nullcontext(f), entries, digest, folder=folder)
        require(not f.read(1), 'Trailing bytes')
        return obj, entries, digest.hexdigest()


def extract(archive, output, *, expected_sha256=None):
    """Publish a base directory only after validating the stream and staged files."""
    if expected_sha256 is not None:
        require(re.fullmatch("[0-9a-f]{64}", expected_sha256), "Invalid SHA-256")
    require(not os.path.lexists(output), f"Choose a new output directory: {output}")
    output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=output.parent) as temp:
        staged = Path(temp) / "base"
        staged.mkdir(mode=0o700)
        obj, entries, digest = _read_archive(archive, folder=staged)
        if expected_sha256 is not None:
            require(digest == expected_sha256, "Archive SHA-256 mismatch")
        # The header already checked that these exact entries produce its
        # generation. Check disk bytes and membership before making it visible.
        require(scan(staged) == entries, "Extracted generation does not match the base")
        require(not os.path.lexists(output), f"Output already exists: {output}")
        staged.rename(output)
    return obj, entries, digest


def base_files(path, revision):
    if path.is_dir():
        return scan(path, installed=True)
    obj, entries, _ = inspect(path)
    require(obj['kind']=='base' and obj['revision']==revision, 'Not the selected base')
    return entries


def build(
    kind,
    source,
    output,
    revision,
    base=None,
    complete=False,
    remove=(),
    replace=(),
    rights=None,
):
    check_revision(revision)
    require(not output.resolve().is_relative_to(source.resolve()), 'Write the pack outside its inputs')
    require(not output.exists() and not output.is_symlink(), f'Choose a new output path: {output}')
    files = scan(source, installed=True)
    base_id = None
    if kind == 'base':
        require(not base and not complete and not (remove or replace), 'Unexpected overlay options')
        result = files
    else:
        require(kind == 'overlay' and base, 'An overlay needs a base')
        original = base_files(base,revision)
        base_id = identity(revision,original)
        if complete:
            require(not (remove or replace),'A complete tree already defines removals')
            remove = original.keys() - files.keys()
            files = {p:v for p,v in files.items() if original.get(p)!=v}
        result = compose(original,files,remove,replace)
    index = header(
        revision,
        kind,
        identity(revision, result),
        files,
        base_id,
        remove,
        replace,
        rights,
    )
    prefix = MAGIC + struct.pack('<I',len(index)) + index
    digest = sha256(prefix)
    output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=output.parent) as temp:
        tmp = Path(temp)/'writing'
        with tmp.open('xb') as f:
            f.write(prefix)
            transfer(lambda name:(source/name).open('rb'),files,digest,f)
        os.link(tmp,output)  # fail if another build already published this path
    return json.loads(index), files, digest.hexdigest()


def main():
    p=argparse.ArgumentParser(description=__doc__)
    sub=p.add_subparsers(dest='action',required=True)
    for kind in ('base','overlay'):
        cmd=sub.add_parser(kind,help='Create a data-only '+kind+' archive')
        cmd.add_argument('input',type=Path,help='Native asset folder')
        cmd.add_argument('output',type=Path,help='Fresh .prismpack path outside the folder')
        cmd.add_argument('--revision',required=True,help='Target revision from the game integration')
        if kind == "base":
            cmd.add_argument(
                "--rights",
                type=Path,
                metavar="PATH",
                help="Base license and attribution JSON",
            )
        else:
            cmd.add_argument('--base',type=Path,required=True,help='Reference base archive or data folder')
            cmd.add_argument('--complete',action='store_true',help='Input is a whole generation, diff it against the base')
            cmd.add_argument('--remove',action='append',default=[],metavar='FILE',help='Relative base file to omit')
            cmd.add_argument('--replace',action='append',default=[],metavar='FOLDER',help='Fully replace one asset folder')
    shrink = sub.add_parser(
        "compact", help="Compress selected mesh files without changing artwork"
    )
    shrink.add_argument("archive", type=Path)
    shrink.add_argument("output", type=Path, help="New .dreampack file")
    shrink.add_argument(
        "--mesh", action="append", required=True, help="Supported binary file glob"
    )
    check=sub.add_parser('inspect',help='Verify the directory, lengths and every file digest')
    check.add_argument('archive',type=Path)
    check.add_argument('--base',type=Path,help='Also verify overlay composition on this exact base')
    check.add_argument('--list',action='store_true',help='Include the file table')
    unpack = sub.add_parser("extract", help="Verify a base archive and unpack its data")
    unpack.add_argument("archive", type=Path, help="Base .prismpack")
    unpack.add_argument("output", type=Path, help="New data directory")
    unpack.add_argument("--sha256", help="Expected lowercase SHA-256 of the archive")
    a=p.parse_args()
    if a.action == "compact":
        archive = a.output
        obj, files, digest = compact(a.archive, archive, a.mesh)
    elif a.action == "inspect":
        archive = a.archive
        obj,files,digest = inspect(archive,a.base)
    elif a.action == "extract":
        archive = a.archive
        obj, files, digest = extract(archive, a.output, expected_sha256=a.sha256)
    else:
        archive = a.output
        obj, files, digest = build(
            a.action,
            a.input,
            a.output,
            a.revision,
            getattr(a, "base", None),
            getattr(a, "complete", False),
            getattr(a, "remove", ()),
            getattr(a, "replace", ()),
            rights=read_rights(a.rights) if getattr(a, "rights", None) else None,
        )
    if not getattr(a,'list',False):
        obj['files']=len(files)
    print(json.dumps(dict(**obj, bytes=archive.stat().st_size,sha256=digest),indent=2))


if __name__=='__main__':
    try:
        main()
    except (ValueError, OSError, TypeError, KeyError, RecursionError, ImportError) as e:
        sys.exit("Cannot process pack: " + str(e))
