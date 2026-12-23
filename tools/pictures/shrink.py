#!/usr/bin/env python3
"""python3 tools/pictures/shrink.py <fine dir> assets/pictures   Scales the four times larger renders down to upload size."""
import pathlib
import sys

from PIL import Image

out = pathlib.Path(sys.argv[2])
out.mkdir(parents=True, exist_ok=True)
for path in sorted(pathlib.Path(sys.argv[1]).glob("sheet_*.png")):
    image = Image.open(path).convert("RGBa")  # premultiplied, or the clear pixels darken the edges
    small = image.resize((image.width // 4, image.height // 4), Image.LANCZOS).convert("RGBA")
    # exactly 1024, so that Roblox leaves it alone and one pixel stays one pixel
    sheet = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
    sheet.paste(small, (0, 0))
    sheet.save(out / path.name, optimize=True)
    print(path.name, sheet.size)
