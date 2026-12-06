"""Draws the placeholder portrait of the Unknown Russian Time Patron.

    python3 tools/draw_unknown_russian.py   # writes assets/patrons/unknown_russian.png

He has only ever been glimpsed through a broken transmission, so the portrait
is that glimpse: television snow, scanlines, and the dark head-and-shoulders
silhouette of a figure, barely resolved out of the noise.
"""
import os
import random
from PIL import Image, ImageDraw, ImageFilter

S = 512
random.seed(1917)  # fixed, so the portrait is the same on every run


def main(out):
    # Television snow, a little blue-grey, like the dialogue glitch.
    snow = Image.new("RGB", (S, S))
    px = snow.load()
    for y in range(S):
        for x in range(S):
            v = random.randint(40, 200)
            px[x, y] = (v - 10, v - 4, v + 8)
    snow = snow.resize((S // 4, S // 4), Image.NEAREST).resize((S, S), Image.NEAREST)

    # The figure: a plain head-and-shoulders silhouette, nothing to identify him.
    mask = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(mask)
    d.ellipse((180, 110, 332, 300), fill=255)                      # head
    d.rectangle((226, 280, 286, 350), fill=255)                    # neck
    d.pieslice((60, 330, 452, 700), 180, 360, fill=255)            # shoulders
    mask = mask.filter(ImageFilter.GaussianBlur(6))

    figure = Image.new("RGB", (S, S), (14, 12, 20))
    img = Image.composite(figure, snow, mask)
    # Let some snow through the figure too: he is not quite there.
    img = Image.blend(img, snow, 0.18)

    # Scanlines and a few torn horizontal bands, as in a failing signal.
    d = ImageDraw.Draw(img)
    for y in range(0, S, 4):
        d.line((0, y, S, y), fill=(0, 0, 0), width=1)
    for _ in range(5):
        y = random.randint(60, S - 60)
        h = random.randint(3, 9)
        shift = random.randint(-30, 30)
        band = img.crop((0, y, S, y + h))
        img.paste(band, (shift, y))
    img.save(out)
    print("drew", out)


if __name__ == "__main__":
    here = os.path.dirname(os.path.abspath(__file__))
    main(os.path.join(here, "..", "assets", "patrons", "unknown_russian.png"))
