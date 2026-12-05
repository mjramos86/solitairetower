class_name ItemCard
extends RefCounted

## The hover card that explains a shop item, in the Compendium's style: a dark
## panel with a dim-gold frame, a Cinzel gold title, Inter prose. One builder
## serves both places an item is explained — an inventory slot on the toolbar
## and an offer at the patron's stall — so the two read as the same object.

const PAGE_TEXT := Color("f0ede5")       # the Compendium's page prose
const GOLD_RULE := Color(0.831, 0.659, 0.294, 0.18)
const USABLE := Color("4dff91")
const UNUSABLE := Color("ff6b6b")


## Builds the card. `price` > 0 adds the cost, for an item still on offer.
static func build(item: Dictionary, price := 0) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_to_group("item_tooltip")
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.custom_minimum_size = Vector2(320, 0)
	panel.add_theme_stylebox_override("panel", UITheme.card_frame())

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)

	# Title row: the icon, the name, and the tier as a small gold capital line.
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	col.add_child(head)
	head.add_child(icon_node(item, 48))
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", 0)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(titles)
	var name_lbl := Label.new()
	name_lbl.text = Locale.t(String(item.get("name", "")))
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_lbl.add_theme_font_override("font", UITheme.font_at("display", 600))
	name_lbl.add_theme_font_size_override("font_size", 21)
	name_lbl.add_theme_color_override("font_color", UITheme.GOLD)
	titles.add_child(name_lbl)
	var tier := int(item.get("tier", 0))
	if tier >= 0 and tier < GameData.TIER_NAMES.size():
		var tier_lbl := Label.new()
		tier_lbl.text = Locale.t(String(GameData.TIER_NAMES[tier]))
		tier_lbl.add_theme_font_override("font", UITheme.font("pixel"))
		tier_lbl.add_theme_font_size_override("font_size", 13)
		tier_lbl.add_theme_color_override("font_color", Color(UITheme.GOLD, 0.65))
		titles.add_child(tier_lbl)

	col.add_child(_rule())

	var desc := Label.new()
	desc.text = Locale.t(String(item.get("desc", "")))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_override("font", UITheme.font("body"))
	desc.add_theme_font_size_override("font_size", 16)
	desc.add_theme_color_override("font_color", PAGE_TEXT)
	col.add_child(desc)

	var use := Label.new()
	use.text = Locale.t(String(item.get("use", "")))
	use.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	use.add_theme_font_override("font", UITheme.font("body"))
	use.add_theme_font_size_override("font_size", 14)
	use.add_theme_color_override("font_color", UITheme.TEXT_DIM)
	col.add_child(use)

	col.add_child(_rule())

	# Footer: whether it works in the variant on the table, and the cost.
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	col.add_child(foot)
	var usable := ItemEffects.usable_in(String(item.get("effect", "")), RunState.gtype)
	var variant: String = Locale.t(GameData.NAMES.get(RunState.gtype, RunState.gtype))
	var verdict := Label.new()
	verdict.text = (Locale.t("✓ Usable in %s") % variant) if usable \
		else (Locale.t("✗ No effect in %s") % variant)
	verdict.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	verdict.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	verdict.add_theme_font_override("font", UITheme.font("body"))
	verdict.add_theme_font_size_override("font_size", 14)
	verdict.add_theme_color_override("font_color", USABLE if usable else UNUSABLE)
	foot.add_child(verdict)
	if price > 0:
		var cost := Label.new()
		cost.text = "⏳ %d" % price
		cost.add_theme_font_override("font", UITheme.font_at("display", 700))
		cost.add_theme_font_size_override("font_size", 18)
		cost.add_theme_color_override("font_color", UITheme.GOLD)
		foot.add_child(cost)
	return panel


## The item's pixel-art icon at `size` pixels, kept crisp; or, for an item with
## no icon yet, its emoji.
static func icon_node(item: Dictionary, size: int) -> Control:
	var tex := AssetPaths.item_icon(String(item.get("id", "")))
	if tex != null:
		var pic := TextureRect.new()
		pic.texture = tex
		pic.custom_minimum_size = Vector2(size, size)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return pic
	var glyph := Label.new()
	glyph.text = String(item.get("icon", ""))
	# Explicit, so the emoji fallback applies wherever the card is shown.
	glyph.add_theme_font_override("font", UITheme.font("body"))
	glyph.add_theme_font_size_override("font_size", int(size * 0.66))
	glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return glyph


static func _rule() -> HSeparator:
	var sep := HSeparator.new()
	var line := StyleBoxLine.new()
	line.color = GOLD_RULE
	line.thickness = 1
	sep.add_theme_stylebox_override("separator", line)
	sep.add_theme_constant_override("separation", 4)
	return sep
