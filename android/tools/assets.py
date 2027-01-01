"""Usage: assets.py UPSTREAM SAMPLE_ROM MGBA_SRC. Convert the hardware photographs and collect notices."""
import json, shutil, sys
from pathlib import Path
import pillow_heif
from PIL import Image

pillow_heif.register_heif_opener()
up, rom, mgba = map(Path, sys.argv[1:4])
out = Path(__file__).resolve().parent.parent / "assets"
shutil.rmtree(out, ignore_errors=True)
deck = up / "ios/Console/Hardware/deck"
forms = ("tall", "closed", "open", "duo", "short", "wide")
for form in forms:
    (out / "deck" / form).mkdir(parents=True)
    for f in (deck / form).iterdir():
        if f.suffix not in (".heic", ".png") or f.stem in ("flip", "pocket", "rear"):
            continue
        Image.open(f).save(out / "deck" / form / (f.stem + ".webp"), "WEBP", quality=90, method=5, alpha_quality=100)
data = json.loads((deck / "deck.json").read_text())
(out / "deck/deck.json").write_text(json.dumps({k: data[k] for k in forms}))
(out / "sample").mkdir()
shutil.copy(rom, out / "sample/Sunseed.gba")
lic = out / "licences"
lic.mkdir()
shutil.copy(up / "LICENSE", lic / "app-and-hardware-art-MIT.txt")
shutil.copy(up / "ios/Packages/Grove/LICENSE", lic / "sunseed-sample.txt")
shutil.copy(mgba / "LICENSE", lic / "mgba-MPL-2.0.txt")
shutil.copy(mgba / "src/third-party/inih/LICENSE.txt", lic / "inih-BSD.txt")
shutil.copy(mgba / "src/third-party/blip_buf/license.txt", lic / "blip_buf-LGPL-2.1.txt")
(lic / "sources.txt").write_text(
    "mGBA 0.10.5 (unmodified): https://github.com/mgba-emu/mgba/tree/0.10.5\n"
    "Based on https://github.com/achimala/superdream (unofficial independent port).\n")
