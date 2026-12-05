"""Draws the 28 shop-item icons as 32x32 pixel art, in code.

    python3 tools/draw_item_icons.py            # writes assets/items/<id>.png

Each icon function paints FLAT material colours on a 32x32 grid. `render`
then lights every material as a surface: a continuous light from the top
left across the material's own extent, darker rims where it ends, a warm tint
in the light and a cool one in the shade, a specular glint on metal, glass,
pearl and wax, and an outline in a deep tint of the colour it wraps. So an
icon is changed by editing its shapes; the look comes from one place.

Material colours are exact RGB keys: two shapes in the same colour are lit as
one surface. To light two parts separately, give them slightly different
colours (as GOLD and GOLD_D are).
"""
import math
import os
import sys
from PIL import Image, ImageDraw

N = 32

# ── Materials ────────────────────────────────────────────────────────────────
GOLD = (212, 168, 75)
GOLD_D = (150, 110, 40)
BRASS = (190, 150, 70)
PARCH = (232, 221, 184)
PARCH_D = (196, 178, 132)
WOOD = (122, 78, 42)
WOOD_D = (86, 52, 28)
WOOD_L = (160, 112, 64)
IRON = (70, 70, 78)
STEEL = (178, 186, 196)
STEEL_HI = (222, 228, 236)
SILVER = (205, 210, 220)
CRIMSON = (150, 24, 40)
CRIMSON_D = (100, 14, 26)
BLOOD = (170, 16, 24)
BLACK = (34, 30, 38)
OBSIDIAN = (28, 24, 40)
PEARL = (66, 60, 78)
PEARL_HI = (230, 230, 240)
CLOTH = (78, 92, 120)
CLOTH_D = (52, 62, 86)
LEATHER = (110, 40, 30)
WAX = (176, 28, 32)
ROPE = (196, 160, 104)
ROPE_D = (150, 116, 70)
GREEN_LIQ = (70, 170, 90)
GLASS = (170, 205, 220)
CRYSTAL = (120, 90, 190)
CRYSTAL_HI = (200, 180, 250)
FEATHER = (52, 56, 84)
FEATHER_HI = (104, 112, 150)
INK = (24, 22, 48)
FLAME = (255, 196, 70)
FLAME_HI = (255, 240, 180)
SPONGE = (214, 180, 90)
SPONGE_D = (160, 120, 50)
CORK = (170, 120, 70)
TWIG = (140, 100, 50)
HALO = (255, 236, 150)
WHITE = (240, 238, 230)
ROSE_RED = (196, 30, 46)
ROSE_WHITE = (240, 236, 226)
LEAF = (60, 120, 60)
VIOLET = (110, 70, 150)

SHINY = {STEEL, STEEL_HI, SILVER, GOLD, GOLD_D, BRASS, IRON, PEARL, WAX, GLASS,
         CRYSTAL, OBSIDIAN}
# Light sources and glints: never shaded, never darkened at the rim.
EMISSIVE = {FLAME, FLAME_HI, HALO, PEARL_HI, CRYSTAL_HI, STEEL_HI}


def new():
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img)


def c(rgb):
    return rgb + (255,)


# ══════════════════════════════════════════════════════════════════════════════
#  John Dee, and the original wares
# ══════════════════════════════════════════════════════════════════════════════

def scrying_glass():          # sticky-note
    img, d = new()
    d.polygon([(9, 26), (23, 26), (21, 22), (11, 22)], fill=c(GOLD_D))    # stand
    d.rectangle((7, 26, 25, 28), fill=c(GOLD))
    d.ellipse((6, 3, 26, 23), fill=c(CRYSTAL))
    d.ellipse((10, 7, 15, 12), fill=c(CRYSTAL_HI))
    d.point((19, 16), fill=c(CRYSTAL_HI)); d.point((17, 18), fill=c(CRYSTAL_HI))
    return img


def knotted_cord():           # rubber-band
    """A loop of rope closed by an overhand knot, its two ends hanging free."""
    img, d = new()
    d.ellipse((5, 2, 26, 22), outline=c(ROPE), width=3)                 # the loop
    for a in range(200, 520, 30):                                       # twist marks
        x = 15.5 + math.cos(math.radians(a)) * 9.2
        y = 12 + math.sin(math.radians(a)) * 8.7
        d.point((round(x), round(y)), fill=c(ROPE_D))
    d.line((13, 21, 8, 30), fill=c(ROPE), width=3)                      # loose ends
    d.line((18, 21, 23, 30), fill=c(ROPE), width=3)
    d.ellipse((11, 17, 20, 25), fill=c(ROPE_D))                         # the knot
    d.line((12, 19, 18, 23), fill=c(ROPE))                              # its crossing
    return img


def mortlake_brew():          # coffee
    img, d = new()
    d.rectangle((13, 3, 18, 7), fill=c(CORK))
    d.rectangle((12, 7, 19, 12), fill=c(GLASS))                          # neck
    d.ellipse((5, 10, 26, 29), fill=c(GLASS))                            # bulb
    d.chord((6, 11, 25, 28), 10, 170, fill=c(GREEN_LIQ))                 # liquid
    d.point((12, 22), fill=c(PEARL_HI)); d.point((17, 25), fill=c(PEARL_HI))  # bubbles
    d.point((19, 21), fill=c(PEARL_HI))
    return img


def quill_of_ravens():        # pencil
    """A broad raven's feather cut as a pen, its nib wet with ink. Blue-black
    with a lighter vane, so it reads against a dark background."""
    img, d = new()
    d.polygon([(28, 1), (30, 3), (24, 12), (15, 20), (10, 18), (16, 9)], fill=c(FEATHER_HI))  # vane
    d.polygon([(26, 3), (20, 10), (13, 17), (17, 9)], fill=c(FEATHER))
    for (x0, y0, x1, y1) in ((24, 6, 27, 4), (21, 9, 25, 8), (18, 12, 22, 12), (15, 15, 19, 15)):
        d.line((x0, y0, x1, y1), fill=c(FEATHER))                       # barbs
    d.line((29, 2, 7, 24), fill=c(PARCH_D))                             # shaft
    d.line((8, 23, 4, 28), fill=c(INK), width=2)                        # nib
    d.ellipse((2, 27, 6, 30), fill=c(INK))                              # ink drop
    return img


def sealing_wax():            # tape
    img, d = new()
    d.rectangle((11, 11, 20, 29), fill=c(WAX))                           # the stick
    d.rectangle((11, 11, 13, 29), fill=c(CRIMSON))
    d.polygon([(11, 11), (20, 11), (18, 14), (14, 13)], fill=c(CRIMSON_D))  # melted lip
    d.line((15, 11, 15, 8), fill=c(INK))                                 # wick
    d.polygon([(15, 1), (19, 7), (15, 9), (12, 7)], fill=c(FLAME))       # flame
    d.polygon([(15, 4), (17, 7), (15, 8), (14, 7)], fill=c(FLAME_HI))
    d.ellipse((19, 16, 22, 20), fill=c(CRIMSON_D))                       # a drip
    return img


def athame():                 # scissors
    img, d = new()
    d.polygon([(16, 2), (19, 6), (18, 19), (14, 19), (13, 6)], fill=c(STEEL))  # blade
    d.line((16, 4, 16, 18), fill=c(STEEL_HI))                                   # ridge
    d.rectangle((9, 19, 23, 21), fill=c(GOLD))                                   # guard
    d.rectangle((14, 22, 18, 27), fill=c(BLACK))                                 # grip
    d.ellipse((13, 26, 19, 31), fill=c(GOLD_D))                                  # pommel
    return img


def obsidian_mirror():        # magnifier
    img, d = new()
    d.rectangle((14, 22, 18, 30), fill=c(GOLD_D))                        # handle
    d.ellipse((4, 2, 28, 26), fill=c(GOLD))                              # rim
    d.ellipse((7, 5, 25, 23), fill=c(OBSIDIAN))                          # the black glass
    d.line((10, 9, 13, 7), fill=c(VIOLET)); d.line((10, 10, 11, 9), fill=c(VIOLET))
    return img


def wax_seal_press():         # stapler
    img, d = new()
    d.ellipse((11, 2, 20, 10), fill=c(WOOD_L))                           # knob
    d.polygon([(13, 9), (18, 9), (17, 19), (14, 19)], fill=c(WOOD))      # handle
    d.rectangle((10, 19, 21, 23), fill=c(BRASS))                         # matrix
    d.ellipse((5, 23, 26, 30), fill=c(WAX))                              # wax puddle
    d.ellipse((11, 24, 20, 29), fill=c(CRIMSON))                         # the impression
    return img


def philosophers_sponge():    # eraser
    img, d = new()
    d.polygon([(5, 12), (10, 6), (20, 5), (27, 10), (27, 22), (21, 27), (9, 27), (4, 21)],
        fill=c(SPONGE))
    for (x, y, r) in ((10, 12, 2), (17, 9, 1), (22, 14, 2), (12, 20, 2), (19, 21, 1), (8, 17, 1), (24, 20, 1)):
        d.ellipse((x - r, y - r, x + r, y + r), fill=c(SPONGE_D))
    d.point((15, 15), fill=c(PEARL_HI)); d.point((20, 17), fill=c(PEARL_HI))  # alchemical glints
    return img


def sealed_letter():          # envelope
    img, d = new()
    d.rectangle((3, 8, 28, 25), fill=c(PARCH))
    d.polygon([(3, 8), (28, 8), (15, 18)], fill=c(PARCH_D))              # the fold
    d.line((3, 25, 13, 16), fill=c(PARCH_D)); d.line((28, 25, 18, 16), fill=c(PARCH_D))
    d.ellipse((11, 13, 20, 22), fill=c(WAX))
    d.line((14, 17, 17, 17), fill=c(CRIMSON_D))
    return img


def brass_compass():          # paperclip
    img, d = new()
    d.ellipse((13, 1, 18, 6), fill=c(GOLD_D))                            # ring
    d.ellipse((3, 4, 28, 29), fill=c(BRASS))
    d.ellipse((6, 7, 25, 26), fill=c(PARCH))
    for a in (0, 90, 180, 270):                                          # cardinal ticks
        x = 15.5 + math.cos(math.radians(a)) * 8; y = 16.5 + math.sin(math.radians(a)) * 8
        d.point((round(x), round(y)), fill=c(WOOD_D))
    d.polygon([(15, 9), (17, 16), (15, 17), (14, 16)], fill=c(CRIMSON))  # needle north
    d.polygon([(15, 24), (14, 17), (15, 16), (17, 17)], fill=c(IRON))    # needle south
    return img


def astrolabe():              # calculator
    img, d = new()
    d.ellipse((13, 0, 18, 5), fill=c(GOLD_D))                            # throne ring
    d.ellipse((2, 4, 29, 31), fill=c(BRASS))
    d.ellipse((5, 7, 26, 28), fill=c(GOLD_D))
    d.ellipse((8, 10, 23, 25), fill=c(BRASS))
    d.line((5, 17, 26, 17), fill=c(GOLD))                                 # rete
    d.line((15, 7, 15, 28), fill=c(GOLD))
    d.arc((9, 11, 22, 24), 200, 340, fill=c(GOLD), width=1)
    d.line((7, 25, 24, 9), fill=c(IRON), width=2)                         # alidade
    d.ellipse((14, 16, 17, 19), fill=c(IRON))
    return img


def hermetic_casket():        # briefcase
    img, d = new()
    d.rectangle((3, 13, 28, 27), fill=c(WOOD))                           # body
    d.polygon([(3, 13), (5, 6), (26, 6), (28, 13)], fill=c(WOOD_L))      # lid
    d.rectangle((3, 12, 28, 14), fill=c(GOLD_D))                         # band
    d.rectangle((13, 15, 18, 21), fill=c(GOLD))                          # lock plate
    d.point((15, 18), fill=c(BLACK)); d.point((15, 19), fill=c(BLACK))
    # An alchemical sigil on the lid: a circle and cross.
    d.ellipse((13, 7, 18, 11), outline=c(GOLD))
    d.line((15, 7, 15, 11), fill=c(GOLD))
    for x in (4, 26):
        d.rectangle((x, 22, x + 1, 27), fill=c(GOLD_D))                  # corner fittings
    return img


def skeleton_key():           # spare-key
    img, d = new()
    d.ellipse((2, 2, 13, 13), fill=c(IRON))                              # bow
    d.ellipse((5, 5, 10, 10), fill=(0, 0, 0, 0))
    d.line((11, 11, 26, 26), fill=c(IRON), width=3)                      # shank
    d.polygon([(22, 26), (26, 22), (29, 25), (27, 27), (28, 29), (25, 29)], fill=c(STEEL))  # bit
    return img


def alchemists_cabinet():     # toolbox
    img, d = new()
    d.rectangle((4, 4, 27, 29), fill=c(WOOD))
    d.rectangle((4, 4, 27, 6), fill=c(WOOD_D))                           # cornice
    for y in (8, 15, 22):                                                # three drawers
        d.rectangle((7, y, 24, y + 5), fill=c(WOOD_L))
        d.rectangle((14, y + 2, 17, y + 3), fill=c(GOLD))                # pulls
    d.rectangle((8, 1, 11, 4), fill=c(GLASS)); d.rectangle((8, 0, 11, 0), fill=c(CORK))   # a bottle on top
    d.rectangle((18, 2, 22, 4), fill=c(GREEN_LIQ))
    return img


def angelic_besom():          # broom
    img, d = new()
    d.arc((14, 1, 30, 9), 180, 360, fill=c(HALO), width=2)               # a halo above
    d.line((23, 5, 12, 20), fill=c(WOOD_L), width=2)                     # handle
    d.polygon([(12, 18), (16, 21), (9, 31), (1, 28)], fill=c(TWIG))      # the bundle
    for (a, b) in (((11, 20), (3, 29)), ((13, 21), (6, 30)), ((14, 22), (9, 30))):
        d.line(a + b, fill=c(WOOD_D))
    d.rectangle((11, 18, 15, 20), fill=c(GOLD))                          # binding
    return img


def enochian_key():           # master-key
    img, d = new()
    d.polygon([(7, 1), (13, 4), (13, 10), (7, 13), (1, 10), (1, 4)], fill=c(GOLD))  # hex bow
    d.ellipse((5, 5, 9, 9), fill=c(CRYSTAL))                             # set stone
    d.line((10, 10, 26, 26), fill=c(GOLD_D), width=3)                    # shank
    d.polygon([(21, 25), (25, 21), (29, 25), (27, 27), (29, 29), (25, 29)], fill=c(GOLD))  # bit
    for (x, y) in ((16, 15), (19, 18)):                                  # sigils along it
        d.point((x, y), fill=c(CRYSTAL_HI))
    return img


def vial_of_quicksilver():    # extinguisher
    img, d = new()
    d.rectangle((13, 2, 18, 6), fill=c(CORK))
    d.rectangle((12, 6, 19, 9), fill=c(GLASS))
    d.rounded_rectangle((9, 9, 22, 29), radius=4, fill=c(GLASS))         # vial
    d.rounded_rectangle((10, 16, 21, 28), radius=3, fill=c(SILVER))      # the quicksilver
    d.ellipse((12, 17, 15, 19), fill=c(STEEL_HI))
    return img


def royal_seal():             # exec-chair
    img, d = new()
    d.ellipse((2, 2, 29, 29), fill=c(GOLD))
    d.ellipse((5, 5, 26, 26), fill=c(GOLD_D))
    # The Tudor rose: red outer petals, white inner, gold heart.
    for a in range(0, 360, 72):
        x = 15.5 + math.cos(math.radians(a - 90)) * 5.5; y = 15.5 + math.sin(math.radians(a - 90)) * 5.5
        d.ellipse((round(x) - 4, round(y) - 4, round(x) + 3, round(y) + 3), fill=c(ROSE_RED))
    for a in range(36, 396, 72):
        x = 15.5 + math.cos(math.radians(a - 90)) * 3; y = 15.5 + math.sin(math.radians(a - 90)) * 3
        d.ellipse((round(x) - 2, round(y) - 2, round(x) + 2, round(y) + 2), fill=c(ROSE_WHITE))
    d.ellipse((14, 14, 17, 17), fill=c(GOLD))
    return img


# ══════════════════════════════════════════════════════════════════════════════
#  Mary Stuart
# ══════════════════════════════════════════════════════════════════════════════

def nomenclator():
    img, d = new()
    d.ellipse((3, 3, 28, 28), fill=c(BRASS))
    d.ellipse((7, 7, 24, 24), fill=c(PARCH))
    d.ellipse((12, 12, 19, 19), fill=c(GOLD_D))
    for i in range(12):
        a = i * math.tau / 12
        x, y = 15.5 + math.cos(a) * 10.2, 15.5 + math.sin(a) * 10.2
        d.rectangle((round(x), round(y), round(x), round(y) + 1), fill=c(WOOD_D))
        a2 = a + math.tau / 24
        x2, y2 = 15.5 + math.cos(a2) * 6.4, 15.5 + math.sin(a2) * 6.4
        d.point((round(x2), round(y2)), fill=c(CRIMSON))
    d.ellipse((14, 14, 17, 17), fill=c(IRON))
    return img


def ale_cask():
    img, d = new()
    d.rounded_rectangle((6, 4, 25, 28), radius=6, fill=c(WOOD))
    for x in (10, 15, 20):
        d.line((x, 5, x, 27), fill=c(WOOD_D))
    for y in (8, 24):
        d.rectangle((6, y, 25, y + 1), fill=c(IRON))
    d.rectangle((6, 15, 25, 16), fill=c(IRON))
    d.rectangle((14, 11, 17, 12), fill=c(BLACK))
    d.point((15, 11), fill=c(PARCH))
    return img


def ledger():
    img, d = new()
    d.rectangle((7, 5, 25, 27), fill=c(PARCH_D))
    d.rectangle((5, 4, 23, 27), fill=c(LEATHER))
    d.rectangle((5, 4, 7, 27), fill=c(CRIMSON_D))
    d.rectangle((10, 9, 20, 14), fill=c(GOLD_D))
    d.line((11, 11, 19, 11), fill=c(GOLD))
    d.rectangle((21, 15, 25, 18), fill=c(GOLD))
    d.point((24, 16), fill=c(BLACK))
    return img


def dagger():
    img, d = new()
    d.polygon([(27, 3), (29, 5), (14, 20), (11, 17)], fill=c(STEEL))
    d.line((27, 4, 13, 18), fill=c(STEEL_HI))
    d.line((9, 15, 16, 22), fill=c(GOLD), width=2)
    d.line((11, 21, 6, 26), fill=c(LEATHER), width=3)
    d.ellipse((3, 25, 7, 29), fill=c(GOLD_D))
    for p in ((22, 9), (21, 10), (23, 9), (19, 12)):
        d.point(p, fill=c(BLOOD))
    d.point((24, 13), fill=c(BLOOD)); d.point((24, 14), fill=c(BLOOD))
    return img


def cloak():
    img, d = new()
    d.polygon([(16, 3), (22, 7), (25, 13), (28, 28), (4, 28), (7, 13), (10, 7)], fill=c(CLOTH))
    d.ellipse((11, 6, 21, 15), fill=c(CLOTH_D))
    d.ellipse((13, 8, 19, 14), fill=c(BLACK))
    for x0, x1 in ((12, 9), (16, 16), (20, 23)):
        d.line((x0, 17, x1, 27), fill=c(CLOTH_D))
    d.rectangle((14, 15, 18, 16), fill=c(GOLD_D))
    return img


def pearls():
    img, d = new()
    pts = []
    for i in range(11):
        a = math.pi * (1 - i / 10)
        pts.append((15.5 + math.cos(a) * 11, 7 + math.sin(a) * 13))
    d.line([(round(x), round(y)) for x, y in pts], fill=c(GOLD_D))
    for (x, y) in pts:
        d.ellipse((round(x) - 2, round(y) - 2, round(x) + 1, round(y) + 1), fill=c(PEARL))
    d.line((15, 20, 15, 22), fill=c(GOLD_D))
    d.ellipse((12, 22, 19, 29), fill=c(PEARL))
    for (x, y) in pts:
        d.point((round(x) - 1, round(y) - 1), fill=c(PEARL_HI))
    for p in ((14, 24), (13, 25), (14, 25)):
        d.point(p, fill=c(PEARL_HI))
    return img


def block():
    img, d = new()
    d.rectangle((2, 20, 29, 28), fill=c(WOOD))
    d.line((2, 24, 29, 24), fill=c(WOOD_D))
    d.rectangle((5, 18, 11, 20), fill=c(WOOD_D))
    d.line((24, 2, 20, 17), fill=c(WOOD_L), width=3)
    d.polygon([(14, 10), (21, 13), (21, 19), (14, 21), (12, 15)], fill=c(STEEL))
    d.line((12, 15, 14, 21), fill=c(STEEL_HI))
    d.rectangle((19, 12, 22, 15), fill=c(IRON))
    return img


def deed():
    img, d = new()
    d.rectangle((7, 6, 24, 25), fill=c(PARCH))
    d.ellipse((5, 4, 10, 9), fill=c(PARCH_D))
    d.rectangle((7, 4, 26, 8), fill=c(PARCH_D))
    d.ellipse((22, 4, 27, 9), fill=c(PARCH))
    d.rectangle((5, 23, 24, 27), fill=c(PARCH_D))
    for y in (11, 14, 17):
        d.line((10, y, 21, y), fill=c(WOOD_D))
    d.line((10, 20, 16, 20), fill=c(WOOD_D))
    d.ellipse((17, 18, 24, 25), fill=c(WAX))
    d.line((19, 25, 18, 29), fill=c(CRIMSON_D)); d.line((22, 25, 23, 29), fill=c(CRIMSON_D))
    return img


def estate():
    img, d = new()
    d.rectangle((4, 3, 27, 6), fill=c(GOLD_D))
    d.polygon([(5, 6), (26, 6), (26, 25), (15, 29), (5, 25)], fill=c(CRIMSON))
    for x in range(6, 26, 3):
        d.point((x, 7), fill=c(GOLD))
    d.polygon([(10, 19), (10, 13), (13, 16), (15.5, 11), (18, 16), (21, 13), (21, 19)], fill=c(GOLD))
    d.rectangle((10, 19, 21, 21), fill=c(GOLD_D))
    for x in (10, 15, 21):
        d.point((x, 12), fill=c(PEARL_HI))
    return img


# item id -> drawing
ICONS = {
    "sticky-note": scrying_glass, "rubber-band": knotted_cord, "coffee": mortlake_brew,
    "pencil": quill_of_ravens, "tape": sealing_wax, "scissors": athame,
    "magnifier": obsidian_mirror, "stapler": wax_seal_press, "eraser": philosophers_sponge,
    "envelope": sealed_letter, "paperclip": brass_compass, "calculator": astrolabe,
    "briefcase": hermetic_casket, "spare-key": skeleton_key, "toolbox": alchemists_cabinet,
    "broom": angelic_besom, "master-key": enochian_key, "extinguisher": vial_of_quicksilver,
    "exec-chair": royal_seal,
    "nomenclator": nomenclator, "ale-cask": ale_cask, "ledger": ledger, "dagger": dagger,
    "cloak": cloak, "pearls": pearls, "block": block, "deed": deed, "estate": estate,
}


# ══════════════════════════════════════════════════════════════════════════════
#  Lighting
# ══════════════════════════════════════════════════════════════════════════════

def _clamp(v):
    return max(0, min(255, int(round(v))))


def render(flat):
    W, H = flat.size
    src = flat.load()
    groups = {}
    for y in range(H):
        for x in range(W):
            px = src[x, y]
            if px[3]:
                groups.setdefault(px[:3], []).append((x, y))
    out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    po = out.load()
    for col, pts in groups.items():
        if col in EMISSIVE:
            for (x, y) in pts:
                po[x, y] = col + (255,)
            continue
        xs = [p[0] for p in pts]; ys = [p[1] for p in pts]
        x0, x1, y0, y1 = min(xs), max(xs), min(ys), max(ys)
        cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
        r = max(2.0, max(x1 - x0, y1 - y0) / 2)
        shiny = col in SHINY
        for (x, y) in pts:
            t = ((x - cx) + (y - cy)) / (2 * r)          # -1 lit .. +1 shade
            k = 1.0 - 0.38 * t
            rim = False
            for dx, dy in ((1, 0), (0, 1)):
                nx, ny = x + dx, y + dy
                if not (0 <= nx < W and 0 <= ny < H) or src[nx, ny][3] == 0 or src[nx, ny][:3] != col:
                    rim = True
            if rim:
                k *= 0.86
            rgb = [v * k for v in col]
            if t < 0:
                rgb = [rgb[0] + 10 * -t, rgb[1] + 6 * -t, rgb[2]]
            else:
                rgb = [rgb[0], rgb[1], rgb[2] + 10 * t]
            if shiny:
                sx, sy = cx - r * 0.45, cy - r * 0.45
                glow = max(0.0, 1.0 - math.hypot(x - sx, y - sy) / r * 1.6)
                rgb = [v + (255 - v) * glow * 0.75 for v in rgb]
            po[x, y] = (_clamp(rgb[0]), _clamp(rgb[1]), _clamp(rgb[2]), 255)
    final = out.copy(); pf = final.load()
    for y in range(H):
        for x in range(W):
            if po[x, y][3]:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < W and 0 <= ny < H and po[nx, ny][3]:
                    q = po[nx, ny]
                    pf[x, y] = (_clamp(q[0] * 0.28 + 6), _clamp(q[1] * 0.24 + 4), _clamp(q[2] * 0.30 + 10), 255)
                    break
    return final


if __name__ == "__main__":
    here = os.path.dirname(os.path.abspath(__file__))
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(here, "..", "assets", "items")
    os.makedirs(out, exist_ok=True)
    for item_id, draw in ICONS.items():
        render(draw()).save(os.path.join(out, f"{item_id}.png"))
    print(f"drew {len(ICONS)} icons into {os.path.normpath(out)}")
