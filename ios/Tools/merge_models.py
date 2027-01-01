"""Build a complete local Emerald generation from public and personal model trees.

No source directory is modified. Run prism_pack.py overlay --complete on the result.
"""
import argparse
import ctypes
import errno
import json
import os
from pathlib import Path
import shutil
import sys
import tempfile

from prism_pack import encode, key, require


clonefile = ctypes.CDLL(None, use_errno=True).clonefile if sys.platform == 'darwin' else None


def copy(src, dst):
    # Use copy-on-write on APFS, never hard link into an editable generation.
    if clonefile is not None:
        if clonefile(os.fsencode(src), os.fsencode(dst), 0) == 0:
            return
        err = ctypes.get_errno()
        if err not in (errno.EXDEV, errno.ENOTSUP):
            raise OSError(err, os.strerror(err), src)
    shutil.copyfile(src, dst)


def checked_tree(root):
    require(root.is_dir() and not root.is_symlink(), f'Expected a regular directory {root}')
    for p in root.rglob('*'):
        require(not p.is_symlink() and (p.is_dir() or p.is_file()), f'Unexpected entry {p}')
        key(p.relative_to(root).as_posix(), folder=p.is_dir())


def merge(base, personal, output, keys=None):
    checked_tree(base)
    checked_tree(personal)
    require(not output.exists() and not output.is_symlink(), 'Choose a new output directory')
    for root in (base, personal):
        require(not output.resolve().is_relative_to(root.resolve()), 'Output must be outside both inputs')
    public, private = [json.loads((d/'dex/manifest.json').read_bytes()) for d in (base, personal)]
    for field in ('version', 'nationalToInternal', 'internalToNational', 'unownForms'):
        require(public[field] == private[field], f'Incompatible catalog {field}')
    source = private['packs']
    selected = set(source if keys is None else keys)
    require(selected and selected <= source.keys() and selected <= public['packs'].keys(),
            'Every requested model key must appear in both catalogs')
    require(not public.get('templates') and not private.get('templates'), 'Use original inputs, not a previous merge')
    require(all(p['source'] == 'appearance-v4/' + str(p['species']) for p in public['packs'].values()),
            'The public roster must contain original public meshes')
    if keys is not None:
        require(not selected.intersection({'277', '280', '283', '288'}),
                'Use the full tree to include the four opening battle models and their linked rescue scene')
    else:
        # A complete personal candidate supplies its own actors and scenery.
        require((personal/'rescue/scene.json').is_file(), 'For a models-only input use --keys')
    packs = dict(public['packs'])
    for k in selected:
        a, b = packs[k], source[k]
        require(all(a[f] == b[f] for f in ('key', 'species', 'national', 'form', 'actor', 'shiny')),
                f'Incompatible replacement {k}')
        packs[k] = b
    templates = {}
    for k, entry in packs.items():
        root = str(entry['species'])
        require(entry['key'] == k and key(k, folder=True) == k and '/' not in k, f'Invalid model key {k}')
        if k == root or entry['source'] != 'appearance-v4/' + root:
            continue
        standard = packs[root]
        if standard['source'] != 'appearance-v4/' + root:
            standard = templates[root] = public['packs'][root]
        require(entry.get('baseGeometry') == standard['geometry'] and entry['joints'] == standard['joints'],
                f'Derived model {k} has no matching public rig')
    index = dict(public, packs=packs)
    if templates:
        index['templates'] = templates
    output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=output.parent) as work:
        result = Path(work)/'mounted'
        tree = personal if keys is None else base
        shutil.copytree(tree, result, copy_function=copy,
                        ignore=lambda folder, names: {'dex'} if Path(folder) == tree else set())
        dex = result/'dex'
        dex.mkdir()
        for k in sorted(packs):
            origin = personal if k in selected else base
            shutil.copytree(origin/'dex'/k, dex/k, copy_function=copy)
        for k in templates:
            shutil.copytree(base/'dex'/k, dex/(k+'-template'), copy_function=copy)
        (dex/'manifest.json').write_bytes(encode(index))
        require(not output.exists() and not output.is_symlink(), 'Output already exists')
        result.rename(output)
    return dict(models=len(packs), personal=len(selected), inherited=len(packs)-len(selected),
                publicRigTemplates=len(templates))


if __name__ == '__main__':
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('--base', type=Path, required=True, help='Original public generation')
    cli.add_argument('--private', type=Path, required=True, help='Complete personal tree, or a dex with --keys')
    cli.add_argument('--out', type=Path, required=True, help='New destination outside both inputs')
    cli.add_argument('--keys', nargs='+', help='Only these dex folder names, leaving public scenery intact')
    args = cli.parse_args()
    print(json.dumps(merge(args.base, args.private, args.out, args.keys)))
