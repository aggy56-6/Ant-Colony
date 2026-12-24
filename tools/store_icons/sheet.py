"""sheet.py <icons folder> <out.png> [columns]   Every icon cut to a circle, at 512 and 64 pixels, with its file name."""
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

src, out = Path(sys.argv[1]), sys.argv[2]
files = [f for s in ("robux", "badges") for f in sorted((src / s).glob("*.png"))]
cols = int(sys.argv[3]) if len(sys.argv) > 3 else 4
W, H = 552, 660
sheet = Image.new("RGB", (cols * W, -(-len(files) // cols) * H), "#f3f1ec")
draw, font = ImageDraw.Draw(sheet), ImageFont.load_default(26)


def cut(im):
    big = Image.new("L", (im.width * 4, im.height * 4))
    ImageDraw.Draw(big).ellipse((0, 0, big.width - 1, big.height - 1), fill=255)
    return big.resize(im.size, Image.LANCZOS)


for i, f in enumerate(files):
    x, y = i % cols * W + 20, i // cols * H + 20
    im = Image.open(f).convert("RGB")
    assert im.size == (512, 512), f
    sheet.paste(im, (x, y), cut(im))
    small = im.resize((64, 64), Image.LANCZOS)
    sheet.paste(small, (x + 20, y + 536), cut(small))
    draw.text((x + 104, y + 552), f"{f.parent.name}/{f.name}", fill="#222222", font=font)
sheet.save(out)
