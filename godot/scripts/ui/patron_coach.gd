extends Control

## The run's patron, watching the table from the bottom-right corner, who speaks
## up whenever the board refuses a move and names the rule that refused it.
##
## Why a portrait and not a toast: a refused move used to be a 200ms shake and
## nothing else, so a player who did not already know the rule learned nothing —
## the Spider deal that stops while a column is empty read as a broken button.
## The patron is already the run's framing device (they stock the shop and carry
## the story), so the explanation arrives in a voice the game has established
## rather than as a system message.
##
## Mounted as a sibling of the felt rather than a child of it: _rebuild() frees
## every child of the felt on each move, and the coach has to outlive that.
## A plain Control reports no minimum size of its own, so nothing here can push
## the board's layout around.

## The patron and the stall are one column now, so they share a width. The
## board reserves exactly this much on its right — see game_screen._rebuild —
## which is what keeps a deep Spider column from growing into the stall.
const COLUMN_W := 250.0
const PORTRAIT_W := COLUMN_W
const PORTRAIT_H := 196.0
const BUBBLE_MAX_W := 560.0
## The How to play briefing is a paragraph, not a line, so it gets its own width.
const BRIEFING_W := 760.0
## Space the whole column needs, including the margin it keeps from the felt's
## corner. The board subtracts this before sizing its cards.
static func reserved_width() -> float:
	return COLUMN_W + EDGE * 2.0
const EDGE := 18.0          # gap kept from the felt's bottom-right corner
const FADE := 0.18
## How long a line stays up: a floor, plus reading time per character, capped so
## a long line cannot sit over the table forever.
const DWELL_MIN := 3.2
const DWELL_PER_CHAR := 0.045
const DWELL_MAX := 7.0

## Variants whose briefing the player has already been handed, on the profile so
## it is remembered across runs and sessions.
const SEEN_BRIEFINGS := "seen_variant_briefings"

var _frame: PanelContainer
var _portrait: TextureRect
var _name_label: Label
var _tail: BubbleTail
var _bubble: PanelContainer
var _label: Label
var _tween: Tween
var _hide_timer: SceneTreeTimer
var _patron := ""
var _row: HBoxContainer
var _help_button: Button
var _mute_button: Button
## The stall sits under the portrait and is always open: a shop you have to
## remember to look in is a shop players forget exists, and the whole point of
## moving it into the floor was that it should be where the decision is made.
var _shop_panel: VBoxContainer
## Holds the hover card of the offer under the pointer.
var _card_layer: CanvasLayer
var _shop_frame: PanelContainer
## A briefing stays up until it is dismissed; a reaction retires on its own.
var _sticky := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	set_patron(RunState.patron)
	# The language picker can be reached mid-run through the pause menu, and the
	# two button labels are the only text here that is not rebuilt on each line.
	Locale.changed.connect(_relabel)
	# Gold arrives while the stall is open, so what is affordable changes under
	# the player's eyes. Only redraws when the stall is actually showing.
	# The stall is always on screen, so it follows the purse continuously: gold
	# arrives as the board advances and what is affordable changes under the
	# player's eyes.
	RunState.state_changed.connect(_rebuild_shop)
	Locale.changed.connect(_rebuild_shop)
	_show_mute_state(is_muted())


func _build() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.alignment = BoxContainer.ALIGNMENT_END
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	_row = row
	# A corner preset bakes the offsets from the size the row has at the moment
	# it is applied, so applying it here (empty, zero-sized) would pin a zero-
	# sized rect to the corner and nothing would ever draw. It is re-applied
	# whenever the content or the felt changes size instead — see _place().
	row.minimum_size_changed.connect(_place)
	resized.connect(_place)

	# ── The bubble, to the left of the portrait, its tail pointing back at it ──
	_tail = BubbleTail.new()
	_tail.dir = "right"
	_tail.offset = 30.0
	_tail.apply_margin()
	_tail.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	# Transparent to the board while a reaction is up, clickable while a briefing
	# is: the panel covers part of the felt, so it must be dismissable by the
	# obvious gesture and not only by the button that opened it.
	_tail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tail.gui_input.connect(_on_bubble_input)
	_tail.modulate.a = 0.0
	_tail.visible = false
	row.add_child(_tail)

	_bubble = PanelContainer.new()
	var bubble_box := StyleBoxFlat.new()
	bubble_box.bg_color = Color.WHITE
	bubble_box.border_width_left = 3
	bubble_box.border_width_top = 3
	bubble_box.border_width_right = 3
	bubble_box.border_width_bottom = 3
	bubble_box.border_color = Color.BLACK
	bubble_box.shadow_color = Color(0, 0, 0, 0.55)
	bubble_box.shadow_size = 5
	# The hard comic shadow falls away from the tail, not across it: a shadow
	# offset to the right would be painted over the triangle (the bubble draws
	# after the tail it sits in) and split the tail off the bubble.
	bubble_box.shadow_offset = Vector2(-5, 5)
	bubble_box.content_margin_left = 20
	bubble_box.content_margin_right = 20
	bubble_box.content_margin_top = 16
	bubble_box.content_margin_bottom = 16
	_bubble.add_theme_stylebox_override("panel", bubble_box)
	_bubble.custom_minimum_size.x = BUBBLE_MAX_W
	_tail.add_child(_bubble)

	_label = Label.new()
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.add_theme_font_override("font", UITheme.font("body"))  # spoken prose → Inter
	_label.add_theme_font_size_override("font_size", 21)
	_label.add_theme_color_override("font_color", Color.BLACK)
	_bubble.add_child(_label)

	# ── The portrait, framed like the rest of the Windows-95 chrome ──
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	column.size_flags_vertical = Control.SIZE_SHRINK_END
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(column)

	# Two controls sit above the portrait: the briefing on demand, and the switch
	# that silences everything the patron says unasked.
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 4)
	buttons.alignment = BoxContainer.ALIGNMENT_END
	column.add_child(buttons)

	_help_button = _corner_button("HOW TO PLAY")
	_help_button.pressed.connect(_on_help_pressed)
	buttons.add_child(_help_button)

	_mute_button = _corner_button("MUTE")
	# The W95 theme draws a held-down toggle sunken, but at this size that alone
	# is too quiet to read as state, so the label names the state too and the
	# portrait dims with it.
	_mute_button.toggle_mode = true
	_mute_button.button_pressed = is_muted()
	_mute_button.toggled.connect(_on_mute_toggled)
	buttons.add_child(_mute_button)

	# The whole column wears the Compendium's look: dark panels, a dim-gold
	# frame, Cinzel gold for names and prices.
	_frame = PanelContainer.new()
	_frame.add_theme_stylebox_override("panel", _gold_frame(Vector4(2, 2, 2, 0), 3, true))
	column.add_child(_frame)

	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = Vector2(PORTRAIT_W, PORTRAIT_H)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(_portrait)



	# The name plate: the Compendium's titlebar, dark brown under a gold rule.
	var strip := PanelContainer.new()
	var strip_box := StyleBoxFlat.new()
	strip_box.bg_color = UITheme.W95_TITLEBAR2
	strip_box.border_width_left = 2
	strip_box.border_width_right = 2
	strip_box.border_width_top = 1
	strip_box.border_width_bottom = 1
	strip_box.border_color = UITheme.GOLD_DIM
	strip_box.content_margin_left = 8
	strip_box.content_margin_right = 8
	strip_box.content_margin_top = 5
	strip_box.content_margin_bottom = 5
	strip.add_theme_stylebox_override("panel", strip_box)
	column.add_child(strip)

	_name_label = Label.new()
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.add_theme_font_override("font", UITheme.font_at("display", 700))
	_name_label.add_theme_font_size_override("font_size", 15)
	_name_label.add_theme_color_override("font_color", UITheme.GOLD)
	strip.add_child(_name_label)

	_shop_frame = PanelContainer.new()
	_shop_frame.add_theme_stylebox_override("panel", _gold_frame(Vector4(2, 0, 2, 2), 10, false))
	_shop_frame.custom_minimum_size.x = COLUMN_W
	column.add_child(_shop_frame)

	_shop_panel = VBoxContainer.new()
	_shop_panel.add_theme_constant_override("separation", 6)
	_shop_frame.add_child(_shop_panel)
	_rebuild_shop()

	_place.call_deferred()


## Redraws the stall from RunState. Called on open and after every purchase or
## reroll, because both change what is on offer and what the player can afford.
func _rebuild_shop() -> void:
	if _shop_panel == null:
		return
	_hide_offer_card()
	for child in _shop_panel.get_children():
		_shop_panel.remove_child(child)
		child.queue_free()

	# The stall's name, as the Compendium titles a page.
	var shop_name := String(GameData.PATRON_SHOP_NAMES.get(RunState.patron, ""))
	if shop_name != "":
		var title := Label.new()
		title.text = Locale.t(shop_name)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title.add_theme_font_override("font", UITheme.font_at("display", 700))
		title.add_theme_font_size_override("font_size", 18)
		title.add_theme_color_override("font_color", UITheme.GOLD)
		_shop_panel.add_child(title)

	# The purse, set off by a faint gold rule like the Compendium's Time Energy
	# strip.
	var purse_strip := PanelContainer.new()
	var purse_box := StyleBoxFlat.new()
	purse_box.bg_color = Color(0, 0, 0, 0)
	purse_box.border_width_bottom = 1
	purse_box.border_color = GOLD_RULE
	purse_box.content_margin_bottom = 6
	purse_strip.add_theme_stylebox_override("panel", purse_box)
	_shop_panel.add_child(purse_strip)
	var purse := Label.new()
	purse.text = Locale.t("⏳ %d · %d left") % [RunState.gold, RunState.shop_buys_left()]
	purse.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	purse.add_theme_font_override("font", UITheme.font_at("display", 600))
	purse.add_theme_font_size_override("font_size", 16)
	purse.add_theme_color_override("font_color", UITheme.GOLD)
	purse_strip.add_child(purse)

	if RunState.shop_buys_left() <= 0 or RunState.shop_items.is_empty():
		var done := Label.new()
		done.text = Locale.t("The patron has nothing left for you this floor.")
		done.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		done.add_theme_font_override("font", UITheme.font("body"))
		done.add_theme_font_size_override("font_size", 15)
		done.add_theme_color_override("font_color", UITheme.TEXT_DIM)
		_shop_panel.add_child(done)
		return

	for item in RunState.shop_items:
		_shop_panel.add_child(_offer_button(item))

	var reroll := Button.new()
	reroll.text = Locale.t("⟳ Reroll (%d)") % GameData.REROLL_COST
	reroll.focus_mode = Control.FOCUS_NONE
	reroll.add_theme_font_override("font", UITheme.font("pixel"))
	reroll.add_theme_font_size_override("font_size", 15)
	_style_ghost(reroll)
	reroll.disabled = RunState.gold < GameData.REROLL_COST
	reroll.pressed.connect(func():
		if RunState.shop_reroll():
			AudioManager.card_taken()
			_rebuild_shop()
			_place.call_deferred())
	_shop_panel.add_child(reroll)



## One offer: its glyph, its name and its price, as a single button. Disabled —
## rather than hidden — when it cannot be afforded, so the player can see what
## they are saving toward.
func _offer_button(item: Dictionary) -> Button:
	var price := int(item.get("price", 0))
	var button := Button.new()
	var tex := AssetPaths.item_icon(String(item.get("id", "")))
	if tex != null:
		button.icon = tex
		button.add_theme_constant_override("icon_max_width", 32)
		button.add_theme_constant_override("h_separation", 10)
		button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		button.text = "%s\n⏳ %d" % [Locale.t(String(item.get("name", ""))), price]
	else:
		button.text = "%s %s\n⏳ %d" % [item.get("icon", ""),
			Locale.t(String(item.get("name", ""))), price]
	button.focus_mode = Control.FOCUS_NONE
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.add_theme_font_override("font", UITheme.font_at("display", 600))
	button.add_theme_font_size_override("font_size", 16)
	# Hovering an offer shows the same item card as an inventory slot, beside
	# the stall. (Godot's own tooltip could not size the card: it came up as
	# an empty, overlong panel.)
	button.mouse_entered.connect(_show_offer_card.bind(item, button))
	button.mouse_exited.connect(_hide_offer_card)
	_style_offer(button)
	button.disabled = RunState.gold < price \
		or RunState.inventory.size() >= GameData.INVENTORY_SLOTS
	button.pressed.connect(func():
		if RunState.shop_buy(item):
			AudioManager.card_moved()
			_rebuild_shop()
			_place.call_deferred())
	return button


## The three cues that the patron is silenced: a sunken switch, a label naming
## the state rather than the action, and a portrait that has stepped back.
func _show_mute_state(muted: bool) -> void:
	_mute_button.text = Locale.t("MUTED") if muted else Locale.t("MUTE")
	_portrait.modulate = Color(1, 1, 1, 0.55) if muted else Color.WHITE


## Re-applies the button labels in the current language.
func _relabel() -> void:
	_help_button.text = Locale.t("HOW TO PLAY")
	_show_mute_state(is_muted())
	# set_patron short-circuits on an unchanged id, so clear it to force the name
	# strip (one patron is known by a translated alias) through the new map.
	_patron = ""
	set_patron(RunState.patron)


## A small Windows-95 button sized for the corner; the theme supplies the bevel.
func _corner_button(label: String) -> Button:
	var button := Button.new()
	button.text = Locale.t(label)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_override("font", UITheme.font("pixel"))
	button.add_theme_font_size_override("font_size", 14)
	_style_ghost(button)
	return button


# ══════════════════════════════════════════════════════════════════════════════
#  The Compendium's look, for the stall
# ══════════════════════════════════════════════════════════════════════════════

const GOLD_RULE := Color(0.831, 0.659, 0.294, 0.18)
const GOLD_WASH := Color(0.831, 0.659, 0.294, 0.12)


## The item card for an offer, to the left of the stall and level with the
## offer, kept on screen. It lives on its own canvas layer so the board and the
## stall never draw over it.
func _show_offer_card(item: Dictionary, anchor: Control) -> void:
	_hide_offer_card()
	if _card_layer == null:
		_card_layer = CanvasLayer.new()
		_card_layer.layer = 60
		add_child(_card_layer)
	var card := ItemCard.build(item, int(item.get("price", 0)))
	_card_layer.add_child(card)
	await get_tree().process_frame  # let the card compute its size first
	if not is_instance_valid(card) or not is_instance_valid(anchor):
		return
	var slot := anchor.get_global_rect()
	var x := slot.position.x - card.size.x - 12.0
	var y := clampf(slot.position.y, 8.0, 1080.0 - card.size.y - 8.0)
	card.global_position = Vector2(maxf(x, 8.0), y)


func _hide_offer_card() -> void:
	if _card_layer == null:
		return
	for child in _card_layer.get_children():
		_card_layer.remove_child(child)
		child.queue_free()


## The dark panel and dim-gold frame of the Compendium. `borders` is
## left, top, right, bottom.
static func _gold_frame(borders: Vector4, pad: int, round_top: bool) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = UITheme.BG_PANEL
	s.border_width_left = int(borders.x)
	s.border_width_top = int(borders.y)
	s.border_width_right = int(borders.z)
	s.border_width_bottom = int(borders.w)
	s.border_color = UITheme.GOLD_DIM
	if round_top:
		s.corner_radius_top_left = 6
		s.corner_radius_top_right = 6
	else:
		s.corner_radius_bottom_left = 6
		s.corner_radius_bottom_right = 6
	s.set_content_margin_all(pad)
	return s


static func _box(bg: Color, border: Color, pad := Vector2(12, 8)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_border_width_all(1)
	s.border_color = border
	s.set_corner_radius_all(4)
	s.content_margin_left = pad.x
	s.content_margin_right = pad.x
	s.content_margin_top = pad.y
	s.content_margin_bottom = pad.y
	return s


## The Compendium's Prev / Next buttons: gold text, a faint gold outline that
## brightens on hover.
static func _style_ghost(b: Button) -> void:
	b.add_theme_color_override("font_color", UITheme.GOLD)
	b.add_theme_color_override("font_hover_color", UITheme.GOLD)
	b.add_theme_color_override("font_pressed_color", UITheme.GOLD)
	b.add_theme_color_override("font_disabled_color", Color(UITheme.GOLD_DIM, 0.6))
	b.add_theme_stylebox_override("normal", _box(Color(0, 0, 0, 0.35), Color(UITheme.GOLD, 0.4), Vector2(10, 4)))
	b.add_theme_stylebox_override("hover", _box(GOLD_WASH, UITheme.GOLD, Vector2(10, 4)))
	b.add_theme_stylebox_override("pressed", _box(GOLD_WASH, UITheme.GOLD, Vector2(10, 4)))
	b.add_theme_stylebox_override("disabled", _box(Color(0, 0, 0, 0.35), GOLD_RULE, Vector2(10, 4)))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


## An offer reads like a Compendium entry in its left list: parchment-light
## Cinzel on dark, a gold wash and gold edge on hover, dimmed when unaffordable.
static func _style_offer(b: Button) -> void:
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_color_override("font_color", UITheme.TEXT)
	b.add_theme_color_override("font_hover_color", UITheme.GOLD)
	b.add_theme_color_override("font_pressed_color", UITheme.GOLD)
	b.add_theme_color_override("font_disabled_color", Color(UITheme.TEXT, 0.4))
	b.add_theme_stylebox_override("normal", _box(Color(1, 1, 1, 0.03), GOLD_RULE))
	b.add_theme_stylebox_override("hover", _box(GOLD_WASH, UITheme.GOLD))
	b.add_theme_stylebox_override("pressed", _box(Color(0.831, 0.659, 0.294, 0.2), UITheme.GOLD))
	b.add_theme_stylebox_override("disabled", _box(Color(0, 0, 0, 0.25), Color(1, 1, 1, 0.05)))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


## Whether the patron's unasked commentary is switched off. Stored on the
## profile, so it survives the run and the session.
func is_muted() -> bool:
	return bool(SaveManager.profile.get("patron_coach_muted", false))


func _on_mute_toggled(pressed: bool) -> void:
	SaveManager.profile["patron_coach_muted"] = pressed
	SaveManager.mark_dirty()
	_show_mute_state(pressed)
	# Silence takes effect at once, but never swallows a briefing the player
	# asked for and is still reading.
	if pressed and not _sticky:
		hide_line()


## Opens the briefing unasked, the first time a profile meets a variant. The
## always-on rules strip above the board used to teach this passively; with it
## gone, a player who has never seen Spider should be handed the rules rather
## than left to notice a small button in the corner.
##
## A muted patron stays quiet — an unasked briefing is exactly what muting is
## for — and the variant is left unseen, so the briefing is still waiting if the
## player switches the patron back on.
func offer_briefing(type: String) -> void:
	if type.is_empty() or is_muted() or SaveManager.has_seen(SEEN_BRIEFINGS, type):
		return
	var text := Coach.how_to_play(type)
	if text.is_empty():
		return
	SaveManager.mark_seen(SEEN_BRIEFINGS, type)
	_speak(text, true)


## The whole rulebook for the variant in play. Asked for, so it ignores the mute
## switch; pressing again puts it away.
## A click anywhere on an open briefing puts it away.
func _on_bubble_input(event: InputEvent) -> void:
	if _sticky and event is InputEventMouseButton and event.pressed:
		hide_line()


func _on_help_pressed() -> void:
	if _sticky:
		hide_line()
		return
	var type := String(RunState.gs.get("type", ""))
	_speak(Coach.how_to_play(type), true)


## Re-pins the portrait (and whatever bubble is open) to the felt's bottom-right
## corner at its current size. Deferred by its callers so the row has already
## recomputed its minimum size when the offsets are taken from it.
func _place() -> void:
	if _row == null:
		return
	_row.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT,
		Control.PRESET_MODE_MINSIZE, int(EDGE))


## Points the frame at a patron by id. Falls back to the first portrait in the
## compendium, so a patron added to the data without art still shows a face.
func set_patron(id: String) -> void:
	if id == _patron:
		return
	_patron = id
	var entry := {}
	for p in Narrative.PATRONS:
		if String(p.get("id", "")) == id:
			entry = p
			break
	var img := String(entry.get("img", ""))
	if img.is_empty() or not ResourceLoader.exists(img):
		img = String(Narrative.PATRONS[0]["img"])
		if entry.is_empty():
			entry = Narrative.PATRONS[0]
	_portrait.texture = load(img)
	var shown := String(entry.get("name", ""))
	if entry.has("true_name") and SaveManager.is_patron_revealed(String(entry.get("id", ""))):
		shown = String(entry["true_name"])
	_name_label.text = Locale.t(shown).to_upper()


## A reaction to something the board refused. Silenced by the mute switch. It
## replaces an open briefing rather than queueing behind it: once the player is
## moving cards again, live feedback is worth more than the rulebook they left
## open. Re-saying while a line is up restarts the dwell, so a player mashing an
## illegal move sees one steady bubble rather than a flicker.
func say(text: String) -> void:
	if is_muted():
		return
	_speak(text, false)


## Puts a line in the bubble. `sticky` keeps it there until it is dismissed —
## the briefing — instead of retiring it after a reading pause.
func _speak(text: String, sticky: bool) -> void:
	if text.strip_edges().is_empty():
		hide_line()
		return
	_sticky = sticky
	_bubble.custom_minimum_size.x = BRIEFING_W if sticky else BUBBLE_MAX_W
	_tail.mouse_filter = Control.MOUSE_FILTER_STOP if sticky else Control.MOUSE_FILTER_IGNORE
	set_patron(RunState.patron)
	_label.text = Locale.t(text)
	if _tween and _tween.is_valid():
		_tween.kill()
	_tail.visible = true
	_place.call_deferred()
	_tail.pivot_offset = Vector2(_tail.size.x, _tail.size.y * 0.5)
	_tween = create_tween().set_parallel()
	_tween.tween_property(_tail, "modulate:a", 1.0, FADE)
	_tween.tween_property(_tail, "scale", Vector2.ONE, FADE) \
		.from(Vector2(0.92, 0.92)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	if sticky:
		return
	var dwell := clampf(DWELL_MIN + _label.text.length() * DWELL_PER_CHAR, DWELL_MIN, DWELL_MAX)
	_hide_timer = get_tree().create_timer(dwell)
	_hide_timer.timeout.connect(_on_dwell_done.bind(_label.text))


func _on_dwell_done(spoken: String) -> void:
	# Only retire the line that armed this timer; a newer one has its own.
	if _label.text == spoken and not _sticky:
		hide_line()


## True while the bubble is holding a line that waits to be dismissed — the
## How to play briefing and the first-visit briefing. Callers that retire their
## OWN line check this first, so clearing a stale warning cannot also wipe a
## briefing the player opened in the meantime.
func is_sticky() -> bool:
	return _sticky


func hide_line() -> void:
	_sticky = false
	_tail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not _tail.visible:
		return
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_tail, "modulate:a", 0.0, FADE)
	_tween.tween_callback(func():
		_tail.visible = false
		_place.call_deferred())
