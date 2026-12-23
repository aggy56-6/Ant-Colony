# python3 compress.py   Shrinks docs/thumbnails/round-2/*.png to 256 dithered colours. Run after compose.mjs.
import pathlib
from PIL import Image
for f in (pathlib.Path(__file__).parents[3] / "docs/thumbnails/round-2").glob("*.png"):
    im = Image.open(f).convert("RGB")
    im.quantize(palette=im.quantize(256, kmeans=1), dither=Image.Dither.FLOYDSTEINBERG).save(f, optimize=True)
