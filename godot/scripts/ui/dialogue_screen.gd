extends Control


## The pointy comic tail used by the speech bubbles below lives in its own
## script, shared with the table-side patron coach: res://scripts/ui/bubble_tail.gd


## Every conversation in the game, rebuilt to match the web build's two modes.
##
## Ported from renderPatronDialogue in index.html, which switches presentation
## partway through the intro:
##
##   PLAIN   Before John Dee's face has appeared. Full-screen black, a
##           fixed-aspect image frame at a constant height, text directly below
##           it, and a Continue / Skip footer. Because the frame never resizes,
##           images and text stay at the same level whatever the beat contains —
##           text-only beats reserve the same (invisible) slot.
##
##   CALL    Once a `dee` beat has been reached. A Windows-95 "Incoming
##           Transmission" window: title bar with window buttons, Dee's portrait
##           filling the left 42%, and the line on the right styled by speaker —
##           narration in an inset box, Dee in a speech bubble, the player as
##           plain white text.
##
## The switch is one-way and sticky: patronDlgFaceSeen() scans every beat up to
## the current one, so once the face appears the call window stays for the rest
## of the intro. Dee's interludes and the victory exchange always use CALL,
## since by then the player knows him.
##
## Choices do not branch — picking one simply advances, as in the web build.

const FRAME_ASPECT := 260.0 / 220.0
const FRAME_MAX_WIDTH := 640.0
const FRAME_WIDTH_RATIO := 0.92
const FRAME_TOP_RATIO := 0.06
const FRAME_MAX_HEIGHT_RATIO := 0.64

## Footer geometry for the plain (intro) mode. The gap is what keeps a misaimed
## press off Skip: Continue and Skip used to sit 8px apart, close enough that
## the pair read as one control.
const FOOTER_GAP := 34
const FOOTER_BOTTOM_MARGIN := 46.0
## What the flowing column reserves at its foot so the narration never runs
## under the anchored footer: both buttons, the gap, and the bottom margin.
const FOOTER_RESERVE := 160.0

const PLAIN_TEXT := Color("e8e0d0")

## The player's camera: the intro's face in the monitor, cropped to the glass.
const PLAYER_FACE := "res://assets/intro/intro_face_glimpse.jpg"
const PLAYER_FACE_REGION := Rect2(50, 40, 165, 140)
const SELF_TILE_SIZE := Vector2(168, 142)
const SPEAKING := Color("39ff6a")
const IDLE_PLATE := Color("9a9a9a")
const IDLE_BORDER := Color("404040")
## How far an idle feed is dimmed, so the live one reads at a glance.
const IDLE_DIM := Color(0.55, 0.55, 0.55)

## Typewriter reveal for narration and spoken lines — seconds per character. A
## single constant rate for every line regardless of length (no clamps), so the
## text always types on at the same speed.
const TYPE_SPEED := 0.072

## The flicker overlay's keyframes, as (time in seconds, alpha). Taken from
## @keyframes patron-img-flicker: 1.1s, steps(1, end), infinite.
const FLICKER_STEPS := [
	[0.000, 0.0], [0.088, 1.0], [0.154, 0.0], [0.418, 0.0],
	[0.484, 1.0], [0.572, 0.0], [0.814, 1.0], [0.880, 0.0],
]
const FLICKER_PERIOD := 1.1

## Arranged layout for the four-image beat, from the nth-child rules:
## [width ratio, max-height ratio, centre x ratio, centre y ratio].
## Entries 3 and 4 pin to the left and right edges instead of centring.
const ARRANGED := [
	{"w": 0.30, "h": 0.26, "cx": 0.50, "top": 0.16},
	{"w": 0.34, "h": 0.42, "cx": 0.50, "top": 0.42},
	{"w": 0.26, "h": 0.60, "left": 0.02, "cy": 0.50},
	{"w": 0.26, "h": 0.60, "right": 0.02, "cy": 0.50},
]

var _beats: Array = []
var _topics: Array = []
var _index := 0
var _seen_key := ""
var _active_topic: Dictionary = {}
var _victory_choice := -1
var _is_intro := false
## Whose transmission this is: "johndee" or "marie". Picks the portrait, the
## name plate, the title bar and which speaker id talks from the bubble.
var _patron := "johndee"

# Plain mode nodes.
var _plain: Control
var _frame: Control
var _plain_text: Label
var _plain_choices: VBoxContainer
var _plain_footer: VBoxContainer
var _plain_next: Button
var _plain_skip: Button
## Last footer height written to the anchor offsets; see _place_plain_footer.
var _footer_height := -1.0

# Call mode nodes.
var _call: Control
var _portrait: TextureRect
## The call is a two-way video link: the patron's feed fills the left column and
## the player's own "camera" sits in the bottom-right corner, showing the face
## the intro catches reflected in the monitor. Whoever is speaking gets a green
## frame and a ● on their name plate; the other feed dims.
var _patron_tile: PanelContainer
var _patron_plate: Label
var _self_tile: PanelContainer
var _self_plate: Label
var _self_picture: TextureRect
## A "glitch" beat: someone else breaks into the call. The patron's feed turns
## to snow under an unknown name plate, the title bar loses the caller's name,
## and the stranger's words appear in the patron's bubble. Used once so far,
## at the end of Mary's final call, where a voice speaks Russian.
var _snow: SignalSnow
var _title_label: Label


## Animated television snow, drawn over the patron's portrait while a glitch
## beat plays. It only redraws while visible.
class SignalSnow extends Control:
	const CELL := 6.0
	var _rng := RandomNumberGenerator.new()

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visibility_changed.connect(func(): set_process(is_visible_in_tree()))
		set_process(false)

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		for y in int(size.y / CELL) + 1:
			for x in int(size.x / CELL) + 1:
				var v := _rng.randf()
				draw_rect(Rect2(x * CELL, y * CELL, CELL, CELL), Color(v, v, v))
var _content: VBoxContainer
var _call_footer: HBoxContainer
var _call_next: Button

var _arranged_rects: Array = []

# The currently-running typewriter reveal, so a Continue press can snap it to
# full instead of advancing with a half-shown line.
var _type_tween: Tween
var _typing_label: Label


func _ready() -> void:
	_patron = Narrative.patron_for_screen(RunState.screen, RunState.patron)
	_build_plain()
	_build_call()
	_configure()
	_render()


## The speaker id that talks from the patron's speech bubble. Dee's lines were
## authored as "dee"; Mary's use her patron id.
func _patron_speaker() -> String:
	return _patron if _patron in ["marie", "tolstoy"] else "dee"


## Dee's victory ends on a choice of two replies, each with its own answer.
## Mary's is a straight scene that ends on the player's promise, so it has none.
func _victory_choices() -> Array:
	return Narrative.VICTORY_CHOICES if _patron == "johndee" else []


func _victory_responses() -> Array:
	return Narrative.VICTORY_RESPONSES if _patron == "johndee" else []


## True while a victory exchange still owes the player its choice of reply.
func _victory_choice_pending() -> bool:
	return RunState.screen == "victory-dialogue" and _victory_choice < 0 \
		and not _victory_choices().is_empty()


func _configure() -> void:
	match RunState.screen:
		"patron-dialogue":
			_beats = Narrative.DEE_DIALOGUE
			_is_intro = true
		"dee-checkin-dialogue":
			_beats = Narrative.DEE_CHECKIN_INTRO
			_topics = Narrative.DEE_CHECKIN_TOPICS
			_seen_key = "seen_dee_topics"
		"dee-dialogue3":
			_beats = Narrative.DEE_DIALOGUE3_INTRO
			_topics = Narrative.DEE_DIALOGUE3_TOPICS
			_seen_key = "seen_dee3_topics"
		"dee-final-dialogue":
			_beats = Narrative.DEE_FINAL
		"victory-dialogue":
			if _patron == "marie":
				_beats = Narrative.MARIE_VICTORY
			elif _patron == "tolstoy":
				_beats = Narrative.TOLSTOY_VICTORY
			else:
				_beats = []
				for line in Narrative.VICTORY_LINES:
					_beats.append({"speaker": "dee", "text": line})
		"marie-greeting":
			_beats = Narrative.MARIE_GREETING
		"marie-checkin":
			_beats = Narrative.MARIE_CHECKIN_INTRO
			_topics = Narrative.MARIE_CHECKIN_TOPICS
			_seen_key = "seen_marie_topics"
		"marie-dialogue3":
			_beats = Narrative.MARIE_DIALOGUE3_INTRO
			_topics = Narrative.MARIE_DIALOGUE3_TOPICS
			_seen_key = "seen_marie3_topics"
		"marie-final":
			_beats = Narrative.MARIE_FINAL
		"marie-defeat":
			_beats = Narrative.MARIE_DEFEAT
		"tolstoy-call":
			# The long call plays the first time only; later runs get a short one.
			var calls := int(SaveManager.profile.get("tolstoy_calls", 0))
			_beats = Narrative.TOLSTOY_FIRST_CALL if calls <= 1 else Narrative.TOLSTOY_RETURN_CALL
		"tolstoy-victory":
			_beats = Narrative.TOLSTOY_CHALLENGE_WON
		"tolstoy-defeat":
			_beats = Narrative.TOLSTOY_DEFEAT
		_:
			_beats = []


## True once any beat up to and including the current one was spoken by Dee.
## Ported from patronDlgFaceSeen: the transition is sticky, not per-beat.
func _face_seen() -> bool:
	if not _is_intro:
		return true
	for i in range(0, mini(_index + 1, _beats.size())):
		if String(_beats[i].get("speaker", "")) == "dee":
			return true
	return false


# ══════════════════════════════════════════════════════════════════════════════
#  Plain mode — the cinematic run before Dee appears
# ══════════════════════════════════════════════════════════════════════════════

func _build_plain() -> void:
	_plain = Control.new()
	_plain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_plain)

	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plain.add_child(bg)

	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.alignment = BoxContainer.ALIGNMENT_BEGIN
	column.add_theme_constant_override("separation", 0)
	_plain.add_child(column)

	# The image frame keeps a constant size so nothing below it ever shifts.
	var frame_holder := CenterContainer.new()
	frame_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(frame_holder)

	_frame = Control.new()
	_frame.clip_contents = true
	frame_holder.add_child(_frame)

	var lower := VBoxContainer.new()
	lower.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lower.add_theme_constant_override("separation", 28)
	lower.alignment = BoxContainer.ALIGNMENT_BEGIN
	column.add_child(lower)

	var text_holder := CenterContainer.new()
	text_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lower.add_child(text_holder)

	_plain_text = Label.new()
	_plain_text.custom_minimum_size.x = 800
	_plain_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Left-aligned so revealed letters stay anchored in place as the line types
	# on; a centred line re-centres itself on every new character, shoving the
	# earlier words leftward.
	_plain_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_plain_text.add_theme_font_override("font", UITheme.font("body"))  # narration prose → Inter
	_plain_text.add_theme_color_override("font_color", PLAIN_TEXT)
	text_holder.add_child(_plain_text)

	var choices_holder := CenterContainer.new()
	choices_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lower.add_child(choices_holder)

	_plain_choices = VBoxContainer.new()
	_plain_choices.custom_minimum_size.x = 560
	_plain_choices.add_theme_constant_override("separation", 12)
	choices_holder.add_child(_plain_choices)

	# The footer is pinned to the bottom of the screen instead of flowing after
	# the text. In the flowing layout a long narration beat pushed Continue and
	# Skip down the screen and a short one pulled them back up, so the pair
	# jumped between beats and players reaching for Continue hit Skip and lost
	# the intro. Anchored here, both buttons stay at the same place for every
	# beat whatever the line above them is doing.
	_plain_footer = VBoxContainer.new()
	_plain_footer.add_theme_constant_override("separation", FOOTER_GAP)
	_plain_footer.alignment = BoxContainer.ALIGNMENT_CENTER
	_plain_footer.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_plain_footer.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_plain_footer.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_plain_footer.mouse_filter = Control.MOUSE_FILTER_PASS
	_plain.add_child(_plain_footer)
	_plain_footer.resized.connect(_place_plain_footer)
	resized.connect(_place_plain_footer)
	_place_plain_footer()

	# The flowing column must not run underneath the anchored footer, so it
	# reserves exactly the height the footer takes plus its margin.
	var footer_gap := Control.new()
	footer_gap.custom_minimum_size.y = FOOTER_RESERVE
	lower.add_child(footer_gap)

	_plain_next = Button.new()
	_style_next(_plain_next)
	_plain_next.pressed.connect(_advance)
	_plain_footer.add_child(_plain_next)

	# Skip sits in its own centred row so it can be narrower than Continue
	# rather than being stretched to the column's width by the VBox.
	var skip_row := CenterContainer.new()
	_plain_footer.add_child(skip_row)

	_plain_skip = Button.new()
	_style_skip(_plain_skip)
	_plain_skip.pressed.connect(_finish)
	skip_row.add_child(_plain_skip)


## Keeps the anchored footer the same distance from the bottom of the screen at
## every window size. PRESET_CENTER_BOTTOM alone pins its top edge, so the
## offsets are re-derived from the footer's own height each time it changes.
func _place_plain_footer() -> void:
	if _plain_footer == null:
		return
	# Writing the offsets resizes the footer, which re-emits `resized`. Without
	# this guard that is an endless loop — the first pass runs on a zero height,
	# the second on the real one, and every pass after that re-enters itself.
	var h := _plain_footer.get_combined_minimum_size().y
	if is_equal_approx(h, _footer_height):
		return
	_footer_height = h
	_plain_footer.offset_top = -h - FOOTER_BOTTOM_MARGIN
	_plain_footer.offset_bottom = -FOOTER_BOTTOM_MARGIN


## Sizes the fixed frame against the current window, matching the CSS box:
## width min(640, 92vw), aspect 260:220, capped at 64vh, offset 6vh from the top.
func _layout_frame() -> void:
	var w: float = minf(FRAME_MAX_WIDTH, size.x * FRAME_WIDTH_RATIO)
	var h: float = w / FRAME_ASPECT
	var max_h: float = size.y * FRAME_MAX_HEIGHT_RATIO
	if h > max_h:
		h = max_h
		w = h * FRAME_ASPECT
	_frame.custom_minimum_size = Vector2(w, h)
	_frame.size = Vector2(w, h)
	_layout_arranged()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _frame != null:
		_layout_frame()


func _clear_frame() -> void:
	for child in _frame.get_children():
		child.queue_free()
	_arranged_rects = []


func _plain_image(path: String) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = load(path)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


func _fill_frame(beat: Dictionary) -> void:
	_clear_frame()

	if beat.has("imgs"):
		var paths: Array = beat["imgs"]
		if bool(beat.get("arranged", false)):
			# Absolutely placed collage; positions computed in _layout_arranged.
			for path in paths:
				var rect := _plain_image(str(path))
				rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				_frame.add_child(rect)
				_arranged_rects.append(rect)
			_layout_arranged()
		else:
			var column := VBoxContainer.new()
			column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			column.add_theme_constant_override("separation", 12)
			_frame.add_child(column)
			for path in paths:
				var rect := _plain_image(str(path))
				rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				rect.size_flags_vertical = Control.SIZE_EXPAND_FILL
				column.add_child(rect)
		return

	if beat.has("img"):
		var rect := _plain_image(str(beat["img"]))
		rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		# Single images fill the frame; `no_crop` letterboxes instead.
		rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED \
			if bool(beat.get("no_crop", false)) else TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_frame.add_child(rect)

		if beat.has("flicker_img"):
			var overlay := _plain_image(str(beat["flicker_img"]))
			overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			overlay.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			overlay.modulate.a = 0.0
			_frame.add_child(overlay)
			_start_flicker(overlay)
	# No image: the frame stays empty and invisible against the black backdrop.


## Reproduces the stepped CSS flicker: hard cuts, no interpolation, looping.
func _start_flicker(node: CanvasItem) -> void:
	var tween := create_tween()
	tween.set_loops()
	var previous := 0.0
	for step in FLICKER_STEPS:
		var at: float = step[0]
		var alpha: float = step[1]
		if at > previous:
			tween.tween_interval(at - previous)
			previous = at
		tween.tween_callback(func():
			if is_instance_valid(node):
				node.modulate.a = alpha)
	tween.tween_interval(maxf(0.0, FLICKER_PERIOD - previous))


func _layout_arranged() -> void:
	if _arranged_rects.is_empty():
		return
	var w := _frame.size.x
	var h := _frame.size.y
	for i in mini(_arranged_rects.size(), ARRANGED.size()):
		var spec: Dictionary = ARRANGED[i]
		var rect: Control = _arranged_rects[i]
		var rw: float = w * float(spec["w"])
		var rh: float = h * float(spec["h"])
		var x := 0.0
		var y := 0.0
		if spec.has("cx"):
			x = w * float(spec["cx"]) - rw * 0.5
		elif spec.has("left"):
			x = w * float(spec["left"])
		elif spec.has("right"):
			x = w - w * float(spec["right"]) - rw
		if spec.has("top"):
			y = h * float(spec["top"])
		elif spec.has("cy"):
			y = h * float(spec["cy"]) - rh * 0.5
		rect.position = Vector2(x, y)
		rect.size = Vector2(rw, rh)


# ══════════════════════════════════════════════════════════════════════════════
#  Call mode — the Windows-95 transmission window
# ══════════════════════════════════════════════════════════════════════════════

func _build_call() -> void:
	_call = Control.new()
	_call.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_call)

	var backdrop := ColorRect.new()
	backdrop.color = UITheme.BG_DEEP
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_call.add_child(backdrop)

	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_call.add_child(centre)

	var window := PanelContainer.new()
	# Taller than before: the player's camera tile now takes the bottom-right
	# corner of the text column, and a full topic menu still has to fit above it.
	window.custom_minimum_size = Vector2(960, 800)
	window.add_theme_stylebox_override("panel", UITheme.bevel_raised())
	centre.add_child(window)

	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 4)
	window.add_child(stack)

	stack.add_child(_build_titlebar())

	# The call area is a sunken black inset, like a CRT set into the chassis.
	var area := PanelContainer.new()
	area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var area_style := StyleBoxFlat.new()
	area_style.bg_color = Color.BLACK
	area_style.border_width_left = 2
	area_style.border_width_top = 2
	area_style.border_width_right = 2
	area_style.border_width_bottom = 2
	area_style.border_color = UITheme.W95_DARKER
	area_style.content_margin_left = 6
	area_style.content_margin_right = 6
	area_style.content_margin_top = 6
	area_style.content_margin_bottom = 6
	area.add_theme_stylebox_override("panel", area_style)
	stack.add_child(area)

	var area_stack := VBoxContainer.new()
	area_stack.add_theme_constant_override("separation", 8)
	area.add_child(area_stack)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 0)
	area_stack.add_child(body)

	# The patron's feed: the left column, image cropped to fill.
	var patron_holder: Control
	var tile := _video_tile()
	_patron_tile = tile[0]
	patron_holder = tile[1]
	_patron_plate = tile[2]
	_patron_tile.custom_minimum_size.x = 360
	body.add_child(_patron_tile)

	_portrait = TextureRect.new()
	_portrait.texture = load(AssetPaths.PATRONS[_patron])
	_portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	patron_holder.add_child(_portrait)
	patron_holder.move_child(_portrait, 0)
	_snow = SignalSnow.new()
	_snow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_snow.visible = false
	patron_holder.add_child(_snow)
	patron_holder.move_child(_snow, 1)
	_patron_plate.set_meta("name", {"marie": "MARY STUART", "tolstoy": "LEO TOLSTOY"}.get(_patron, "JOHN DEE"))

	# The text column, with the player's own camera pinned to its corner. The
	# lines are laid out above the camera, never under it.
	var right := Control.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(right)

	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.alignment = BoxContainer.ALIGNMENT_CENTER
	_content.add_theme_constant_override("separation", 18)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", int(SELF_TILE_SIZE.y) + 12)
	margin.add_child(_content)
	right.add_child(margin)

	var self_tile := _video_tile()
	_self_tile = self_tile[0]
	_self_plate = self_tile[2]
	_self_plate.set_meta("name", Locale.t("YOU"))
	_self_picture = TextureRect.new()
	var face := AtlasTexture.new()
	face.atlas = load(PLAYER_FACE)
	face.region = PLAYER_FACE_REGION
	_self_picture.texture = face
	_self_picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_self_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_self_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	(self_tile[1] as Control).add_child(_self_picture)
	(self_tile[1] as Control).move_child(_self_picture, 0)
	right.add_child(_self_tile)
	_self_tile.anchor_left = 1.0
	_self_tile.anchor_top = 1.0
	_self_tile.anchor_right = 1.0
	_self_tile.anchor_bottom = 1.0
	_self_tile.offset_left = -SELF_TILE_SIZE.x - 6
	_self_tile.offset_top = -SELF_TILE_SIZE.y - 6
	_self_tile.offset_right = -6
	_self_tile.offset_bottom = -6

	_set_speaker("")

	_call_footer = HBoxContainer.new()
	_call_footer.alignment = BoxContainer.ALIGNMENT_CENTER
	_call_footer.add_theme_constant_override("separation", 12)
	area_stack.add_child(_call_footer)

	_call_next = Button.new()
	_style_next(_call_next)
	_call_next.pressed.connect(_advance)
	_call_footer.add_child(_call_next)

	var skip := Button.new()
	_style_skip(skip)
	skip.pressed.connect(_finish)
	_call_footer.add_child(skip)


## One video feed: a black frame (its border shows who is live), a clipping
## holder for the picture, and a name plate in the corner. Returns
## [frame, holder, plate]; the caller puts the picture in the holder.
func _video_tile() -> Array:
	var frame := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color.BLACK
	style.set_border_width_all(2)
	style.border_color = IDLE_BORDER
	frame.add_theme_stylebox_override("panel", style)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var holder := Control.new()
	holder.clip_contents = true
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(holder)

	var plate := Label.new()
	plate.position = Vector2(8, 8)
	plate.add_theme_font_override("font", UITheme.font("pixel"))
	plate.add_theme_font_size_override("font_size", 15)
	var plate_bg := StyleBoxFlat.new()
	plate_bg.bg_color = Color(0, 0, 0, 0.75)
	plate_bg.content_margin_left = 8
	plate_bg.content_margin_right = 8
	plate_bg.content_margin_top = 2
	plate_bg.content_margin_bottom = 2
	plate.add_theme_stylebox_override("normal", plate_bg)
	holder.add_child(plate)
	return [frame, holder, plate]


## Lights up whoever is talking: "patron", "you", or "" for narration, where
## neither feed is live and neither is dimmed.
## Lights up whoever is talking: "patron", "you", "glitch" (a stranger on the
## patron's line), or "" for narration.
func _set_speaker(who: String) -> void:
	if _patron_tile == null:
		return
	var glitch := who == "glitch"
	_style_feed(_patron_tile, _patron_plate, _portrait, who == "patron" or glitch, who == "you",
		"???" if glitch else "")
	_style_feed(_self_tile, _self_plate, _self_picture, who == "you", who == "patron" or glitch)
	if _snow != null:
		_snow.visible = glitch
	if _title_label != null:
		_title_label.text = Locale.t("📞  Incoming Transmission -- ???") if glitch else _title_text()


func _style_feed(tile: PanelContainer, plate: Label, picture: CanvasItem, live: bool,
		dimmed: bool, name_override := "") -> void:
	var style := tile.get_theme_stylebox("panel") as StyleBoxFlat
	style.set_border_width_all(4 if live else 2)
	style.border_color = SPEAKING if live else IDLE_BORDER
	var plate_name := name_override if name_override != "" else String(plate.get_meta("name", ""))
	plate.text = ("● " if live else "") + plate_name
	plate.add_theme_color_override("font_color", SPEAKING if live else IDLE_PLATE)
	if picture != null:
		picture.modulate = IDLE_DIM if dimmed else Color.WHITE


func _title_text() -> String:
	match _patron:
		"marie":
			return Locale.t("📞  Incoming Transmission -- Mary Stuart")
		"tolstoy":
			return Locale.t("📞  Incoming Transmission -- Leo Tolstoy")
	return Locale.t("📞  Incoming Transmission -- John Dee")


func _build_titlebar() -> Control:
	var bar := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = UITheme.W95_TITLE
	style.content_margin_left = 6
	style.content_margin_right = 4
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	bar.add_theme_stylebox_override("panel", style)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	bar.add_child(row)

	var title := Label.new()
	title.text = _title_text()
	_title_label = title
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_override("font", UITheme.font("pixel"))
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", UITheme.W95_WHITE)
	row.add_child(title)

	# Decorative window buttons, exactly as the web build draws them.
	for glyph in ["_", "□", "✕"]:
		var button := Label.new()
		button.text = glyph
		button.custom_minimum_size = Vector2(20, 18)
		button.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		button.add_theme_font_override("font", UITheme.font("pixel"))
		button.add_theme_color_override("font_color", UITheme.W95_DARKER)
		button.add_theme_stylebox_override("normal", UITheme.bevel_raised())
		row.add_child(button)

	return bar


## A beat's `text` is usually a String, but a few of the web build's "you"
## beats carry it as a single-element array (e.g. the "Queen's official punster"
## line). Join those so they never render as a bracketed array literal.
func _beat_text(beat: Dictionary) -> String:
	var t = beat.get("text", "")
	var en := ""
	if t is Array:
		en = " ".join(PackedStringArray(t.map(func(x): return str(x))))
	else:
		en = str(t)
	return Locale.t(en)


## Reveals a label's text one character at a time. The tween runs on its own; a
## Continue press mid-reveal snaps it to full (see _advance). Only used for
## narration and spoken lines — menus, choices and buttons stay instant.
func _animate_type(label: Label) -> void:
	if _type_tween != null and _type_tween.is_valid():
		_type_tween.kill()
	var chars := label.text.length()
	if chars <= 0:
		label.visible_ratio = 1.0
		return
	label.visible_ratio = 0.0
	_typing_label = label
	_type_tween = create_tween()
	# Duration is strictly proportional to length, so every line reveals at the
	# same characters-per-second rate.
	_type_tween.tween_property(label, "visible_ratio", 1.0, chars * TYPE_SPEED)


## Narration sits in a sunken grey box; Dee speaks from a bordered white bubble;
## the player is plain white text.
func _call_content(beat: Dictionary) -> void:
	for child in _content.get_children():
		child.queue_free()

	_content.alignment = BoxContainer.ALIGNMENT_CENTER
	var speaker := String(beat.get("speaker", "scene"))
	var text := _beat_text(beat)
	var narration := bool(beat.get("scene", false)) or speaker == "scene"
	var choices: Array = beat.get("choices", [])

	if not choices.is_empty():
		# Picking a reply is the player's turn to speak.
		_set_speaker("you")
		for line in choices:
			var button := _choice_button(Locale.t(str(line)))
			button.pressed.connect(_advance)
			_content.add_child(button)
		return

	if narration:
		_set_speaker("")
		var box := PanelContainer.new()
		var style := StyleBoxFlat.new()
		style.bg_color = UITheme.W95_BG
		style.border_width_left = 2
		style.border_width_top = 2
		style.border_width_right = 2
		style.border_width_bottom = 2
		style.border_color = UITheme.W95_DARKER
		style.content_margin_left = 24
		style.content_margin_right = 24
		style.content_margin_top = 20
		style.content_margin_bottom = 20
		box.add_theme_stylebox_override("panel", style)
		var label := Label.new()
		label.text = text
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_override("font", UITheme.font("body"))  # prose → Inter
		label.add_theme_font_size_override("font_size", 24)
		label.add_theme_color_override("font_color", UITheme.W95_DARKER)
		box.add_child(label)
		_content.add_child(box)
		_animate_type(label)
		return

	if speaker == _patron_speaker():
		_set_speaker("patron")
		_content.add_child(_speech_bubble(text, "left"))
		return

	if speaker == "glitch":
		_set_speaker("glitch")
		_content.add_child(_speech_bubble(text, "left"))
		# Hearing the stranger is what makes him a patron the player knows of:
		# the compendium gains his entry and the picker his card.
		var revealed := String(beat.get("reveals", ""))
		if revealed != "" and not SaveManager.is_patron_revealed(revealed):
			SaveManager.reveal_patron(revealed)
			SaveManager.mark_dirty()
		return

	# The player speaks from a comic bubble whose tail points down at their own
	# camera in the corner, so it is clear these are the player's own words.
	_set_speaker("you")
	var bubble := _speech_bubble(text, "down") as BubbleTail
	# Seated at the foot of the column, just above the camera it points at.
	_content.alignment = BoxContainer.ALIGNMENT_END
	_content.add_child(bubble)
	# Aim the tail at the camera tile below-right, wherever the bubble's width
	# ends up once its text has wrapped.
	bubble.resized.connect(func():
		bubble.offset = maxf(26.0, bubble.size.x - SELF_TILE_SIZE.x * 0.5 - 30.0)
		bubble.queue_redraw())


## White box, heavy black border, hard offset shadow and a pointy tail. The tail
## direction ("left" for Dee, "down" for the player) is reserved as a margin so
## the triangle has room, and BubbleTail paints it in _draw (a Panel child of a
## Container would be stretched to fill and cover the text).
func _speech_bubble(text: String, tail_dir := "left") -> Control:
	var tail := BubbleTail.new()
	tail.dir = tail_dir
	tail.apply_margin()

	var bubble := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color.WHITE
	style.border_width_left = 3
	style.border_width_top = 3
	style.border_width_right = 3
	style.border_width_bottom = 3
	style.border_color = Color.BLACK
	style.shadow_color = Color.BLACK
	style.shadow_size = 5
	style.shadow_offset = Vector2(5, 5)
	style.content_margin_left = 28
	style.content_margin_right = 28
	style.content_margin_top = 24
	style.content_margin_bottom = 24
	bubble.add_theme_stylebox_override("panel", style)

	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_override("font", UITheme.font("body"))  # spoken prose → Inter
	label.add_theme_font_size_override("font_size", 26)
	label.add_theme_color_override("font_color", Color.BLACK)
	bubble.add_child(label)
	tail.add_child(bubble)

	_animate_type(label)
	return tail


# ══════════════════════════════════════════════════════════════════════════════
#  Shared controls — clearly clickable choice buttons and the skip control
# ══════════════════════════════════════════════════════════════════════════════

## Every choice, topic and victory option is one of these: a raised Windows-95
## button with a big readable label. The web build left the intro's "plain" mode
## choices as near-invisible outlined text; here every choice reads as a real,
## pressable button so nothing looks like inert text.
func _choice_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.add_theme_font_override("font", UITheme.font("pixel"))
	button.add_theme_font_size_override("font_size", 28)
	button.add_theme_color_override("font_color", UITheme.CARD_BLACK)
	button.add_theme_color_override("font_hover_color", Color.BLACK)
	button.add_theme_color_override("font_pressed_color", Color.BLACK)
	button.add_theme_stylebox_override("normal", UITheme.bevel_raised(UITheme.W95_BG, Vector2(20, 14)))
	button.add_theme_stylebox_override("hover", UITheme.bevel_raised(UITheme.W95_HOVER, Vector2(20, 14)))
	button.add_theme_stylebox_override("pressed", UITheme.bevel_sunken(UITheme.W95_HOVER, Vector2(20, 14)))
	button.add_theme_stylebox_override("focus", UITheme.bevel_raised(UITheme.W95_BG, Vector2(20, 14)))
	return button


## The gold "Skip" control, matching .patron-choice-btn-skip: gold text on a dark
## panel with a gold border. Full opacity and large enough to read at a glance —
## secondary to the choices, but never a dim afterthought.
func _style_skip(button: Button) -> void:
	button.text = Locale.t("Skip ▸▸")
	button.flat = false
	button.add_theme_font_override("font", UITheme.font("pixel"))
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_color_override("font_color", UITheme.GOLD_DIM)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.add_theme_stylebox_override("normal", _skip_box(UITheme.W95_TITLEBAR2))
	button.add_theme_stylebox_override("hover", _skip_box(Color("3a2814")))
	button.add_theme_stylebox_override("pressed", _skip_box(Color("3a2814")))
	button.add_theme_stylebox_override("focus", _skip_box(UITheme.W95_TITLEBAR2))


## The primary "Continue ▸" / "Begin" advance button — a raised gold-bordered
## panel, larger than Skip so the way forward is obvious.
func _style_next(button: Button) -> void:
	button.add_theme_font_override("font", UITheme.font("pixel"))
	button.add_theme_font_size_override("font_size", 24)
	button.add_theme_color_override("font_color", UITheme.GOLD)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.add_theme_stylebox_override("normal", _next_box(UITheme.W95_TITLEBAR2, UITheme.GOLD_DIM))
	button.add_theme_stylebox_override("hover", _next_box(Color("3a2814"), UITheme.GOLD))
	button.add_theme_stylebox_override("pressed", _next_box(Color("241a0c"), UITheme.GOLD))
	button.add_theme_stylebox_override("focus", _next_box(UITheme.W95_TITLEBAR2, UITheme.GOLD_DIM))


func _next_box(bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_border_width_all(2)
	s.border_color = border
	s.set_corner_radius_all(3)
	s.content_margin_left = 26
	s.content_margin_right = 26
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	return s


## Skip is deliberately the smaller of the two: tighter padding than Continue's
## 26/10 and a dimmer border, so the eye lands on Continue first and a stray
## press is less likely to end the intro.
func _skip_box(bg: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_border_width_all(1)
	s.border_color = UITheme.GOLD_DIM
	s.set_corner_radius_all(3)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 3
	s.content_margin_bottom = 3
	return s


# ══════════════════════════════════════════════════════════════════════════════
#  Render
# ══════════════════════════════════════════════════════════════════════════════

func _render() -> void:
	_layout_frame()

	if _index >= _beats.size():
		if _victory_choice_pending():
			_show_victory_choices()
			return
		if not _topics.is_empty() and _active_topic.is_empty():
			_show_topic_menu()
			return
		_finish()
		return

	var beat: Dictionary = _beats[_index]
	var plain := not _face_seen()
	_plain.visible = plain
	_call.visible = not plain

	if plain:
		_render_plain(beat)
	else:
		_render_call(beat)


func _render_plain(beat: Dictionary) -> void:
	_fill_frame(beat)

	var choices: Array = beat.get("choices", [])
	for child in _plain_choices.get_children():
		child.queue_free()

	if choices.is_empty():
		_plain_text.visible = true
		_plain_text.text = _beat_text(beat)
		_plain_text.add_theme_font_size_override("font_size", 30)
		_plain_choices.visible = false
		_plain_next.visible = true
		_plain_next.text = Locale.t(str(beat.get("next_label", "Continue ▸")))
		_animate_type(_plain_text)
	else:
		# A choosing beat drops the line and the Continue button; only Skip stays.
		_plain_text.visible = false
		_plain_choices.visible = true
		_plain_next.visible = false
		for line in choices:
			var button := _choice_button(Locale.t(str(line)))
			button.pressed.connect(_advance)
			_plain_choices.add_child(button)


func _render_call(beat: Dictionary) -> void:
	_call_content(beat)
	var choosing := not (beat.get("choices", []) as Array).is_empty()
	_call_footer.visible = not choosing
	var last := _index == _beats.size() - 1
	_call_next.text = Locale.t("Begin") if (last and _is_intro) else Locale.t("Continue ▸")


func _show_topic_menu() -> void:
	_plain.visible = false
	_call.visible = true
	for child in _content.get_children():
		child.queue_free()

	_set_speaker("you")
	_content.alignment = BoxContainer.ALIGNMENT_CENTER
	var prompt := Label.new()
	prompt.text = Locale.t("What would you like to ask?")
	prompt.add_theme_font_override("font", UITheme.font("pixel"))
	prompt.add_theme_font_size_override("font_size", 26)
	prompt.add_theme_color_override("font_color", Color.WHITE)
	_content.add_child(prompt)

	for topic in _topics:
		var seen := SaveManager.has_seen(_seen_key, String(topic["id"]))
		var button := _choice_button(("✓ " if seen else "") + Locale.t(String(topic["question"])))
		button.pressed.connect(_open_topic.bind(topic))
		_content.add_child(button)

	var done := _choice_button(Locale.t("That's all for now."))
	done.pressed.connect(_finish)
	_content.add_child(done)
	_call_footer.visible = false


func _open_topic(topic: Dictionary) -> void:
	SaveManager.mark_seen(_seen_key, String(topic["id"]))
	_active_topic = topic
	_beats = topic["beats"]
	_index = 0
	_call_footer.visible = true
	_render()


func _show_victory_choices() -> void:
	_plain.visible = false
	_call.visible = true
	for child in _content.get_children():
		child.queue_free()
	_set_speaker("you")
	_content.alignment = BoxContainer.ALIGNMENT_CENTER
	var choices := _victory_choices()
	for i in choices.size():
		var button := _choice_button(Locale.t(String(choices[i])))
		button.pressed.connect(_choose_victory.bind(i))
		_content.add_child(button)
	_call_footer.visible = false


func _choose_victory(index: int) -> void:
	_victory_choice = index
	_beats = [{"speaker": _patron_speaker(), "text": String(_victory_responses()[index])}]
	_index = 0
	_call_footer.visible = true
	_render()


func _advance() -> void:
	# A press while a line is still typing completes it first, so it never
	# advances with the line half-shown.
	if _type_tween != null and _type_tween.is_valid() and _type_tween.is_running():
		_type_tween.kill()
		if is_instance_valid(_typing_label):
			_typing_label.visible_ratio = 1.0
		return

	# The last line ends the conversation, unless a victory exchange still owes
	# the player its choice of reply (Dee's). Without that check, Continue on
	# his last line skipped straight past the choice.
	if _index >= _beats.size() - 1 and _topics.is_empty() and _active_topic.is_empty() \
			and not _victory_choice_pending():
		_finish()
		return
	_index += 1
	# Finishing a topic returns to the menu rather than ending the conversation.
	if _index >= _beats.size() and not _active_topic.is_empty():
		_active_topic = {}
		_beats = []
		_index = 0
	_render()


func _finish() -> void:
	match RunState.screen:
		"patron-dialogue":
			# Completing John Dee's first-contact dialogue counts as meeting him.
			Achievements.on_meet_john_dee()
			# Replaying from the map returns there; the first viewing starts the run
			# and stops at the Time Patron picker before the map, as the web build does.
			if RunState.intro_replay:
				RunState.intro_replay = false
				RunState.set_screen("map")
			else:
				RunState.new_run()
				RunState.set_screen("patron-select")
		"dee-checkin-dialogue", "dee-dialogue3", "dee-final-dialogue", \
		"marie-checkin", "marie-dialogue3", "marie-final":
			SaveManager.mark_dirty()
			RunState.proceed_to_shop()
		"victory-dialogue":
			RunState.set_screen("victory")
		"marie-greeting":
			RunState.set_screen("map")
		"tolstoy-call":
			# Floor 9 is cleared; the map opens on floor 8 with his path drawn.
			SaveManager.mark_dirty()
			RunState.proceed_to_shop()
		"tolstoy-victory":
			RunState.return_from_secret_floor()
		"marie-defeat", "tolstoy-defeat":
			# The run already ended when the last life went (RunState._lose_life);
			# this only hands over to the game-over screen it was holding back.
			RunState.set_screen("gameover")
		_:
			RunState.set_screen("map")
