"""Builds assets/effects/flecks.png: the three gas flecks (Kenney Particle Pack, CC0: smoke_02, smoke_05, circle_05)
as a strip of 32 px tiles, white with alpha. Run: python tools/make_flecks.py   (needs Pillow; reads raw_assets/kenney_particle-pack.zip)
"""
import io, os, zipfile
from PIL import Image

ROOT = os.path.join(os.path.dirname(__file__), "..")
TILE = 32
NAMES = ["smoke_02", "smoke_05", "circle_05"]

z = zipfile.ZipFile(os.path.join(ROOT, "raw_assets", "kenney_particle-pack.zip"))
members = {os.path.basename(n): n for n in z.namelist() if "Transparent" in n}
strip = Image.new("RGBA", (TILE * len(NAMES), TILE))
for i, name in enumerate(NAMES):
    im = Image.open(io.BytesIO(z.read(members[name + ".png"]))).convert("RGBA").resize((TILE, TILE), Image.LANCZOS)
    r, g, b, a = im.split()
    # the picture's brightness shades the fleck, its alpha cuts it out
    strip.paste(Image.merge("RGBA", (r, g, b, a)), (i * TILE, 0))
strip.save(os.path.join(ROOT, "assets", "effects", "flecks.png"))
print("flecks.png", strip.size)
