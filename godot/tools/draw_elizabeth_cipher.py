"""Draws the placeholder portrait for Elizabeth I's compendium entry.

    python3 tools/draw_elizabeth_cipher.py   # writes assets/patrons/elizabeth_cipher.png

Until she has a painted portrait, her entry shows her royal cipher: the
letters E R (Elizabeth Regina) under a crown, in gold on Tudor crimson, the
way it was carved and stamped on the things that were hers.
"""
import os
import random
from PIL import Image, ImageDraw, ImageFont, ImageFilter

S = 512
GOLD = (212, 168, 75)
GOLD_DARK = (138, 102, 38)
CRIMSON = (92, 14, 24)
CRIMSON_DARK = (40, 6, 12)
random.seed(1533)  # fixed, so the portrait is the same on every run


def main(here, out):
    font_path = os.path.join(here, "..", "fonts", "Cinzel-Variable.ttf")
    font = ImageFont.truetype(font_path, 230)
    try:
        font.set_variation_by_axes([700])
    except (OSError, AttributeError):
        pass

    # Crimson velvet: a radial falloff to the corners, with a fine grain.
    img = Image.new("RGB", (S, S), CRIMSON_DARK)
    px = img.load()
    for y in range(S):
        for x in range(S):
            d = (((x - S / 2) ** 2 + (y - S / 2) ** 2) ** 0.5) / (S * 0.72)
            k = max(0.0, 1.0 - d)
            g = random.randint(-6, 6)
            px[x, y] = tuple(int(CRIMSON_DARK[i] + (CRIMSON[i] - CRIMSON_DARK[i]) * k) + g
                             for i in range(3))

    # The gold work goes on its own layer so it can carry a soft shadow.
    gold = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(gold)

    # Crown: a band, five points topped with pearls, and an arch.
    d.rounded_rectangle((150, 168, 362, 196), radius=6, fill=255)
    for i, x in enumerate([158, 207, 256, 305, 354]):
        top = 96 if i == 2 else (114 if i in (1, 3) else 128)
        d.polygon([(x - 18, 172), (x + 18, 172), (x, top)], fill=255)
        d.ellipse((x - 9, top - 16, x + 9, top + 2), fill=255)
    d.ellipse((244, 66, 268, 90), fill=255)            # orb on top
    d.rectangle((253, 54, 259, 70), fill=255)           # cross, upright
    d.rectangle((246, 59, 266, 64), fill=255)           # cross, bar

    # The cipher itself.
    for letter, cx in (("E", 178), ("R", 334)):
        box = d.textbbox((0, 0), letter, font=font)
        w, h = box[2] - box[0], box[3] - box[1]
        d.text((cx - w / 2 - box[0], 236 - box[1]), letter, font=font, fill=255)

    # A thin double frame.
    d.rectangle((22, 22, S - 23, S - 23), outline=255, width=4)
    d.rectangle((36, 36, S - 37, S - 37), outline=255, width=2)

    shadow = gold.filter(ImageFilter.GaussianBlur(5))
    img.paste((14, 2, 6), (6, 8), shadow)

    # Gilding: lighter at the top of each shape, darker towards the foot.
    ramp = Image.new("RGB", (S, S))
    rp = ramp.load()
    for y in range(S):
        t = y / S
        for x in range(S):
            rp[x, y] = tuple(int(GOLD[i] * (1.12 - 0.35 * t)) if i < 3 else 0 for i in range(3))
    edge = gold.filter(ImageFilter.FIND_EDGES)
    img.paste(ramp, (0, 0), gold)
    img.paste(GOLD_DARK, (0, 0), edge)
    img.save(out)
    print("drew", out)


if __name__ == "__main__":
    here = os.path.dirname(os.path.abspath(__file__))
    main(here, os.path.join(here, "..", "assets", "patrons", "elizabeth_cipher.png"))
