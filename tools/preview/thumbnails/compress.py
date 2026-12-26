# python3 compress.py   [round, default 3]   Shrinks docs/thumbnails/round-<n>/*.png to 256 dithered colours. Run after compose.mjs.
import pathlib, sys
from PIL import Image
for f in (pathlib.Path(__file__).parents[3] / f"docs/thumbnails/round-{sys.argv[1] if len(sys.argv) > 1 else 3}").glob("*.png"):
    im = Image.open(f).convert("RGB")
    im.quantize(palette=im.quantize(256, kmeans=1), dither=Image.Dither.FLOYDSTEINBERG).save(f, optimize=True)
