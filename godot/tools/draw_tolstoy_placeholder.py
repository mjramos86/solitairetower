"""Draws the PLACEHOLDER art for Leo Tolstoy, until the real portrait is painted.

    python3 tools/draw_tolstoy_placeholder.py

writes
    assets/patrons/leo_tolstoy_placeholder.png     512x512 compendium/call portrait
    assets/cards/backs/cardback_tolstoy.png         750x1050 card back

Both are deliberately plain and marked PLACEHOLDER so nobody mistakes them for
finished art: a sepia ground, the silhouette of an old man with a long beard,
and his initials in Cyrillic.
"""
import os
import random
from PIL import Image, ImageDraw, ImageFilter, ImageFont

random.seed(1828)  # his birth year, so the grain is the same on every run

SEPIA_DARK = (46, 32, 20)
SEPIA = (150, 116, 74)
SEPIA_LIGHT = (214, 186, 140)
INK = (30, 20, 12)


def _font(size):
    for path in ("/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf",
                 "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"):
        if os.path.exists(path):
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


def _grain(img, amount=18):
    px = img.load()
    w, h = img.size
    for y in range(h):
        for x in range(w):
            r, g, b = px[x, y]
            n = random.randint(-amount, amount)
            px[x, y] = (max(0, min(255, r + n)), max(0, min(255, g + n)), max(0, min(255, b + n)))
    return img


def _vignette(w, h):
    """A radial falloff, light in the middle, as on an old albumen print."""
    v = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(v)
    for i in range(40):
        t = i / 40
        inset_x, inset_y = int(w * 0.5 * t), int(h * 0.5 * t)
        d.ellipse((inset_x - w * 0.2, inset_y - h * 0.2, w - inset_x + w * 0.2, h - inset_y + h * 0.2),
                  fill=int(255 * t))
    return v.filter(ImageFilter.GaussianBlur(w // 12))


def _figure_mask(w, h):
    """Head, a long spreading beard, and heavy shoulders in a peasant blouse."""
    m = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(m)
    cx = w / 2
    s = w / 512
    d.ellipse((cx - 78 * s, 70 * s, cx + 78 * s, 250 * s), fill=255)             # head
    d.polygon([(cx - 92 * s, 190 * s), (cx + 92 * s, 190 * s),                  # beard
               (cx + 60 * s, 400 * s), (cx, 440 * s), (cx - 60 * s, 400 * s)], fill=255)
    d.pieslice((cx - 230 * s, 300 * s, cx + 230 * s, 760 * s), 180, 360, fill=255)  # shoulders
    return m.filter(ImageFilter.GaussianBlur(4 * s))


def portrait(out):
    w = h = 512
    ground = Image.new("RGB", (w, h), SEPIA_DARK)
    light = Image.new("RGB", (w, h), SEPIA_LIGHT)
    img = Image.composite(light, ground, _vignette(w, h))
    figure = Image.new("RGB", (w, h), INK)
    img = Image.composite(figure, img, _figure_mask(w, h))
    _grain(img)
    d = ImageDraw.Draw(img)
    d.text((w / 2, 478), "Л. Н. ТОЛСТОЙ", font=_font(30), fill=SEPIA_LIGHT, anchor="mm")
    d.text((w / 2, 26), "PLACEHOLDER", font=_font(20), fill=SEPIA, anchor="mm")
    img.save(out)
    print("drew", out)


def cardback(out):
    w, h = 750, 1050
    img = Image.new("RGB", (w, h), SEPIA_DARK)
    d = ImageDraw.Draw(img)
    # Double gilt border, like the other backs' frames.
    d.rounded_rectangle((18, 18, w - 18, h - 18), radius=34, outline=SEPIA_LIGHT, width=6)
    d.rounded_rectangle((40, 40, w - 40, h - 40), radius=24, outline=SEPIA, width=3)
    # The portrait in an oval medallion.
    portrait_path = out + ".tmp.png"
    portrait(portrait_path)
    face = Image.open(portrait_path).convert("RGB").resize((470, 470), Image.LANCZOS)
    os.remove(portrait_path)
    mask = Image.new("L", (470, 470), 0)
    ImageDraw.Draw(mask).ellipse((10, 0, 460, 470), fill=255)
    img.paste(face, ((w - 470) // 2, 220), mask)
    d.ellipse(((w - 470) // 2 + 10, 220, (w + 470) // 2 - 10, 690), outline=SEPIA_LIGHT, width=5)
    # A snowflake on either side of the medallion, for Russian Solitaire.
    for cx in (110, w - 110):
        for a in range(3):
            import math
            ang = math.pi / 3 * a
            dx, dy = 40 * math.cos(ang), 40 * math.sin(ang)
            d.line((cx - dx, 455 - dy, cx + dx, 455 + dy), fill=SEPIA_LIGHT, width=5)
    d.text((w / 2, 140), "ЛЕВ ТОЛСТОЙ", font=_font(54), fill=SEPIA_LIGHT, anchor="mm")
    d.text((w / 2, 800), "Ясная Поляна", font=_font(40), fill=SEPIA, anchor="mm")
    d.text((w / 2, 940), "PLACEHOLDER", font=_font(30), fill=SEPIA, anchor="mm")
    img.save(out)
    print("drew", out)


if __name__ == "__main__":
    here = os.path.dirname(os.path.abspath(__file__))
    portrait(os.path.join(here, "..", "assets", "patrons", "leo_tolstoy_placeholder.png"))
    cardback(os.path.join(here, "..", "assets", "cards", "backs", "cardback_tolstoy.png"))
