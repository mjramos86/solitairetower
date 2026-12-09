class_name AssetPaths
extends RefCounted

## Central registry of every art / audio / font asset in the game.
##
## The original web build referenced files by loose string literals scattered
## through index.html. Keeping them in one place here means a renamed or missing
## file is a single edit, and scenes/main.tscn can verify the whole set loads.
##
## Web -> Godot filename mapping lives in godot/ASSET_MAP.md.

# ── Card backs ────────────────────────────────────────────────────────────────
# 750x1050 each. Keys match the `id` values used by the web build's CARDBACKS
# array so save data stays compatible.
const CARDBACKS := {
	"classic": "res://assets/cards/backs/cardback_tower.png",
	"cult": "res://assets/cards/backs/cardback_cult.jpg",
	"dee": "res://assets/cards/backs/cardback_dee.png",
	"marie": "res://assets/cards/backs/cardback_mary.png",
	# Placeholder art, drawn by tools/draw_tolstoy_placeholder.py.
	"tolstoy": "res://assets/cards/backs/cardback_tolstoy.png",
}

const DEFAULT_CARDBACK := "classic"

# ── Card faces ────────────────────────────────────────────────────────────────
# 52 painted faces (750x1050, transparent rounded corners), named
# Card_<rank>_<suit>.png. Suit files are indexed by Cards.Suit
# (SPADES, HEARTS, DIAMONDS, CLUBS); note the source spells clubs "cubs".
const CARD_FACE_DIR := "res://assets/cards/faces/"
const _SUIT_FILE := ["spades", "hearts", "diamonds", "cubs"]


## Path to a card's painted face, by suit index and rank (1=A … 13=K).
## Pixel-art icons for the shop items, drawn in code by tools/draw_item_icons.py
## (32x32, one PNG per item id). Returns null for an item with no icon yet, so
## callers fall back to the item's emoji.
const ITEM_ICONS_DIR := "res://assets/items/"


static func item_icon(item_id: String) -> Texture2D:
	var path := ITEM_ICONS_DIR + item_id + ".png"
	if item_id.is_empty() or not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


static func card_face(suit: int, rank: int) -> String:
	return "%sCard_%s_%s.png" % [CARD_FACE_DIR, Cards.RANK_NAMES[rank], _SUIT_FILE[suit]]

# ── Patron / compendium portraits ─────────────────────────────────────────────
const PATRONS := {
	"johndee": "res://assets/patrons/john_dee.jpg",
	"marie": "res://assets/patrons/mary_stuart_portrait.png",
	# Placeholder art, drawn by tools/draw_tolstoy_placeholder.py.
	"tolstoy": "res://assets/patrons/leo_tolstoy_placeholder.png",
	# The web build points this entry at "Cardback_cult2.png", which was deleted
	# from the repo and never replaced, so the compendium renders a broken image.
	# The cult leader card back is the intended stand-in.
	"cult": "res://assets/patrons/cult_of_patience.jpg",
}

# ── Intro cutscene stills ─────────────────────────────────────────────────────
# Ordered as they appear in the intro beat list.
const INTRO := {
	"click_1": "res://assets/intro/intro_click_1.png",
	"click_2": "res://assets/intro/intro_click_2.png",
	"click_3": "res://assets/intro/intro_click_3.png",
	"bounce": "res://assets/intro/intro_bounce.png",
	"face_glimpse": "res://assets/intro/intro_face_glimpse.jpg",
	"eyes_zoom": "res://assets/intro/intro_eyes_zoom.jpg",
	"eyes_pixel": "res://assets/intro/intro_eyes_pixel.png",
	"mouth_pixel": "res://assets/intro/intro_mouth_pixel.png",
	"office_worker_1": "res://assets/intro/intro_office_worker_1.png",
	"office_worker_2": "res://assets/intro/intro_office_worker_2.png",
	"cult": "res://assets/intro/intro_cult.jpg",
}

# ── UI / branding ─────────────────────────────────────────────────────────────
const UI := {
	"logo_sigil": "res://assets/ui/logo_sigil.png",
	"title_keyart": "res://assets/ui/title_keyart.jpg",
	"tower_static": "res://assets/ui/tower_static.jpg",
	"godot_logo": "res://assets/ui/godot_logo_dark.png",
}

# ── Animated tower (map screen) ───────────────────────────────────────────────
# The frames of "Tower Menu Animation 1400.mp4", decoded ahead of time because
# Godot cannot play MP4. 76 frames at 15 fps reproduce the original 5.07 s loop.
# The individual frames live in assets/tower/frames/ and are referenced by this
# SpriteFrames resource, so this one path is enough to pull in the whole loop.
const TOWER := {
	"animation": "res://assets/tower/tower_animation.tres",
}

const TOWER_SCENE := "res://scenes/tower_menu.tscn"

# ── Music ─────────────────────────────────────────────────────────────────────
const MUSIC_INTRO := "res://audio/music/intro_ambience.mp3"
const MUSIC_MAP := "res://audio/music/map_dark_and_stormy_night.mp3"

## One of these is picked per card game, avoiding an immediate repeat.
const MUSIC_GAME := [
	"res://audio/music/game_horror_creepy.mp3",
	"res://audio/music/game_spooky_piano.mp3",
	"res://audio/music/game_horror_piano.mp3",
]

# ── Sound effects ─────────────────────────────────────────────────────────────
const SFX := {
	"taken": "res://audio/sfx/card_taken.mp3",
	"moved": "res://audio/sfx/card_moved.mp3",
}

# ── Fonts ─────────────────────────────────────────────────────────────────────
# Cinzel / EB Garamond / Playfair Display ship as variable fonts: load the file
# once and wrap it in a FontVariation to select a weight, e.g.
#
#     var f := FontVariation.new()
#     f.base_font = load(AssetPaths.FONTS["display"])
#     f.variation_opentype = { "wght": 700 }
#
# Hybrid typography: Cinzel (a stately titling serif) carries headings, labels,
# buttons and UI chrome for period flavour, while Inter (a clean humanist sans)
# carries body prose — dialogue, bios, item descriptions, score rows — where
# readability matters most. The keys are semantic, so call sites and their
# font_at weights keep working; only the family behind each role changed.
# Both are variable fonts, so every weight resolves from one file each.
const _CINZEL := "res://fonts/Cinzel-Variable.ttf"
const _INTER := "res://fonts/Inter-Variable.ttf"
const FONTS := {
	"display": _CINZEL,      # headings / section labels (weights 500/600/700)
	"title": _CINZEL,        # big titles (700/900)
	"pixel": _CINZEL,        # UI chrome, buttons and short labels
	"body": _INTER,          # prose: dialogue, bios, descriptions
	"body_italic": _INTER,   # Inter ships no italic file; falls back to upright
	"mono": _INTER,          # score/number columns
	"dos": "res://fonts/ModernDOS8x8.ttf",  # boot "a game by" card — MS-DOS look
}

## Every asset expected to exist after a clean import, for the verification
## screen. The project ships no video, so there is nothing conditional here —
## every path below must resolve.
static func required_assets() -> Array[String]:
	var out: Array[String] = []
	for d in [CARDBACKS, PATRONS, INTRO, UI, TOWER, SFX, FONTS]:
		for k in d:
			var path: String = d[k]
			out.append(path)
	out.append(MUSIC_INTRO)
	out.append(MUSIC_MAP)
	for p in MUSIC_GAME:
		var path: String = p
		out.append(path)
	return out
