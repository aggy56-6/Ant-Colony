#!/usr/bin/env python3
"""python3 tools/pictures/shrink.py <fine dir> assets/pictures   Scales the four times larger renders down to upload size."""
import pathlib
import sys

import numpy as np
from PIL import Image


def bleed(image, reach=6):
    """Gives the clear pixels around a picture its colour; black ones would leave a dark rim when Roblox scales it."""
    a = np.array(image.convert("RGBA")).astype(float)
    known = a[..., 3] > 0
    clear = ~known
    rgb = a[..., :3] * known[..., None]
    for _ in range(reach):
        total, count = np.zeros_like(rgb), np.zeros(known.shape)
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            total += np.roll(rgb * known[..., None], (dy, dx), (0, 1))
            count += np.roll(known, (dy, dx), (0, 1))
        new = ~known & (count > 0)
        rgb[new] = total[new] / count[new][:, None]
        known = known | new
    a[clear, :3] = rgb[clear]
    return Image.fromarray(a.round().astype("uint8"), "RGBA")


out = pathlib.Path(sys.argv[2])
out.mkdir(parents=True, exist_ok=True)
for path in sorted(pathlib.Path(sys.argv[1]).glob("sheet_*.png")):
    image = Image.open(path).convert("RGBa")  # premultiplied, or the clear pixels darken the edges
    small = image.resize((image.width // 4, image.height // 4), Image.LANCZOS).convert("RGBA")
    # exactly 1024, so that Roblox leaves it alone and one pixel stays one pixel
    sheet = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
    sheet.paste(small, (0, 0))
    sheet = bleed(sheet)
    sheet.save(out / path.name, optimize=True)
    print(path.name, sheet.size)
