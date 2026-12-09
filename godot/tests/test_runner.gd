extends Node

## Headless test suite for the ported game logic.
##
## Run with:
##   godot --headless --path godot res://tests/test_runner.tscn
##
## Exits with code 0 when everything passes, 1 otherwise, so it can gate CI.
## Covers the rules of all five variants, the scoring model, and a save
## round-trip — the parts that have to be right before any UI is worth building.

var _passed := 0
var _failed := 0
var _current := ""


func _ready() -> void:
	print("\n══ Solitaire Tower of Doom — logic tests ══\n")
	# Never publish to the live online leaderboard from a harness: every
	# record_score() below would otherwise be uploaded as a real player's run.
	Leaderboard.online_enabled = false

	# Pin the language before the first assertion. Locale reads it from the save
	# file at startup, and several tests below assert on rendered English text,
	# so a suite run after anything that switched language — the capture
	# harnesses, or a developer simply playing in French — would fail on the
	# compendium with five phantom errors that have nothing to do with the code.
	# erase_all(), which most tests call, resets the profile but not the live
	# Locale, so it is no defence against this.
	var player_language := Locale.lang
	Locale.set_language("en")

	test_deck()
	test_card_faces()
	test_klondike()
	test_spider()
	test_tripeaks()
	test_pyramid()
	test_freecell()
	test_scoring()
	test_variant_scoring()
	await test_game_hud()
	await test_win_overlay()
	await test_board_centring_stable()
	test_tp_streak_undo()
	test_shop_and_choices()
	test_save_round_trip()
	test_save_slots()
	test_leaderboard()
	test_auto_play()
	test_floor_choices_and_forfeit()
	test_difficulty_matches_web()
	test_full_run()
	test_hints()
	await test_hint_highlighting()
	await test_cheat_codes()
	await test_item_tooltip()
	await test_stock_recycle_click()
	await test_foundation_takeback()
	test_item_effects()
	test_mary_items()
	await test_mary_items_on_board()
	await test_mary_dialogue()
	test_narrative()
	test_compendium_features()
	test_every_scene_loads()
	test_unlockables()
	test_achievements()
	test_lifetime_stats()
	test_localization()
	test_patron_coach()
	await test_first_briefing()
	test_shuffle_vs_abandon()
	test_ui_scale()
	test_patron_shop()
	await test_dialog_and_ledger_localization()
	test_stock_counter_and_stuck()
	test_affordable_unlocks()
	test_russian_solitaire()
	test_tolstoy_secret_floor()

	# Hand the developer's own language back before quitting.
	Locale.set_language(player_language)

	print("\n──────────────────────────────────────────")
	print("  passed: %d   failed: %d" % [_passed, _failed])
	print("──────────────────────────────────────────\n")
	get_tree().quit(1 if _failed > 0 else 0)


func suite(suite_name: String) -> void:
	_current = suite_name
	print("• %s" % suite_name)


func check(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
	else:
		_failed += 1
		print("    FAIL: %s" % description)


func check_eq(actual, expected, description: String) -> void:
	if actual == expected:
		_passed += 1
	else:
		_failed += 1
		print("    FAIL: %s (got %s, expected %s)" % [description, actual, expected])


# ══════════════════════════════════════════════════════════════════════════════

## Every card in the deck must resolve to a painted face PNG that exists.
func test_card_faces() -> void:
	suite("card faces")
	var missing := 0
	for c in Cards.make_deck():
		var path := AssetPaths.card_face(int(c["suit"]), int(c["rank"]))
		if not ResourceLoader.exists(path):
			missing += 1
			if missing <= 3:
				print("    FAIL: missing face %s" % path)
	check_eq(missing, 0, "all 52 painted card faces exist")


func test_deck() -> void:
	suite("deck and shuffle")
	var deck := Cards.make_deck()
	check_eq(deck.size(), 52, "deck has 52 cards")

	var seen := {}
	for c in deck:
		seen[Cards.key(c)] = true
	check_eq(seen.size(), 52, "all 52 cards are distinct")

	var rng := Cards.new_rng(12345)
	var a := Cards.shuffle(deck, rng)
	check_eq(a.size(), 52, "shuffle preserves count")
	var keys := {}
	for c in a:
		keys[Cards.key(c)] = true
	check_eq(keys.size(), 52, "shuffle preserves the set")

	# Same seed must reproduce the same order, or saved runs could not replay.
	var b := Cards.shuffle(deck, Cards.new_rng(12345))
	var same := true
	for i in 52:
		if Cards.key(a[i]) != Cards.key(b[i]):
			same = false
	check(same, "same seed produces the same shuffle")

	check(Cards.is_red(Cards.Suit.HEARTS), "hearts are red")
	check(Cards.is_red(Cards.Suit.DIAMONDS), "diamonds are red")
	check(not Cards.is_red(Cards.Suit.SPADES), "spades are black")
	check(not Cards.is_red(Cards.Suit.CLUBS), "clubs are black")


func test_klondike() -> void:
	suite("klondike")
	var s := Rules.init_klondike(5, Cards.new_rng(7))
	var tableau: Array = s["tableau"]
	check_eq(tableau.size(), 7, "7 tableau columns")
	var total := 0
	for c in 7:
		check_eq(tableau[c].size(), c + 1, "column %d holds %d cards" % [c, c + 1])
		check(tableau[c][tableau[c].size() - 1]["face_up"], "column %d top is face up" % c)
		total += tableau[c].size()
	check_eq(total + s["stock"].size(), 52, "all 52 cards dealt")
	check_eq(s["draw_count"], 3, "medium floor draws 3")

	# Foundation: only an ace opens an empty pile, then strictly ascending.
	var founds := [[], [], [], []]
	check(Rules.klondike_can_foundation(Cards.make_card(0, 1), founds), "ace opens foundation")
	check(not Rules.klondike_can_foundation(Cards.make_card(0, 2), founds), "two cannot open foundation")
	founds[0].append(Cards.make_card(0, 1))
	check(Rules.klondike_can_foundation(Cards.make_card(0, 2), founds), "two follows ace")
	check(not Rules.klondike_can_foundation(Cards.make_card(0, 3), founds), "three cannot follow ace")

	# Tableau: descending, alternating colour; only a king opens an empty column.
	var empty: Array = []
	check(Rules.klondike_can_tableau([Cards.make_card(0, 13)], empty), "king opens empty column")
	check(not Rules.klondike_can_tableau([Cards.make_card(0, 12)], empty), "queen cannot open empty column")
	var black_seven := [Cards.make_card(Cards.Suit.SPADES, 7, true)]
	check(Rules.klondike_can_tableau([Cards.make_card(Cards.Suit.HEARTS, 6)], black_seven),
		"red six onto black seven")
	check(not Rules.klondike_can_tableau([Cards.make_card(Cards.Suit.CLUBS, 6)], black_seven),
		"black six rejected on black seven")
	check(not Rules.klondike_can_tableau([Cards.make_card(Cards.Suit.HEARTS, 5)], black_seven),
		"wrong rank rejected")

	# Draw moves draw_count cards and flips them face up.
	var before: int = s["stock"].size()
	var drawn := Rules.klondike_draw(s)
	check_eq(drawn["waste"].size(), 3, "draw of 3 fills waste")
	check_eq(drawn["stock"].size(), before - 3, "stock shrinks by 3")
	check(drawn["waste"][0]["face_up"], "drawn cards are face up")
	check_eq(s["waste"].size(), 0, "draw does not mutate the original state")

	# Win detection.
	var won := {"type": "klondike", "foundations": [[], [], [], []]}
	for suit in 4:
		for r in range(1, 14):
			won["foundations"][suit].append(Cards.make_card(suit, r))
	check(Rules.klondike_won(won), "full foundations win")
	won["foundations"][3].pop_back()
	check(not Rules.klondike_won(won), "incomplete foundations do not win")

	# Easy floors must deal a solvable board.
	var easy := Rules.init_klondike(0, Cards.new_rng(99))
	check(Rules.klondike_greedy_solvable(easy), "easy deal is greedy-solvable")
	check_eq(easy["draw_count"], 1, "easy floor draws 1")


func test_spider() -> void:
	suite("spider")
	var s := Rules.init_spider(0, Cards.new_rng(3))
	check_eq(s["tableau"].size(), 10, "10 columns")
	check_eq(s["suits"], 1, "easy floor is one suit")
	var dealt := 0
	for col in s["tableau"]:
		dealt += col.size()
	check_eq(dealt, 54, "54 cards dealt to tableau")
	check_eq(s["stock_groups"].size(), 5, "5 stock rows remain")

	var hard := Rules.init_spider(9, Cards.new_rng(3))
	check_eq(hard["suits"], 4, "hard floor is four suits")

	# A descending same-suit run counts; a colour break stops it.
	var run := [
		Cards.make_card(0, 9, true), Cards.make_card(0, 8, true), Cards.make_card(0, 7, true),
	]
	check_eq(Rules.spider_sequence_length(run), 3, "three-card run measured")
	run[1] = Cards.make_card(1, 8, true)
	check_eq(Rules.spider_sequence_length(run), 1, "mixed suits break the run")

	# Drops ignore suit; only rank matters.
	check(Rules.spider_can_drop([Cards.make_card(1, 6)], [Cards.make_card(0, 7, true)]),
		"any suit drops on the next rank up")
	check(not Rules.spider_can_drop([Cards.make_card(1, 6)], [Cards.make_card(0, 9, true)]),
		"wrong rank rejected")
	check(Rules.spider_can_drop([Cards.make_card(1, 6)], []), "any card drops on empty column")

	# A complete K..A of one suit is detected; a mixed one is not.
	var complete := []
	for r in range(13, 0, -1):
		complete.append(Cards.make_card(2, r, true))
	check_eq(Rules.spider_check_complete(complete), 2, "K..A of one suit completes")
	complete[5] = Cards.make_card(3, complete[5]["rank"], true)
	check_eq(Rules.spider_check_complete(complete), -1, "mixed suit does not complete")

	check(Rules.spider_won({"foundations": [0, 0, 0, 0, 0, 0, 0, 0]}), "8 foundations win")
	check(not Rules.spider_won({"foundations": [0]}), "1 foundation does not win")


func test_tripeaks() -> void:
	suite("tripeaks")
	var s := Rules.init_tripeaks(0, Cards.new_rng(11))
	check_eq(s["pyramid"].size(), 28, "28 pyramid slots")
	check_eq(s["waste"].size(), 1, "one card starts in waste")
	check_eq(s["stock"].size(), 23, "23 cards left in stock")

	# The bottom row is unblocked at deal; the peaks are not.
	var free_at_start := 0
	for i in 28:
		if Rules.tripeaks_free(s["pyramid"], i):
			free_at_start += 1
	check_eq(free_at_start, 10, "bottom row of 10 is free at deal")
	check(not Rules.tripeaks_free(s["pyramid"], 0), "peak is blocked at deal")

	# Rank adjacency, including the A-K wrap in both directions.
	var seven := Cards.make_card(0, 7)
	check(Rules.tripeaks_can_play(Cards.make_card(1, 8), seven), "8 plays on 7")
	check(Rules.tripeaks_can_play(Cards.make_card(1, 6), seven), "6 plays on 7")
	check(not Rules.tripeaks_can_play(Cards.make_card(1, 9), seven), "9 does not play on 7")
	check(Rules.tripeaks_can_play(Cards.make_card(1, 1), Cards.make_card(0, 13)), "ace wraps onto king")
	check(Rules.tripeaks_can_play(Cards.make_card(1, 13), Cards.make_card(0, 1)), "king wraps onto ace")

	# Removing both blockers frees the slot above.
	var p: Array = s["pyramid"].duplicate(true)
	p[18] = null
	p[19] = null
	check(Rules.tripeaks_free(p, 9), "clearing both blockers frees the slot")

	var cleared := {"pyramid": []}
	for i in 28:
		cleared["pyramid"].append(null)
	check(Rules.tripeaks_won(cleared), "empty pyramid wins")


func test_pyramid() -> void:
	suite("pyramid")
	var s := Rules.init_pyramid(0, Cards.new_rng(5))
	check_eq(s["pyramid"].size(), 28, "28 pyramid slots")
	check_eq(Rules.pyramid_index(0, 0), 0, "row 0 starts at 0")
	check_eq(Rules.pyramid_index(6, 0), 21, "row 6 starts at 21")
	check_eq(Rules.pyramid_index(6, 6), 27, "last slot is 27")

	# Pairs must total 13; a king clears alone.
	check(Rules.pyramid_pairs(Cards.make_card(0, 6), Cards.make_card(1, 7)), "6 + 7 = 13")
	check(Rules.pyramid_pairs(Cards.make_card(0, 1), Cards.make_card(1, 12)), "A + Q = 13")
	check(not Rules.pyramid_pairs(Cards.make_card(0, 5), Cards.make_card(1, 5)), "5 + 5 rejected")
	check(Rules.pyramid_pairs(Cards.make_card(0, 13), null), "king clears alone")
	check(not Rules.pyramid_pairs(Cards.make_card(0, 12), null), "queen does not clear alone")

	# Bottom row is never blocked; upper rows are blocked by the row below.
	check(not Rules.pyramid_blocked(s["pyramid"], 6, 0), "bottom row is free")
	check(Rules.pyramid_blocked(s["pyramid"], 5, 0), "row 5 blocked at deal")

	# Recycling is capped by difficulty.
	var hard := Rules.init_pyramid(9, Cards.new_rng(5))
	check_eq(hard["max_cycles"], 1, "hard floor allows one recycle")
	var drawn := Rules.pyramid_draw(hard)
	check_eq(drawn["waste"].size(), hard["waste"].size() + 1, "draw adds to waste")


func test_freecell() -> void:
	suite("freecell")
	var s := Rules.init_freecell(0, false, Cards.new_rng(2))
	check_eq(s["tableau"].size(), 8, "8 columns")
	check_eq(s["freecells"].size(), 4, "4 free cells by default")
	var dealt := 0
	for col in s["tableau"]:
		dealt += col.size()
		for c in col:
			check(c["face_up"], "freecell cards are all face up")
	check_eq(dealt, 52, "all 52 cards on the tableau")

	var extra := Rules.init_freecell(0, true, Cards.new_rng(2))
	check_eq(extra["freecells"].size(), 5, "skeleton key adds a fifth cell")

	# Descending, alternating colour; anything opens an empty column.
	var red_eight := [Cards.make_card(Cards.Suit.HEARTS, 8, true)]
	check(Rules.freecell_can_tableau(Cards.make_card(Cards.Suit.SPADES, 7), red_eight),
		"black seven onto red eight")
	check(not Rules.freecell_can_tableau(Cards.make_card(Cards.Suit.DIAMONDS, 7), red_eight),
		"red seven rejected on red eight")
	check(Rules.freecell_can_tableau(Cards.make_card(0, 5), []), "any card opens an empty column")

	# Supermove capacity = (free cells + 1) × 2^(empty columns).
	check_eq(Rules.freecell_max_movable(s), 5, "4 cells, 0 empty columns moves 5")
	var roomy := Cards.clone_state(s)
	roomy["tableau"][0] = []
	check_eq(Rules.freecell_max_movable(roomy), 10, "one empty column doubles capacity")
	# Occupying a cell drops capacity to (3+1) x 2^1 = 8.
	roomy["freecells"][0] = Cards.make_card(0, 1)
	check_eq(Rules.freecell_max_movable(roomy), 8, "occupied cell reduces capacity")


func test_scoring() -> void:
	suite("scoring")
	RunState.new_run()
	RunState.gs = {"type": "klondike", "card_points": {}}

	var card := Cards.make_card(Cards.Suit.SPADES, 5)

	# 20 points is the per-card ceiling however it is accumulated.
	check_eq(RunState.award_card_points(card, 5), 5, "waste-to-tableau awards 5")
	check_eq(RunState.score, 5, "score reflects the award")
	check_eq(RunState.award_card_points(card, 20), 15, "foundation awards only the remainder")
	check_eq(RunState.score, 20, "card total caps at 20")
	check_eq(RunState.award_card_points(card, 20), 0, "a maxed card earns nothing more")

	# A different card has its own budget.
	var other := Cards.make_card(Cards.Suit.HEARTS, 9)
	check_eq(RunState.award_card_points(other, 20), 20, "second card gets a full 20")
	check_eq(RunState.total_card_points(), 40, "ledger totals both cards")

	# Score floors at zero and the ledger records every event.
	RunState.add_score(-1000, "penalty")
	check_eq(RunState.score, 0, "score never goes below zero")
	check(RunState.score_log.size() >= 4, "score log records events")

	# Floor-clear bonus scales with depth: 100 × (10 - floor).
	RunState.score = 0
	RunState.floor_index = 0
	RunState.gtype = "klondike"
	RunState.done = []
	RunState.next_floor()
	check_eq(RunState.score, 1000, "clearing floor 0 awards 1000")

	check_eq(GameData.MAX_CARD_POINTS, 1040, "perfect card score is 52 x 20")


## Each variant scores a move the way the web build did — not with the uniform
## 20-point-per-card model, which only Klondike uses. Drives the real game-screen
## scoring methods so a regression in _score_move / _tripeaks_play / _pyramid_click
## is caught, not just the constants.
func test_variant_scoring() -> void:
	suite("per-variant scoring")

	var packed := load("res://scenes/screens/game_screen.tscn") as PackedScene
	var screen := packed.instantiate()
	add_child(screen)  # resolves @onready nodes; the zero-size board no-ops _rebuild

	# ── Klondike: waste→tableau is 5, →foundation fills to the 20 cap. ──
	RunState.new_run()
	RunState.gtype = "klondike"
	RunState.gs = {"type": "klondike", "card_points": {}}
	RunState.score = 0
	var kc := Cards.make_card(Cards.Suit.SPADES, 5)
	screen._score_move(RunState.gs, {"kind": "waste"}, {"kind": "tableau", "col": 0}, [kc])
	check_eq(RunState.score, 5, "klondike waste→tableau scores 5")
	screen._score_move(RunState.gs, {"kind": "tableau", "col": 0}, {"kind": "foundation", "col": 0}, [kc])
	check_eq(RunState.score, 20, "klondike →foundation tops the same card up to 20")

	# Tableau→tableau earns nothing.
	RunState.score = 0
	RunState.gs = {"type": "klondike", "card_points": {}}
	screen._score_move(RunState.gs, {"kind": "tableau", "col": 1}, {"kind": "tableau", "col": 2},
		[Cards.make_card(Cards.Suit.HEARTS, 9)])
	check_eq(RunState.score, 0, "klondike tableau→tableau scores nothing")

	# ── FreeCell: a flat 5 to a foundation, never touching the card ledger. ──
	RunState.gtype = "freecell"
	RunState.gs = {"type": "freecell", "card_points": {}}
	RunState.score = 0
	screen._score_move(RunState.gs, {"kind": "tableau", "col": 0}, {"kind": "foundation", "col": 0},
		[Cards.make_card(Cards.Suit.CLUBS, 1)])
	check_eq(RunState.score, 5, "freecell →foundation scores a flat 5")
	check_eq(RunState.total_card_points(), 0, "freecell does not use the 20-point ledger")

	# ── Spider: only the +100 suit bonus; a plain move scores nothing. ──
	RunState.gtype = "spider"
	RunState.gs = {"type": "spider", "card_points": {}}
	RunState.score = 0
	screen._score_move(RunState.gs, {"kind": "tableau", "col": 0}, {"kind": "tableau", "col": 1},
		[Cards.make_card(Cards.Suit.SPADES, 10)])
	check_eq(RunState.score, 0, "spider tableau move scores nothing on its own")

	# ── TriPeaks: streak length per card, +15 for a peak; a failed play resets. ──
	RunState.gtype = "tripeaks"
	RunState.score = 0
	RunState.tp_streak = 0
	var pyr := []
	for i in 28:
		pyr.append(null)
	pyr[0] = Cards.make_card(Cards.Suit.HEARTS, 6)   # a peak (index < 3)
	pyr[27] = Cards.make_card(Cards.Suit.SPADES, 2)  # keeps the board unwon
	RunState.gs = {"type": "tripeaks", "pyramid": pyr,
		"waste": [Cards.make_card(Cards.Suit.CLUBS, 5)], "card_points": {}}
	screen._tripeaks_play({"kind": "pyramid", "index": 0})
	check_eq(RunState.tp_streak, 1, "first tripeaks play sets streak to 1")
	check_eq(RunState.score, 16, "peak play scores streak(1) + 15 bonus")

	# A failed play (an unplayable free card) resets the streak.
	screen._tripeaks_play({"kind": "pyramid", "index": 27})  # rank 2 vs waste top rank 6
	check_eq(RunState.tp_streak, 0, "a failed tripeaks play resets the streak")

	# ── Pyramid: any pair summing to 13 is +10; a King clears alone for +5. ──
	RunState.gtype = "pyramid"
	RunState.score = 0
	screen._selection = {}
	var ppyr := []
	for i in 28:
		ppyr.append(Cards.make_card(Cards.Suit.SPADES, 4))  # filler, never clicked
	ppyr[21] = Cards.make_card(Cards.Suit.HEARTS, 6)
	ppyr[22] = Cards.make_card(Cards.Suit.CLUBS, 7)
	ppyr[23] = Cards.make_card(Cards.Suit.DIAMONDS, 13)
	RunState.gs = {"type": "pyramid", "pyramid": ppyr, "waste": [], "card_points": {}}
	screen._pyramid_click({"kind": "pyramid", "index": 21})  # selects the 6
	screen._pyramid_click({"kind": "pyramid", "index": 22})  # 6 + 7 = 13
	check_eq(RunState.score, 10, "pyramid pair scores a flat 10")

	RunState.score = 0
	screen._selection = {}
	screen._pyramid_click({"kind": "pyramid", "index": 23})  # a King clears alone
	check_eq(RunState.score, 5, "pyramid king scores a flat 5")

	remove_child(screen)
	screen.queue_free()
	RunState.new_run()


## The in-game screen carries every element the web build showed during play:
## the moves counter, gold, the per-variant rules strip, and the shuffle / pause
## controls, plus the pause and score-history overlays.
func test_game_hud() -> void:
	suite("in-game HUD elements")
	RunState.new_run()
	RunState.gtype = "klondike"
	RunState.start_game("klondike", 4)
	RunState.gold = 320
	RunState.add_score(20, "card points")

	var packed := load("res://scenes/screens/game_screen.tscn") as PackedScene
	var screen := packed.instantiate()
	add_child(screen)

	# Every required readout and control is wired into the Win95 chrome.
	check(screen.get_node_or_null("Rows/Toolbar/ToolRow/Moves") != null, "moves counter present")
	check(screen.get_node_or_null("Rows/Toolbar/ToolRow/Gold") != null, "gold display present")
	check(screen.get_node_or_null("Rows/Toolbar/ToolRow/Hearts") != null, "hearts present")
	check(screen._score_pane is Button, "score is a clickable status pane")
	check(screen.get_node_or_null("Rows/Toolbar/ToolRow/Shuffle") != null, "shuffle button present")
	check(screen.get_node_or_null("Rows/Toolbar/ToolRow/Pause") != null, "pause button present")
	check(screen.get_node_or_null("Rows/Toolbar/ToolRow/Abandon") != null, "abandon button present")
	check(screen.get_node_or_null("Rows/TitleBar/TitleRow/TitleText") != null, "title bar present")
	check(screen.get_node_or_null("Overlays") is CanvasLayer, "overlay layer present")

	check(screen.get_node_or_null("Rows/Rules") == null,
		"the rules strip is gone — the patron's How to play replaced it")
	check("320" in screen._gold_label.text, "gold shows the current amount")

	# The score-history overlay builds its rows and clears cleanly.
	var overlays: CanvasLayer = screen.get_node("Overlays")
	screen._show_score_history()
	check_eq(overlays.get_child_count(), 1, "score history opens one overlay")
	screen._clear_overlays()
	await get_tree().process_frame
	check_eq(overlays.get_child_count(), 0, "clearing removes the overlay")

	# The pause overlay stops the clock; resuming is available on it.
	screen._on_pause()
	check_eq(overlays.get_child_count(), 1, "pause opens one overlay")

	# It carries the interface-size picker, so a player on a big screen can fix
	# the text without abandoning the run to reach the title-screen options.
	var pause_text := ""
	for l in overlays.find_children("*", "Label", true, false):
		pause_text += (l as Label).text + "\n"
	check(pause_text.contains(Locale.t("Interface Size").to_upper()),
		"the pause overlay offers the interface size")
	var sizes := 0
	for b in overlays.find_children("*", "Button", true, false):
		if (b as Button).text.ends_with("%"):
			sizes += 1
	check_eq(sizes, SaveManager.UI_SCALES.size(), "one button per size")

	screen._clear_overlays()
	await get_tree().process_frame

	remove_child(screen)
	screen.queue_free()
	RunState.new_run()


## Clearing a floor raises the floor-clear overlay and holds there; the
## floor-clear bonus and the routing onward happen only when the player descends,
## matching the web build's winOverlay → nextFloor flow.
func test_win_overlay() -> void:
	suite("floor-clear overlay")
	SaveManager.erase_all()
	RunState.new_run()
	RunState.start_game("klondike", 0)

	# A solved Klondike board: every foundation complete A→K.
	var won := {"type": "klondike", "tableau": [[], [], [], [], [], [], []],
		"stock": [], "waste": [], "foundations": [[], [], [], []], "card_points": {}}
	for suit in 4:
		for rank in range(1, 14):
			won["foundations"][suit].append(Cards.make_card(suit, rank))
	RunState.gs = won
	check(Rules.is_won(won), "board is solved")

	var packed := load("res://scenes/screens/game_screen.tscn") as PackedScene
	var screen := packed.instantiate()
	add_child(screen)
	var overlays: CanvasLayer = screen.get_node("Overlays")

	# Winning raises exactly one overlay and does not advance on its own.
	screen._check_win()
	check(RunState.win_overlay, "win sets the overlay flag")
	# One MODAL overlay. The floor-clear score bonus is settled at win time now,
	# so its "+N pts" float rides along on the same layer; it is transient and
	# grouped apart precisely so it is not mistaken for a dialog.
	var modals := 0
	for node in overlays.get_children():
		if not node.is_in_group("score_float"):
			modals += 1
	check_eq(modals, 1, "win raises exactly one modal overlay")
	check(not RunState.done.has(0), "the floor is not cleared until the player descends")

	# Descending clears the floor and routes onward (to the shop from floor 0).
	var button := _first_button(overlays)
	check(button != null, "overlay carries a descend button")
	if button != null:
		button.pressed.emit()
	check(RunState.done.has(0), "descending marks the floor cleared")
	check_eq(RunState.screen, "map", "descending from floor 0 returns to the tower")

	remove_child(screen)
	screen.queue_free()
	RunState.new_run()
	SaveManager.erase_all()


func _first_button(node: Node) -> Button:
	for c in node.get_children():
		if c is Button:
			return c
		var found := _first_button(c)
		if found != null:
			return found
	return null


## Clearing a card in TriPeaks or Pyramid leaves no placeholder behind, so the
## board must be centred on its fixed footprint, not the bounding box of whatever
## cards are left. Otherwise every removal re-centres the shrinking cluster and
## the surviving cards visibly jump on each click. This lays out a real board and
## checks a card that is NOT touched stays exactly where it was after its
## neighbours are cleared.
func test_board_centring_stable() -> void:
	suite("board centring is stable")
	RunState.new_run()
	RunState.start_game("tripeaks", 0)

	get_window().size = Vector2i(1280, 720)
	var packed := load("res://scenes/screens/game_screen.tscn") as PackedScene
	var screen := packed.instantiate()
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(screen)
	for _i in 6:
		await get_tree().process_frame

	var board: Control = screen.get_node("Rows/Board/Felt")
	check(board.size.x > 1.0, "board has a real size to lay out in")

	# The footprint used for centring is the same full board before and after.
	var full_width: float = screen._content_width(RunState.gs)

	# A base-row card (index 27) that we never remove — record where it sits.
	var before = _card_pos_for(board, 27)
	check(before != null, "found the untouched base-row card before clearing")

	# Clear the three peaks and several other cards, then re-lay-out.
	var gs := Cards.clone_state(RunState.gs)
	for i in [0, 1, 2, 3, 4, 5, 9, 10, 11]:
		gs["pyramid"][i] = null
	RunState.gs = gs
	screen._rebuild()

	check_eq(screen._content_width(RunState.gs), full_width,
		"the centring footprint is unchanged when cards are cleared")

	var after = _card_pos_for(board, 27)
	check(after != null, "the untouched base-row card is still on the board")
	if before != null and after != null:
		check(before.distance_to(after) < 0.5,
			"an untouched card does not move when its neighbours are cleared")

	remove_child(screen)
	screen.queue_free()
	RunState.new_run()


## Position of the spawned pyramid/tripeaks card at the given index, or null.
func _card_pos_for(board: Control, index: int):
	for c in board.get_children():
		if not (c is Control):
			continue
		var m: Dictionary = c.get_meta("slot", {})
		if m.get("kind") == "pyramid" and int(m.get("index", -1)) == index:
			return (c as Control).position
	return null


## The TriPeaks streak survives undo, so rewinding a play restores the streak the
## board had before it — matching the web build's undo snapshot.
func test_tp_streak_undo() -> void:
	suite("tripeaks streak undo")
	RunState.new_run()
	RunState.gs = {"type": "tripeaks", "card_points": {}}
	RunState.tp_streak = 3
	RunState.push_undo()
	RunState.tp_streak = 4
	check(RunState.undo_move(), "undo succeeds")
	check_eq(RunState.tp_streak, 3, "undo restores the streak to its pre-move value")
	RunState.new_run()


func test_shop_and_choices() -> void:
	suite("shop and progression")
	var items := GameData.generate_shop_items([], Cards.new_rng(4))
	check_eq(items.size(), 3, "shop offers 3 items")
	var ids := {}
	for it in items:
		ids[it["id"]] = true
	check_eq(ids.size(), 3, "shop items are distinct")

	# Owned items are never offered again.
	var owned := []
	for it in GameData.SHOP_ITEMS:
		owned.append(it["id"])
	check_eq(GameData.generate_shop_items(owned, Cards.new_rng(4)).size(), 0,
		"nothing offered when everything is owned")

	# John Dee's shop is themed: only items that reveal the hidden or look ahead
	# (plus his two emergency escapes), never the off-theme utilities.
	var dee := GameData.patron_item_pool("johndee")
	check_eq(dee.size(), 9, "John Dee's shop pool is nine items")
	var dee_ids := {}
	for it in dee:
		dee_ids[it["id"]] = true
	for id in ["sticky-note", "pencil", "magnifier", "stapler", "paperclip",
			"calculator", "master-key", "extinguisher", "exec-chair"]:
		check(dee_ids.has(id), "John Dee stocks %s" % id)
	check(not dee_ids.has("rubber-band"), "John Dee drops off-theme Knotted Cord")
	check(not dee_ids.has("coffee"), "John Dee drops off-theme Mortlake Brew")
	check(not dee_ids.has("briefcase"), "John Dee drops off-theme Hermetic Casket")
	for it in GameData.generate_shop_items([], Cards.new_rng(7), "johndee"):
		check(dee_ids.has(it["id"]), "a generated John Dee item is within his pool")
	# A patron with no defined pool sells the whole catalogue.
	check_eq(GameData.patron_item_pool("nobody").size(), GameData.SHOP_ITEMS.size(),
		"an unmapped patron offers the full catalogue")

	# The patron picker card needs a name, an occupation and a strategy flavour
	# line for John Dee.
	var dee_entry := {}
	for p in Narrative.PATRONS:
		if p["id"] == "johndee":
			dee_entry = p
	check(not dee_entry.is_empty(), "John Dee is a selectable patron")
	check_eq(String(dee_entry["occupation"]), "Elizabeth I's astrologer and master spy",
		"John Dee's occupation is set")
	check(String(dee_entry.get("tagline", "")).length() > 0, "John Dee has a strategy flavour line")

	# Picking a patron records it on the run and moves to the map.
	var packed := load("res://scenes/screens/patron_select_screen.tscn") as PackedScene
	var picker := packed.instantiate()
	add_child(picker)
	RunState.patron = ""
	picker._choose("johndee")
	check_eq(RunState.patron, "johndee", "choosing a patron records it on the run")
	check_eq(RunState.screen, "map", "choosing a patron advances to the map")
	remove_child(picker)
	picker.queue_free()

	# Mary stays a padlocked "???" until John Dee's thread is uncovered, then
	# her card is shown and can be picked. The picker used to read only the
	# static `revealed: false` and never asked the save, so she never opened.
	var marie_entry := {}
	for p in Narrative.PATRONS:
		if p["id"] == "marie":
			marie_entry = p
	SaveManager.erase_all()
	picker = packed.instantiate()
	add_child(picker)
	check(not picker._is_playable(marie_entry), "Mary is locked before Dee's thread")
	var card: Control = picker._build_card(marie_entry)
	check_eq(card.gui_input.get_connections().size(), 0, "her locked card cannot be clicked")
	card.free()
	SaveManager.mark_seen("unlocked_connections", "johndee")
	check(picker._is_playable(marie_entry), "uncovering Dee's thread makes Mary playable")
	card = picker._build_card(marie_entry)
	check_eq(card.gui_input.get_connections().size(), 1, "her card can now be clicked")
	# A click anywhere on the card, the portrait included, reaches the card:
	# nothing inside it may stop the mouse.
	var stoppers := 0
	var stack: Array = card.get_children()
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Control and (n as Control).mouse_filter == Control.MOUSE_FILTER_STOP:
			stoppers += 1
		stack.append_array(n.get_children())
	check_eq(stoppers, 0, "nothing inside the card, portrait included, swallows the click")
	card.free()
	# Every portrait is cut to the same square, whatever the source shape.
	for p in Narrative.PATRONS:
		if p.has("img") and ResourceLoader.exists(String(p["img"])):
			var sq: Texture2D = picker.square_portrait(load(String(p["img"])))
			check_eq(sq.get_width(), sq.get_height(), "%s's portrait is square" % p["id"])

	# The compendium keeps her hidden until Dee's thread names her, even though
	# she is flagged playable — then shows her, and grants The other Queen.
	SaveManager.erase_all()
	check(not SaveManager._compendium_entry_visible(marie_entry),
		"a fresh save does not list Mary in the compendium")
	var comp: Control = load("res://scenes/screens/compendium_screen.tscn").instantiate()
	add_child(comp)
	check(not comp._entry_unlocked(marie_entry), "the compendium shows her as unknown")
	SaveManager.mark_seen("unlocked_connections", "johndee")
	Achievements.on_connection_unlocked()
	check(comp._entry_unlocked(marie_entry), "Dee's thread reveals her in the compendium")
	check(Achievements.is_granted(Achievements.REVEAL_MARY), "and grants The other Queen")
	comp.queue_free()
	remove_child(picker)
	picker.queue_free()
	picker = packed.instantiate()
	add_child(picker)
	check_eq(picker._confirm.text, "Select a Time Patron to begin your descent.",
		"with two patrons on offer the prompt no longer names Dee")
	remove_child(picker)
	picker.queue_free()
	SaveManager.erase_all()

	for item in GameData.SHOP_ITEMS:
		check(item.has("effect") and item["effect"] != "", "item %s has an effect" % item["id"])
		check(int(item["price"]) > 0, "item %s has a price" % item["id"])
		check(int(item["tier"]) >= 0 and int(item["tier"]) <= 3, "item %s tier in range" % item["id"])

	var choices := GameData.generate_choices(Cards.new_rng(8))
	check_eq(choices.size(), 10, "10 floors of choices")
	check_eq(choices[0]["left"], "klondike", "floor 10 always offers klondike")
	check_eq(choices[9]["left"], "freecell", "final floor is freecell")
	for i in 9:
		check(choices[i]["left"] != choices[i]["right"], "floor %d offers two different games" % i)

	# Difficulty bands.
	check_eq(Rules.difficulty(0), "easy", "floor 0 is easy")
	check_eq(Rules.difficulty(5), "medium", "floor 5 is medium")
	check_eq(Rules.difficulty(9), "hard", "floor 9 is hard")

	# Gold breakdown. The board payout is passed separately and is already in
	# the purse, so what these totals measure is the end-of-floor bonus alone.
	var perfect := GameData.floor_gold_breakdown(60000, 1000, 0, true)
	var total := 0
	for row in perfect:
		if row["earned"] and not bool(row.get("already_paid", false)):
			total += int(row["amount"])
	check_eq(total, 35, "perfect floor earns 10+8+7 skill bonuses +10 score")

	# A messy clear earns nothing at the end. That is not a punishment: the
	# floor already paid about GOLD_PER_FLOOR into the purse while it was being
	# played, and that payout is what clearing a floor is worth now.
	var sloppy := GameData.floor_gold_breakdown(400000, 0, 3, false)
	var sloppy_total := 0
	for row in sloppy:
		if row["earned"] and not bool(row.get("already_paid", false)):
			sloppy_total += int(row["amount"])
	check_eq(sloppy_total, 0, "a slow clear with undos earns no end bonus")


func test_save_round_trip() -> void:
	suite("local save")
	SaveManager.erase_all()
	check_eq(int(SaveManager.profile["banked_credits"]), 0, "fresh profile starts empty")
	check(not SaveManager.has_run(), "no run in a fresh save")

	# Profile persists.
	SaveManager.add_banked_credits(250)
	SaveManager.set_cardback("dee")
	SaveManager.mark_seen("seen_dee_topics", "tower")
	SaveManager.reveal_patron("marie")
	check(SaveManager.save_game(), "save writes successfully")

	SaveManager.load_game()
	check_eq(int(SaveManager.profile["banked_credits"]), 250, "credits survive a reload")
	check_eq(SaveManager.profile["cardback"], "dee", "card back survives a reload")
	check(SaveManager.has_seen("seen_dee_topics", "tower"), "seen topics survive")
	check(SaveManager.is_patron_revealed("marie"), "patron reveal survives")

	check(not SaveManager.spend_banked_credits(9999), "cannot overspend")
	check(SaveManager.spend_banked_credits(100), "can spend what we have")
	check_eq(int(SaveManager.profile["banked_credits"]), 150, "spending deducts")

	# A run round-trips through the save file, board included.
	RunState.new_run()
	RunState.lives = 2
	RunState.floor_index = 4
	RunState.score = 777
	RunState.gold = 42
	RunState.gtype = "spider"
	RunState.gs = Rules.init_spider(4, Cards.new_rng(1))
	RunState.inventory = [GameData.item_by_id("coffee")]
	var snapshot := RunState.to_snapshot()
	SaveManager.store_run(snapshot)
	SaveManager.save_game()

	SaveManager.load_game()
	check(SaveManager.has_run(), "saved run is detected")
	RunState.from_snapshot(SaveManager.run)
	check_eq(RunState.lives, 2, "lives restored")
	check_eq(RunState.floor_index, 4, "floor restored")
	check_eq(RunState.score, 777, "score restored")
	check_eq(RunState.gold, 42, "gold restored")
	check_eq(RunState.gtype, "spider", "game type restored")
	check_eq(RunState.inventory.size(), 1, "inventory restored")
	check_eq(RunState.gs["tableau"].size(), 10, "board restored with all columns")
	check_eq(RunState.gs["type"], "spider", "board type restored")

	# Local high scores replace the online leaderboard.
	SaveManager.highscores = []
	SaveManager.record_score("Ada", 5000, 300.0, true)
	SaveManager.record_score("Grace", 9000, 400.0, true)
	SaveManager.record_score("Alan", 9000, 200.0, false)
	check_eq(SaveManager.highscores.size(), 3, "three scores recorded")
	check_eq(SaveManager.highscores[0]["name"], "Alan", "higher score with faster time ranks first")
	check_eq(SaveManager.highscores[1]["name"], "Grace", "tie broken by time")
	check_eq(SaveManager.highscores[2]["name"], "Ada", "lowest score ranks last")

	# The table is capped.
	for i in 30:
		SaveManager.record_score("Filler%d" % i, i, 100.0, false)
	check_eq(SaveManager.highscores.size(), SaveManager.MAX_HIGHSCORES, "table is capped")

	# An empty name does not produce a blank row.
	SaveManager.highscores = []
	SaveManager.record_score("   ", 10, 10.0, false)
	check_eq(SaveManager.highscores[0]["name"], "Anonymous", "blank names become Anonymous")

	# A corrupt file is recovered from rather than crashing.
	var f := FileAccess.open(SaveManager.SAVE_PATH, FileAccess.WRITE)
	f.store_string("{ this is not valid json")
	f.close()
	SaveManager.load_game()
	check_eq(int(SaveManager.profile["banked_credits"]), 0, "corrupt save falls back to defaults")
	check(FileAccess.file_exists("user://savegame.corrupt.json"), "corrupt save is kept aside")

	SaveManager.erase_all()


## The four-slot save system: independent profiles, named players, persistence,
## deletion, and migration from the old single-profile format.
func test_save_slots() -> void:
	suite("save slots")
	SaveManager.erase_all()
	check(not SaveManager.any_slot_exists(), "no slots on a fresh save")

	# Create a named game in slot 0 and give it some progress.
	SaveManager.new_game(0, "Alice")
	check_eq(SaveManager.active_slot, 0, "new_game activates its slot")
	check_eq(SaveManager.player_name, "Alice", "the player name is stored")
	check(SaveManager.slot_exists(0), "slot 0 now exists")
	SaveManager.add_banked_credits(300)
	SaveManager.save_game()

	# A second slot is independent — its own name, its own empty profile.
	SaveManager.new_game(1, "Bob")
	check_eq(SaveManager.player_name, "Bob", "slot 1 has its own name")
	check_eq(int(SaveManager.profile["banked_credits"]), 0, "slot 1 starts with no energy")

	var s0 := SaveManager.slot_summary(0)
	var s1 := SaveManager.slot_summary(1)
	check(s0["exists"] and s0["name"] == "Alice", "summary reads slot 0 as Alice")
	check_eq(int(s0["banked_credits"]), 300, "slot 0 kept its energy")
	check(s1["exists"] and s1["name"] == "Bob", "summary reads slot 1 as Bob")
	check(not SaveManager.slot_summary(2)["exists"], "slot 2 is empty")

	# Switching back to slot 0 restores its data.
	SaveManager.load_slot(0)
	check_eq(SaveManager.player_name, "Alice", "loading slot 0 restores its name")
	check_eq(int(SaveManager.profile["banked_credits"]), 300, "loading slot 0 restores its energy")

	# An empty name falls back to a default rather than a nameless slot.
	SaveManager.new_game(2, "   ")
	check_eq(SaveManager.player_name, "Player 3", "a blank name defaults to Player N")

	# Deletion empties just that slot.
	SaveManager.delete_slot(1)
	check(not SaveManager.slot_exists(1), "deleted slot is empty")
	check(SaveManager.slot_exists(0), "other slots survive deletion")

	# Persistence across a reload.
	SaveManager.save_game()
	SaveManager.load_game()
	check(SaveManager.slot_exists(0) and SaveManager.slot_summary(0)["name"] == "Alice",
		"slots survive a save/load cycle")

	# Migration: an old v1 single-profile file folds into slot 0 as "Player 1".
	SaveManager.erase_all()
	var legacy := {"version": 1, "profile": {"banked_credits": 777}, "run": {},
		"highscores": [{"name": "Zed", "score": 42, "time": 10.0}]}
	var f := FileAccess.open(SaveManager.SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(legacy))
	f.close()
	SaveManager.load_game()
	check(SaveManager.slot_exists(0), "migrated save has a slot 0")
	check_eq(SaveManager.slot_summary(0)["name"], "Player 1", "migrated slot is named Player 1")
	check_eq(int(SaveManager.profile["banked_credits"]), 777, "migrated profile keeps its energy")
	check_eq(SaveManager.highscores.size(), 1, "migrated high scores survive")

	SaveManager.erase_all()


## One-click play sends a clicked card to its most obvious legal home.
func test_auto_play() -> void:
	suite("one-click auto-play")
	RunState.new_run()
	RunState.gtype = "klondike"
	var gs := {"type": "klondike",
		"tableau": [[Cards.make_card(Cards.Suit.SPADES, 1, true)], [], [], [], [], [], []],
		"stock": [], "waste": [], "foundations": [[], [], [], []], "card_points": {}}
	Cards.assign_uids(gs)
	RunState.gs = gs
	RunState.score = 0

	var screen: Node = load("res://scenes/screens/game_screen.tscn").instantiate()
	add_child(screen)
	var moved: bool = screen._auto_play({"kind": "tableau", "col": 0, "index": 0})
	check(moved, "clicking a lone ace auto-plays it")
	check_eq(RunState.gs["foundations"][Cards.Suit.SPADES].size(), 1, "the ace went to its foundation")
	check(RunState.gs["tableau"][0].is_empty(), "the source column emptied")

	# A card with no legal move does not move.
	RunState.gs = {"type": "klondike",
		"tableau": [[Cards.make_card(Cards.Suit.SPADES, 7, true)], [], [], [], [], [], []],
		"stock": [], "waste": [], "foundations": [[], [], [], []], "card_points": {}}
	Cards.assign_uids(RunState.gs)
	check(not screen._auto_play({"kind": "tableau", "col": 0, "index": 0}),
		"a card with no obvious move does not auto-play")

	remove_child(screen)
	screen.queue_free()
	RunState.new_run()


## Floor choices always keep Klondike on floor 1 and FreeCell on the boss floor,
## and abandoning re-rolls the current floor; forfeiting ends the run.
func test_floor_choices_and_forfeit() -> void:
	suite("floor choices, abandon, forfeit")
	for trial in 25:
		var c0 := GameData.floor_choice(0)
		check(c0["left"] == "klondike" or c0["right"] == "klondike",
			"floor 1 always offers Klondike")
	var boss := GameData.floor_choice(GameData.TOTAL_FLOORS - 1)
	check(boss["left"] == "freecell" and boss["right"] == "freecell",
		"the last floor is the FreeCell boss")

	# Abandoning re-rolls the current floor's choice (and floor 0 keeps Klondike).
	SaveManager.erase_all()
	RunState.new_run()
	RunState.floor_index = 0
	RunState._reshuffle_floor_choice()
	var f0: Dictionary = RunState.choices[0]
	check(f0["left"] == "klondike" or f0["right"] == "klondike",
		"re-rolled floor 1 still offers Klondike")

	# Forfeiting drops every life and routes to the score screen.
	RunState.new_run()
	RunState.lives = 3
	RunState.floor_index = 2
	RunState.forfeit_run()
	check_eq(RunState.lives, 0, "forfeit spends every life")
	check_eq(RunState.screen, "gameover", "forfeit routes to game over")
	SaveManager.erase_all()


## Drives a complete 10-floor run through the real progression code, clearing
## each floor by force. Catches breakage in the floor/shop/victory chain that
## unit tests on individual rules would miss.
func test_full_run() -> void:
	suite("full run progression")
	SaveManager.erase_all()
	RunState.new_run()

	check_eq(RunState.lives, 3, "run starts with 3 lives")
	check_eq(RunState.floor_index, 0, "run starts on floor 0")
	check_eq(RunState.choices.size(), 10, "run has 10 floors of choices")

	var reached_victory := [false]
	RunState.game_won.connect(func(): reached_victory[0] = true)

	for f in GameData.TOTAL_FLOORS:
		var choice: Dictionary = RunState.choices[f]
		var type: String = choice["left"]
		RunState.start_game(type, f)
		check_eq(RunState.screen, "game", "floor %d enters the game screen" % f)
		check(not RunState.gs.is_empty(), "floor %d deals a board" % f)
		check_eq(RunState.gs["type"], type, "floor %d board matches chosen type" % f)

		check_eq(RunState.undos_remaining(), GameData.UNDOS_PER_FLOOR,
			"floor %d starts with a full undo budget" % f)
		RunState.push_undo()
		check(RunState.undo_move(), "undo works on floor %d" % f)
		check_eq(RunState.undos_remaining(), GameData.UNDOS_PER_FLOOR - 1,
			"undo consumes budget on floor %d" % f)

		RunState.next_floor()

	check(reached_victory[0], "clearing 10 floors reaches victory")
	check_eq(RunState.done.size(), GameData.TOTAL_FLOORS, "all 10 floors marked done")
	# Floor bonuses are 100 x (10-floor), summing to 100 x (10+9+...+1).
	check_eq(RunState.score, 5500, "floor bonuses total 5500")

	# Losing all three lives ends the run.
	RunState.new_run()
	RunState.start_game("klondike", 0)
	check(RunState.abandon_floor(), "first abandon costs a life")
	check_eq(RunState.lives, 2, "two lives left")
	check(RunState.abandon_floor(), "second abandon costs a life")
	check(not RunState.abandon_floor(), "third abandon ends the run")
	check_eq(RunState.screen, "gameover", "run ends on the gameover screen")

	# A no-life-abandon item is consumed instead of a life.
	RunState.new_run()
	RunState.start_game("klondike", 0)
	RunState.inventory = [GameData.item_by_id("extinguisher")]
	check(not RunState.abandon_floor(), "item absorbs the abandon")
	check_eq(RunState.lives, 3, "no life lost while the item is held")
	check_eq(RunState.inventory.size(), 0, "item is consumed")

	# Clearing a floor pays its bonuses and goes straight back to the tower: the
	# between-floors shop is gone, the patron sells during the floor instead.
	RunState.new_run()
	RunState.start_game("klondike", 0)
	check_eq(RunState.shop_items.size(), 3, "a floor opens with three offers")
	RunState.next_floor()
	check_eq(RunState.screen, "map", "clearing a floor returns to the tower")
	check(RunState.shop_gold_earned > 0, "the floor awards credits")
	check_eq(RunState.gold, RunState.shop_gold_earned, "credits are banked")
	check_eq(RunState.floor_index, 1, "floor advances")

	SaveManager.erase_all()


## Locks the difficulty / floor / variant tuning to the web build (diff(),
## genChoices and the per-variant init functions in index.html). Floor index 0
## is floor 10; 9 is floor 1.
func test_difficulty_matches_web() -> void:
	suite("difficulty matches the web build")
	var rng := Cards.new_rng(99)

	# diff(): easy on indices 0-3, medium on 4-6, hard on 7-9.
	var bands := ["easy", "easy", "easy", "easy", "medium", "medium", "medium",
		"hard", "hard", "hard"]
	for i in 10:
		check_eq(Rules.difficulty(i), bands[i], "floor index %d difficulty band" % i)

	# Klondike: draw 1 on easy else 3; recycles unlimited except 3 on hard.
	var kl_easy := Rules.init_klondike(0, rng)
	check_eq(int(kl_easy["draw_count"]), 1, "klondike easy draws 1")
	check_eq(int(kl_easy["draws_left"]), 999, "klondike easy recycles unlimited")
	var kl_med := Rules.init_klondike(5, rng)
	check_eq(int(kl_med["draw_count"]), 3, "klondike medium draws 3")
	check_eq(int(kl_med["draws_left"]), 999, "klondike medium recycles unlimited")
	var kl_hard := Rules.init_klondike(9, rng)
	check_eq(int(kl_hard["draw_count"]), 3, "klondike hard draws 3")
	check_eq(int(kl_hard["draws_left"]), 3, "klondike hard capped at 3 recycles")

	# Spider: 1 / 2 / 4 suits.
	check_eq(int(Rules.init_spider(0, rng)["suits"]), 1, "spider easy is one suit")
	check_eq(int(Rules.init_spider(5, rng)["suits"]), 2, "spider medium is two suits")
	check_eq(int(Rules.init_spider(9, rng)["suits"]), 4, "spider hard is four suits")

	# TriPeaks: one recycle on easy, none otherwise.
	check_eq(int(Rules.init_tripeaks(0, rng)["max_recycle"]), 1, "tripeaks easy recycles once")
	check_eq(int(Rules.init_tripeaks(5, rng)["max_recycle"]), 0, "tripeaks medium never recycles")
	check_eq(int(Rules.init_tripeaks(9, rng)["max_recycle"]), 0, "tripeaks hard never recycles")

	# Pyramid: unlimited cycles on easy, 2 on medium, 1 on hard.
	check(int(Rules.init_pyramid(0, rng)["max_cycles"]) >= 9999, "pyramid easy unlimited cycles")
	check_eq(int(Rules.init_pyramid(5, rng)["max_cycles"]), 2, "pyramid medium allows two cycles")
	check_eq(int(Rules.init_pyramid(9, rng)["max_cycles"]), 1, "pyramid hard allows one cycle")

	# Floor line-up: Klondike offered on floor 10, FreeCell boss on floor 1, two
	# distinct variants on every floor in between.
	var choices := GameData.generate_choices(Cards.new_rng(3))
	check_eq(choices.size(), GameData.TOTAL_FLOORS, "ten floors of choices")
	check(choices[0]["left"] == "klondike" or choices[0]["right"] == "klondike",
		"floor 10 always offers klondike")
	check_eq(choices[GameData.TOTAL_FLOORS - 1]["left"], "freecell", "floor 1 is the freecell boss")
	check_eq(choices[GameData.TOTAL_FLOORS - 1]["right"], "freecell", "floor 1 offers only freecell")
	for i in range(1, GameData.TOTAL_FLOORS - 1):
		check(choices[i]["left"] != choices[i]["right"], "floor %d offers two distinct variants" % i)


## The online leaderboard's pure logic (Firestore encode/decode, merge) and the
## local sync-state bookkeeping. The network calls themselves aren't exercised
## headlessly — only the data plumbing that has to be right.
func test_leaderboard() -> void:
	suite("online leaderboard")

	# Local entry → Firestore typed fields, exactly the five allowed keys.
	var fields := Leaderboard.to_firestore_fields(
		{"name": "Ada", "score": 900, "time": 12.5, "all_floors": true, "date": 1690000000})
	check_eq(fields.keys().size(), 5, "exactly five fields are sent")
	check_eq(String(fields["name"]["stringValue"]), "Ada", "name encoded")
	check_eq(String(fields["score"]["integerValue"]), "900", "score encoded as an int")
	check_eq(bool(fields["allFloors"]["booleanValue"]), true, "allFloors encoded")
	check_eq(String(fields["date"]["integerValue"]), "1690000000000", "seconds date scaled to ms")
	check(fields["time"].has("integerValue"), "time sent as an integer, like the web build")
	check_eq(String(fields["time"]["integerValue"]), "12500", "seconds time scaled to ms")

	# An over-long name is clamped to the rules' 20-char limit.
	var long := Leaderboard.to_firestore_fields({"name": "X".repeat(40), "score": 1, "time": 1.0})
	check(String(long["name"]["stringValue"]).length() <= 20, "name clamped to 20 chars")

	# A runQuery response body → entries, skipping the empty readTime row.
	var body := '[{"document":{"fields":{"name":{"stringValue":"Grace"},' \
		+ '"score":{"integerValue":"7100"},"time":{"doubleValue":52.0},' \
		+ '"date":{"integerValue":"1690000000000"},"allFloors":{"booleanValue":false}}}},' \
		+ '{"readTime":"2020-01-01T00:00:00Z"}]'
	var parsed := Leaderboard.parse_run_query(body)
	check_eq(parsed.size(), 1, "readTime rows are skipped")
	check_eq(String(parsed[0]["name"]), "Grace", "name decoded")
	check_eq(int(parsed[0]["score"]), 7100, "score decoded")
	check_eq(float(parsed[0]["time"]), 52.0, "legacy Godot seconds (double) decoded as seconds")
	var web := Leaderboard.parse_run_query('[{"document":{"fields":{"name":{"stringValue":"W"},'
		+ '"score":{"integerValue":"1"},"time":{"integerValue":"2761804"},'
		+ '"date":{"integerValue":"1690000000000"},"allFloors":{"booleanValue":false}}}}]')
	check_eq(float(web[0]["time"]), 2761.804, "web milliseconds decoded as seconds")
	# Encode → decode round trip keeps the local value, so merge de-dup matches.
	var rt := Leaderboard.from_firestore_fields(Leaderboard.to_firestore_fields(
		{"name": "R", "score": 1, "time": 2831.345, "date": 1690000000}))
	check_eq("%.3f" % float(rt["time"]), "2831.345", "time survives the round trip")
	check_eq(bool(parsed[0]["all_floors"]), false, "allFloors decoded")

	# Merge: a score that exists both locally and online appears once; result is
	# sorted score desc then time asc.
	var local := [{"name": "Me", "score": 100, "time": 10.0},
		{"name": "Me", "score": 50, "time": 20.0}]
	var online := [{"name": "Me", "score": 100, "time": 10.0},
		{"name": "Rival", "score": 200, "time": 5.0}]
	var merged := Leaderboard.merge_scores(local, online, 10)
	check_eq(merged.size(), 3, "the shared score is de-duplicated")
	check_eq(int(merged[0]["score"]), 200, "highest score first")
	check_eq(int(merged[2]["score"]), 50, "lowest score last")

	# Merge respects the cap.
	var many := []
	for i in 30:
		many.append({"name": "P%d" % i, "score": i, "time": 1.0})
	check_eq(Leaderboard.merge_scores(many, [], 10).size(), 10, "merge caps to the limit")

	# Sync bookkeeping: a fresh score is unsynced and fires score_recorded;
	# marking it flips the flag.
	SaveManager.erase_all()
	SaveManager.new_game(0, "Tester")
	var captured := []
	var cb := func(e): captured.append(e)
	SaveManager.score_recorded.connect(cb)
	SaveManager.record_score("Tester", 500, 30.0, true)
	SaveManager.score_recorded.disconnect(cb)
	check_eq(captured.size(), 1, "recording a score emits score_recorded")
	check(not bool(captured[0].get("synced", true)), "a new score starts unsynced")
	check(SaveManager.unsynced_scores().size() >= 1, "unsynced score is listed")
	SaveManager.mark_score_synced(captured[0])
	check(bool(captured[0].get("synced", false)), "mark_score_synced flips the flag")
	check_eq(SaveManager.unsynced_scores().size(), 0, "nothing left to sync")

	# The harness guard: with online_enabled off, recording a score never starts
	# an upload (status stays put, nothing is marked in flight).
	check(not Leaderboard.online_enabled, "the test run has the online board switched off")
	var status_before := Leaderboard.status
	SaveManager.record_score("Tester", 400, 40.0, false)
	Leaderboard.sync_pending()
	Leaderboard.fetch_online()
	check_eq(Leaderboard.status, status_before, "no request is attempted while disabled")
	check_eq(Leaderboard._in_flight.size(), 0, "no upload is in flight while disabled")
	SaveManager.erase_all()


func test_hints() -> void:
	suite("hint finders")

	# Klondike: an exposed ace must be reported as a foundation move.
	var kl := Rules.init_klondike(5, Cards.new_rng(21))
	kl["waste"] = [Cards.make_card(Cards.Suit.SPADES, 1, true)]
	var found := Hints.klondike(kl, false)
	check_eq(found.size(), 1, "single-hint mode returns at most one hint")
	check_eq(found[0]["src"], "waste", "waste ace is found")
	check_eq(found[0]["tsrc"], "found", "waste ace targets a foundation")
	check(Hints.klondike(kl, true).size() >= 1, "all-hints mode returns at least as many")

	# Spider: a 6 onto a 7 in another column.
	var sp := Rules.init_spider(0, Cards.new_rng(22))
	sp["tableau"][0] = [Cards.make_card(0, 7, true)]
	sp["tableau"][1] = [Cards.make_card(0, 6, true)]
	var sp_hints := Hints.spider(sp, false)
	check_eq(sp_hints.size(), 1, "spider finds the 6-onto-7 move")
	check_eq(sp_hints[0]["col"], 1, "hint source is the 6's column")
	check_eq(sp_hints[0]["tcol"], 0, "hint target is the 7's column")

	# TriPeaks: only free cards adjacent in rank to the waste top.
	var tp := Rules.init_tripeaks(0, Cards.new_rng(23))
	tp["waste"] = [Cards.make_card(0, 7, true)]
	for i in 28:
		tp["pyramid"][i] = null
	tp["pyramid"][27] = Cards.make_card(1, 8, true)
	check_eq(Hints.tripeaks(tp, true).size(), 1, "tripeaks finds the adjacent card")
	tp["pyramid"][27] = Cards.make_card(1, 4, true)
	check_eq(Hints.tripeaks(tp, true).size(), 0, "tripeaks ignores non-adjacent ranks")

	# Pyramid: a king is always playable alone.
	var py := Rules.init_pyramid(0, Cards.new_rng(24))
	for i in 28:
		py["pyramid"][i] = null
	py["pyramid"][27] = Cards.make_card(0, 13, true)
	py["waste"] = []
	check_eq(Hints.pyramid(py, true).size(), 1, "pyramid finds the lone king")

	# FreeCell: an ace on a tableau top goes to a foundation.
	var fc := Rules.init_freecell(0, false, Cards.new_rng(25))
	fc["tableau"][0] = [Cards.make_card(Cards.Suit.HEARTS, 1, true)]
	var fc_hints := Hints.freecell(fc, false)
	check_eq(fc_hints.size(), 1, "freecell finds the ace")
	check_eq(fc_hints[0]["tsrc"], "found", "freecell prefers the foundation")

	# The dispatcher routes by board type.
	check(Hints.find(kl, false).size() > 0, "find() dispatches klondike")
	check_eq(Hints.find({}, false).size(), 0, "find() on an empty board returns nothing")


## The Scrying Glass finds a move, but the glow only helps if the game screen
## maps its board cards to the same (src, col, idx) the finders emit. A board
## card's meta uses different keys per kind — a waste card carries its real array
## index, a pyramid card carries no column — so these are the cases that used to
## light up nothing at all.
func test_hint_highlighting() -> void:
	suite("hint highlighting")
	RunState.new_run()
	RunState.start_game("klondike", 5)

	var packed := load("res://scenes/screens/game_screen.tscn") as PackedScene
	var screen := packed.instantiate()
	add_child(screen)

	# A waste-source hint (src waste, col -1, idx -1) must light the waste card,
	# whose board meta carries its true stack position, not -1.
	screen._hint_slots = [{"src": "waste", "col": -1, "index": -1, "tsrc": "found", "tcol": 0}]
	check(screen._is_hinted({"kind": "waste", "index": 12}),
		"waste-source hint glows the waste card despite its real index")
	check(not screen._is_hinted({"kind": "tableau", "col": 3, "index": 2}),
		"an unrelated tableau card does not glow")

	# A tableau-source hint still matches on col and idx.
	screen._hint_slots = [{"src": "tab", "col": 2, "index": 4, "tsrc": "tab", "tcol": 5}]
	check(screen._is_hinted({"kind": "tableau", "col": 2, "index": 4}),
		"tableau-source hint glows the exact card")
	check(screen._is_hinted({"kind": "tableau", "col": 5, "index": 0}),
		"tableau target column glows")
	check(not screen._is_hinted({"kind": "tableau", "col": 2, "index": 3}),
		"a different card in the source column does not glow")

	# A pyramid card has no column in its meta, but the finders key it to col 0.
	screen._hint_slots = [{"src": "pycard", "col": 0, "index": 18}]
	check(screen._is_hinted({"kind": "pyramid", "index": 18}),
		"pyramid-source hint glows despite the missing column key")
	check(not screen._is_hinted({"kind": "pyramid", "index": 19}),
		"a different pyramid card does not glow")

	# A pyramid pair names a target index, so only that partner lights up — not
	# every pyramid card sharing column 0.
	screen._hint_slots = [{"src": "pycard", "col": 0, "index": 3, "tsrc": "pycard", "tcol": 0, "tindex": 9}]
	check(screen._is_hinted({"kind": "pyramid", "index": 3}), "pyramid pair source glows")
	check(screen._is_hinted({"kind": "pyramid", "index": 9}), "pyramid pair partner glows")
	check(not screen._is_hinted({"kind": "pyramid", "index": 5}),
		"an unrelated pyramid card is left dark")

	remove_child(screen)
	screen.queue_free()
	await get_tree().process_frame
	RunState.new_run()


## The two testing cheat codes and the floating score pop, all driven through the
## game screen. Keys are fed straight into _unhandled_key_input so the buffer
## matching is exercised, not just the effect helpers.
func test_cheat_codes() -> void:
	suite("cheat codes and score pop")
	SaveManager.erase_all()
	RunState.new_run()
	RunState.start_game("klondike", 5)

	var packed := load("res://scenes/screens/game_screen.tscn") as PackedScene
	var screen := packed.instantiate()
	add_child(screen)

	var press := func(letter: String) -> void:
		var ev := InputEventKey.new()
		ev.pressed = true
		ev.keycode = KEY_A + (letter.unicode_at(0) - "A".unicode_at(0))
		screen._unhandled_key_input(ev)

	# RJM fills every inventory slot with distinct items.
	RunState.inventory = [GameData.item_by_id("coffee")]
	press.call("R"); press.call("J"); press.call("M")
	check_eq(RunState.inventory.size(), GameData.INVENTORY_SLOTS,
		"RJM fills the inventory to capacity")
	var ids := {}
	for it in RunState.inventory:
		ids[it["id"]] = true
	check_eq(ids.size(), RunState.inventory.size(), "rerolled items are distinct")

	# Typing it again swaps in a fresh full set (still full, still valid items).
	press.call("R"); press.call("J"); press.call("M")
	check_eq(RunState.inventory.size(), GameData.INVENTORY_SLOTS, "a second RJM rerolls again")
	for it in RunState.inventory:
		check(not GameData.item_by_id(it["id"]).is_empty(), "rerolled item is a real shop item")

	# Noise before the code is ignored; only the trailing MJR matters.
	check(not RunState.win_overlay, "no win before the code is typed")
	press.call("X"); press.call("Q")
	press.call("M"); press.call("J"); press.call("R")
	check(RunState.win_overlay, "MJR clears the floor")
	check(screen._has_modal_overlay(), "MJR raises the floor-clear overlay")

	# A partial code does nothing.
	screen._clear_overlays()
	RunState.win_overlay = false
	press.call("M"); press.call("J")
	check(not RunState.win_overlay, "an incomplete MJ does not win")

	# The score pop appears on a scoring event and is a non-blocking overlay.
	# queue_free defers to frame end, so let the cleared panels actually leave
	# before asserting the pop is the only thing on the overlay layer.
	screen._clear_overlays()
	await get_tree().process_frame
	screen._spawn_score_float(20)
	check_eq(get_tree().get_nodes_in_group("score_float").size(), 1, "a score pop is spawned")
	check(not screen._has_modal_overlay(), "a score pop does not count as a modal")

	remove_child(screen)
	screen.queue_free()
	await get_tree().process_frame
	RunState.new_run()


## The inventory hover card and the usable-in-this-variant verdict behind it.
func test_item_tooltip() -> void:
	suite("inventory hover card")

	# usable_in tracks the variant guards inside activate().
	check(ItemEffects.usable_in("hint", "spider"), "hint works in every variant")
	check(ItemEffects.usable_in("extra-undos", "pyramid"), "undos work in every variant")
	check(not ItemEffects.usable_in("free-draw", "spider"), "free-draw is dead in spider")
	check(ItemEffects.usable_in("free-draw", "klondike"), "free-draw works in klondike")
	check(not ItemEffects.usable_in("extra-freecell", "klondike"), "5th cell is freecell-only")
	check(ItemEffects.usable_in("extra-freecell", "freecell"), "5th cell works in freecell")
	check(not ItemEffects.usable_in("ace-to-found", "spider"), "ace-to-foundation not in spider")
	check(not ItemEffects.usable_in("reveal-all", "freecell"), "nothing is face-down in freecell")
	check(ItemEffects.usable_in("reveal-all", "spider"), "reveal works in spider")

	# The verdict agrees with what activate() actually does for a guarded item.
	RunState.new_run()
	RunState.start_game("spider", 5)
	var refused := ItemEffects.activate(GameData.item_by_id("coffee"), 0)  # free-draw
	check_eq(refused["consumed"], ItemEffects.usable_in("free-draw", "spider"),
		"the tooltip verdict matches activate() in spider")

	# The hover card appears over a slot and clears on exit / rebuild.
	RunState.new_run()
	RunState.start_game("klondike", 5)
	RunState.inventory = [GameData.item_by_id("coffee")]
	var packed := load("res://scenes/screens/game_screen.tscn") as PackedScene
	var screen := packed.instantiate()
	add_child(screen)
	await get_tree().process_frame
	var slot: Control = screen._inventory_bar.get_child(0)
	screen._show_item_tooltip(GameData.item_by_id("coffee"), slot)
	await get_tree().process_frame
	check_eq(get_tree().get_nodes_in_group("item_tooltip").size(), 1, "hover card appears")
	check(not screen._has_modal_overlay(), "hover card is not a blocking modal")
	screen._hide_item_tooltip()
	await get_tree().process_frame
	check_eq(get_tree().get_nodes_in_group("item_tooltip").size(), 0, "hover card clears on exit")

	remove_child(screen)
	screen.queue_free()
	await get_tree().process_frame
	RunState.new_run()


## Moves the whole stock (face-up) into the waste, as if every card were drawn.
func _empty_stock_into_waste() -> void:
	var s := Cards.clone_state(RunState.gs)
	for c in s["stock"]:
		var cc: Dictionary = c.duplicate()
		cc["face_up"] = true
		s["waste"].append(cc)
	s["stock"] = []
	RunState.gs = s


## Spawns the game screen, clicks the on-board stock slot exactly as the board
## does (_on_slot_input), then tears the screen down. Mutates RunState.gs.
func _click_the_stock_slot() -> void:
	var packed := load("res://scenes/screens/game_screen.tscn") as PackedScene
	var screen := packed.instantiate()
	add_child(screen)
	await get_tree().process_frame
	var slot: Control = null
	for child in screen._board.get_children():
		if child.has_meta("slot") and String((child.get_meta("slot") as Dictionary).get("kind", "")) == "stock":
			slot = child
			break
	if slot != null:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = true
		screen._on_slot_input(ev, slot)
	remove_child(screen)
	screen.queue_free()
	await get_tree().process_frame


## Regression + coverage for every variant that recycles. The bug: once a stock
## ran out it became a "↻" slot whose click was routed as a move target, not a
## draw, so the waste could never be recycled. Verifies Klondike and Pyramid
## recycle (and respect their caps), and that TriPeaks — which has no recycle —
## is a clean no-op.
func test_stock_recycle_click() -> void:
	suite("stock recycle across variants")

	# ── Klondike (medium): an emptied stock recycles the waste back in ──
	RunState.new_run()
	RunState.start_game("klondike", 5)  # medium: unlimited recycles (999)
	_empty_stock_into_waste()
	var kl_waste: int = RunState.gs["waste"].size()
	check(kl_waste > 0, "klondike has a waste to recycle")
	await _click_the_stock_slot()
	check_eq(int(RunState.gs["stock"].size()), kl_waste, "klondike recycles the waste into the stock")
	check_eq(int(RunState.gs["waste"].size()), 0, "klondike waste is emptied by the recycle")

	# ── Klondike (hard): recycles exhausted → clicking does nothing ──
	RunState.new_run()
	RunState.start_game("klondike", 9)  # hard: only 3 recycles
	_empty_stock_into_waste()
	var spent := Cards.clone_state(RunState.gs)
	spent["draws_left"] = 0
	RunState.gs = spent
	var kl_spent_waste: int = RunState.gs["waste"].size()
	await _click_the_stock_slot()
	check_eq(int(RunState.gs["stock"].size()), 0, "klondike with no recycles left does not refill")
	check_eq(int(RunState.gs["waste"].size()), kl_spent_waste, "klondike waste untouched when spent")

	# ── Pyramid (medium): recycle keeps the top card, flips the rest to stock ──
	RunState.new_run()
	RunState.start_game("pyramid", 5)  # medium: 2 cycles
	_empty_stock_into_waste()
	var py := Cards.clone_state(RunState.gs)
	py["cycles"] = 0
	RunState.gs = py
	var py_waste: int = RunState.gs["waste"].size()
	check(py_waste >= 2, "pyramid has a waste to recycle")
	await _click_the_stock_slot()
	check_eq(int(RunState.gs["stock"].size()), py_waste - 1, "pyramid recycles all but the top card")
	check_eq(int(RunState.gs["waste"].size()), 1, "pyramid keeps the top card as the waste")
	check_eq(int(RunState.gs["cycles"]), 1, "pyramid counts the recycle")

	# ── Pyramid: at the cycle cap → clicking does nothing ──
	_empty_stock_into_waste()
	var capped := Cards.clone_state(RunState.gs)
	capped["cycles"] = int(capped["max_cycles"])
	RunState.gs = capped
	var py_capped_waste: int = RunState.gs["waste"].size()
	await _click_the_stock_slot()
	check_eq(int(RunState.gs["stock"].size()), 0, "pyramid at its cycle cap does not recycle")
	check_eq(int(RunState.gs["waste"].size()), py_capped_waste, "pyramid waste untouched at the cap")

	# ── TriPeaks: no recycle mechanic → an emptied stock click is a no-op ──
	RunState.new_run()
	RunState.start_game("tripeaks", 0)
	var tp := Cards.clone_state(RunState.gs)
	tp["stock"] = []
	RunState.gs = tp
	var tp_waste: int = RunState.gs["waste"].size()
	await _click_the_stock_slot()
	check_eq(int(RunState.gs["stock"].size()), 0, "tripeaks has no recycle: stock stays empty")
	check_eq(int(RunState.gs["waste"].size()), tp_waste, "tripeaks waste is unchanged")

	RunState.new_run()


## Regression: a card on a foundation must be playable back onto the tableau
## (and a free cell), as the web build allows. The bug: _begin_selection refused
## every "foundation" click and _take_cards had no foundation case, so a card
## sent to the foundation could never come back — soft-locking otherwise winnable
## Klondike deals.
func test_foundation_takeback() -> void:
	suite("foundation takeback")

	# ── Klondike: 5 of diamonds (red) off the foundation onto a 6 of clubs ──
	RunState.new_run()
	RunState.start_game("klondike", 4)
	var gs := Cards.clone_state(RunState.gs)
	gs["foundations"][2] = [
		Cards.make_card(2, 1, true), Cards.make_card(2, 2, true),
		Cards.make_card(2, 3, true), Cards.make_card(2, 4, true),
		Cards.make_card(2, 5, true)]
	gs["tableau"][0] = [Cards.make_card(3, 6, true)]  # 6 of clubs
	RunState.gs = gs

	var screen := (load("res://scenes/screens/game_screen.tscn") as PackedScene).instantiate()
	add_child(screen)
	await get_tree().process_frame
	screen._click_slot({"kind": "foundation", "col": 2})  # select the diamond pile
	screen._click_slot({"kind": "tableau", "col": 0})      # drop onto the 6 clubs
	check_eq(int(RunState.gs["foundations"][2].size()), 4,
		"klondike foundation card leaves the foundation")
	var kl_top: Dictionary = RunState.gs["tableau"][0][RunState.gs["tableau"][0].size() - 1]
	check(int(kl_top["rank"]) == 5 and int(kl_top["suit"]) == 2,
		"klondike foundation card lands on the tableau")
	remove_child(screen)
	screen.queue_free()
	await get_tree().process_frame

	# ── FreeCell: same takeback, onto a free cell this time ──
	RunState.new_run()
	RunState.start_game("freecell", 4)
	var fg := Cards.clone_state(RunState.gs)
	fg["foundations"][0] = [Cards.make_card(0, 1, true)]  # ace of spades
	for i in fg["freecells"].size():
		fg["freecells"][i] = null
	RunState.gs = fg
	var fscreen := (load("res://scenes/screens/game_screen.tscn") as PackedScene).instantiate()
	add_child(fscreen)
	await get_tree().process_frame
	fscreen._click_slot({"kind": "foundation", "col": 0})
	fscreen._click_slot({"kind": "freecell", "col": 0})
	check_eq(int(RunState.gs["foundations"][0].size()), 0,
		"freecell foundation card leaves the foundation")
	check(RunState.gs["freecells"][0] != null,
		"freecell foundation card lands in a free cell")
	remove_child(fscreen)
	fscreen.queue_free()
	await get_tree().process_frame

	RunState.new_run()


func test_item_effects() -> void:
	suite("item effects")
	SaveManager.erase_all()

	# ── Knotted Cord: +5 undos ──
	RunState.new_run()
	RunState.start_game("klondike", 5)
	var before := RunState.undos_remaining()
	var r := ItemEffects.activate(GameData.item_by_id("rubber-band"), 0)
	check(r["consumed"], "knotted cord is consumed")
	check_eq(RunState.undos_remaining(), before + 5, "knotted cord adds 5 undos")

	# ── Mortlake Brew: a free draw, and refused where it makes no sense ──
	RunState.start_game("klondike", 5)
	var stock_before: int = RunState.gs["stock"].size()
	r = ItemEffects.activate(GameData.item_by_id("coffee"), 0)
	check(r["consumed"], "brew is consumed in klondike")
	check_eq(RunState.gs["stock"].size(), stock_before - 3, "brew draws from stock")
	RunState.start_game("spider", 5)
	r = ItemEffects.activate(GameData.item_by_id("coffee"), 0)
	check(not r["consumed"], "brew is refused in spider")
	check(String(r["message"]) != "", "refusal explains itself")

	# ── Unlimited Klondike redeals stay unlimited after a pass ──
	# The counter used to read ∞, then 998 after the first recycle, because the
	# 999 sentinel was being counted down like a real allowance.
	var unl := Rules.init_klondike(5)
	unl["waste"] = unl["stock"].duplicate()
	unl["stock"] = []
	var after := Rules.klondike_draw(unl)
	check_eq(int(after["draws_left"]), 999, "a recycle does not spend an unlimited allowance")
	check(bool(Rules.stock_state(after)["infinite"]), "the counter still shows ∞ after a pass")
	var old_save := Rules.init_klondike(5)
	old_save["draws_left"] = 996  # a deal an earlier build had already counted down
	check(bool(Rules.stock_state(old_save)["infinite"]), "an already-counted-down save shows ∞ again")
	var hard_deal := Rules.init_klondike(9)
	hard_deal["waste"] = hard_deal["stock"].duplicate()
	hard_deal["stock"] = []
	check_eq(int(Rules.klondike_draw(hard_deal)["draws_left"]), 2, "a hard floor still spends its three redeals")
	check(not bool(Rules.stock_state(hard_deal)["infinite"]), "and shows a number, not ∞")

	# ── Sealing Wax: one more recycle ──
	RunState.start_game("klondike", 9)
	var draws: int = RunState.gs["draws_left"]
	r = ItemEffects.activate(GameData.item_by_id("tape"), 0)
	check(r["consumed"], "sealing wax is consumed")
	check_eq(int(RunState.gs["draws_left"]), draws + 1, "sealing wax adds a recycle")

	# ── Sealed Letter: waste back to stock, refused when the waste is empty ──
	RunState.start_game("klondike", 5)
	r = ItemEffects.activate(GameData.item_by_id("envelope"), 0)
	check(not r["consumed"], "sealed letter refused on an empty waste")
	RunState.gs = Rules.klondike_draw(RunState.gs)
	var wasted: int = RunState.gs["waste"].size()
	var left_in_stock: int = RunState.gs["stock"].size()
	r = ItemEffects.activate(GameData.item_by_id("envelope"), 0)
	check(r["consumed"], "sealed letter is consumed")
	check_eq(RunState.gs["waste"].size(), 0, "waste is emptied")
	# The web build assigned stock = waste, deleting whatever was left in the
	# stock. All 52 cards must still be accounted for after a recycle.
	check_eq(RunState.gs["stock"].size(), left_in_stock + wasted,
		"recycled waste is added to the stock, not swapped for it")
	var accounted: int = RunState.gs["stock"].size() + RunState.gs["waste"].size()
	for col in RunState.gs["tableau"]:
		accounted += col.size()
	for f in RunState.gs["foundations"]:
		accounted += f.size()
	check_eq(accounted, 52, "no cards are lost by the recycle")

	# ── Obsidian Mirror: reveals face-down cards and reports what to re-hide ──
	RunState.start_game("klondike", 5)
	var hidden_before := 0
	for col in RunState.gs["tableau"]:
		for c in col:
			if not c["face_up"]:
				hidden_before += 1
	check(hidden_before > 0, "klondike deals face-down cards")
	r = ItemEffects.activate(GameData.item_by_id("magnifier"), 0)
	check(r["consumed"], "mirror is consumed")
	var still_hidden := 0
	for col in RunState.gs["tableau"]:
		for c in col:
			if not c["face_up"]:
				still_hidden += 1
	check_eq(still_hidden, 0, "everything is revealed")
	check_eq((r["timed"]["hidden"] as Array).size(), hidden_before, "records what to re-hide")

	# ── Wax Seal Press: digs an ace out from anywhere on the board ──
	RunState.start_game("klondike", 5)
	# Wipe every zone of aces, then bury one under a card so only a deck-wide
	# search can reach it.
	for c in 7:
		RunState.gs["tableau"][c] = [Cards.make_card(0, 9, true)]
	RunState.gs["waste"] = []
	RunState.gs["stock"] = []
	RunState.gs["foundations"] = [[], [], [], []]
	RunState.gs["tableau"][3] = [Cards.make_card(Cards.Suit.CLUBS, 1, true),
		Cards.make_card(0, 9, true)]
	r = ItemEffects.activate(GameData.item_by_id("stapler"), 0)
	check(r["consumed"], "seal press digs out a buried ace")
	check_eq(RunState.gs["foundations"][Cards.Suit.CLUBS].size(), 1, "buried ace reaches its foundation")
	check_eq((RunState.gs["tableau"][3] as Array).size(), 1, "the card above it stays behind")

	# With no ace left anywhere it refuses.
	r = ItemEffects.activate(GameData.item_by_id("stapler"), 0)
	check(not r["consumed"], "seal press is not consumed without an ace")

	# An ace still face-down in the stock is found too.
	RunState.gs["stock"] = [Cards.make_card(Cards.Suit.HEARTS, 1, false)]
	r = ItemEffects.activate(GameData.item_by_id("stapler"), 0)
	check(r["consumed"], "seal press reaches an ace in the stock")
	check_eq(RunState.gs["foundations"][Cards.Suit.HEARTS].size(), 1, "stock ace reaches its foundation")

	# ── Philosopher's Sponge: rewinds up to 10 moves ──
	RunState.start_game("klondike", 5)
	for i in 12:
		RunState.push_undo()
		RunState.gs = Rules.klondike_draw(RunState.gs)
	var deep: int = RunState.undo_stack.size()
	r = ItemEffects.activate(GameData.item_by_id("eraser"), 0)
	check(r["consumed"], "sponge is consumed")
	check_eq(RunState.undo_stack.size(), deep - 10, "sponge pops 10 states")
	RunState.undo_stack = []
	r = ItemEffects.activate(GameData.item_by_id("eraser"), 0)
	check(not r["consumed"], "sponge refuses with nothing to undo")

	# ── Skeleton Key: a fifth cell, FreeCell only ──
	RunState.start_game("klondike", 5)
	r = ItemEffects.activate(GameData.item_by_id("spare-key"), 0)
	check(not r["consumed"], "skeleton key refused outside freecell")
	RunState.start_game("freecell", 5)
	check_eq(RunState.gs["freecells"].size(), 4, "freecell starts with 4 cells")
	r = ItemEffects.activate(GameData.item_by_id("spare-key"), 0)
	check(r["consumed"], "skeleton key is consumed in freecell")
	check_eq(RunState.gs["freecells"].size(), 5, "a fifth cell appears")
	r = ItemEffects.activate(GameData.item_by_id("spare-key"), 0)
	check(not r["consumed"], "a sixth cell is refused")

	# ── Alchemist's Cabinet ──
	RunState.start_game("spider", 5)
	RunState.toolbox_uses = 0
	RunState.toolbox_card = null
	r = ItemEffects.activate(GameData.item_by_id("toolbox"), 0)
	check(r["consumed"], "cabinet is consumed")
	check_eq(RunState.toolbox_uses, ItemEffects.TOOLBOX_USES, "cabinet grants 8 uses")
	r = ItemEffects.activate(GameData.item_by_id("toolbox"), 0)
	check(not r["consumed"], "a second cabinet is refused while one is active")

	# ── Scrying Glass / Astrolabe ──
	RunState.start_game("klondike", 5)
	RunState.gs["waste"] = [Cards.make_card(Cards.Suit.SPADES, 1, true)]
	r = ItemEffects.activate(GameData.item_by_id("sticky-note"), 0)
	check(r["consumed"], "scrying glass is consumed when a move exists")
	check_eq(String(r["timed"]["kind"]), "hints", "scrying glass returns hints")
	check_eq((r["timed"]["hints"] as Array).size(), 1, "scrying glass returns exactly one")
	r = ItemEffects.activate(GameData.item_by_id("calculator"), 0)
	check((r["timed"]["hints"] as Array).size() >= 1, "astrolabe returns all hints")

	# ── Quill of Ravens: peek at three ──
	RunState.start_game("klondike", 5)
	r = ItemEffects.activate(GameData.item_by_id("pencil"), 0)
	check(r["consumed"], "quill is consumed")
	check_eq((r["timed"]["cards"] as Array).size(), 3, "quill shows three cards")

	# ── Athame: arms a mode, then removes the clicked card ──
	RunState.start_game("klondike", 5)
	r = ItemEffects.activate(GameData.item_by_id("scissors"), 0)
	check(not r["consumed"], "athame is not consumed on arming")
	check_eq(String(r["mode"]["effect"]), "remove-card", "athame arms remove-card")
	var col0: int = RunState.gs["tableau"][0].size()
	var res := ItemEffects.resolve_mode(r["mode"], {"kind": "tableau", "col": 0, "index": 0})
	check(res["consumed"], "athame is consumed on a valid target")
	check_eq(RunState.gs["tableau"][0].size(), col0 - 1, "the card is gone")
	# A face-down target is rejected and the item survives.
	r = ItemEffects.activate(GameData.item_by_id("scissors"), 0)
	res = ItemEffects.resolve_mode(r["mode"], {"kind": "tableau", "col": 6, "index": 0})
	check(not res["consumed"], "athame refuses a face-down card")

	# ── Brass Compass: flips a face-down card ──
	RunState.start_game("klondike", 5)
	r = ItemEffects.activate(GameData.item_by_id("paperclip"), 0)
	check_eq(String(r["mode"]["effect"]), "flip-card", "compass arms flip-card")
	check(not RunState.gs["tableau"][6][0]["face_up"], "target starts face-down")
	res = ItemEffects.resolve_mode(r["mode"], {"kind": "tableau", "col": 6, "index": 0})
	check(res["consumed"], "compass is consumed")
	check(RunState.gs["tableau"][6][0]["face_up"], "the card is now face-up")
	r = ItemEffects.activate(GameData.item_by_id("paperclip"), 0)
	res = ItemEffects.resolve_mode(r["mode"], {"kind": "tableau", "col": 6, "index": 0})
	check(not res["consumed"], "compass refuses an already face-up card")

	# Brass Compass also reveals a covered pyramid card in TriPeaks.
	check(ItemEffects.usable_in("flip-card", "tripeaks"), "compass usable in tripeaks")
	RunState.start_game("tripeaks", 5)
	var covered := -1
	for i in RunState.gs["pyramid"].size():
		var pc = RunState.gs["pyramid"][i]
		if pc != null and not pc["face_up"]:
			covered = i
			break
	check(covered >= 0, "tripeaks has a covered card")
	r = ItemEffects.activate(GameData.item_by_id("paperclip"), 0)
	res = ItemEffects.resolve_mode(r["mode"], {"kind": "pyramid", "index": covered})
	check(res["consumed"], "compass flips a covered tripeaks card")
	check(RunState.gs["pyramid"][covered]["face_up"], "the pyramid card is now face-up")

	# ── Angelic Besom: sweeps a top card to an empty column ──
	RunState.start_game("spider", 5)
	r = ItemEffects.activate(GameData.item_by_id("broom"), 0)
	check(not r["consumed"], "besom refused with no empty column")
	RunState.gs["tableau"][3] = []
	r = ItemEffects.activate(GameData.item_by_id("broom"), 0)
	check_eq(String(r["mode"]["effect"]), "broom", "besom arms once a column is empty")
	var src_len: int = RunState.gs["tableau"][0].size()
	res = ItemEffects.resolve_mode(r["mode"], {"kind": "tableau", "col": 0})
	check(res["consumed"], "besom is consumed")
	check_eq(RunState.gs["tableau"][0].size(), src_len - 1, "source pile shrinks")
	check_eq(RunState.gs["tableau"][3].size(), 1, "the card lands in the empty column")

	# ── Hermetic Casket: pull a buried waste card to the top ──
	RunState.start_game("klondike", 5)
	r = ItemEffects.activate(GameData.item_by_id("briefcase"), 0)
	check(not r["consumed"], "casket refused on a short waste")
	for i in 3:
		RunState.gs = Rules.klondike_draw(RunState.gs)
	r = ItemEffects.activate(GameData.item_by_id("briefcase"), 0)
	check(not r["picker"].is_empty(), "casket opens a picker")
	var buried: Dictionary = RunState.gs["waste"][0]
	res = ItemEffects.resolve_picker(r["picker"], buried)
	check(res["consumed"], "casket is consumed on choosing")
	var new_top: Dictionary = RunState.gs["waste"][RunState.gs["waste"].size() - 1]
	check_eq(Cards.key(new_top), Cards.key(buried), "the chosen card is now on top")

	# ── Enochian Key: pull any card out of the stock ──
	RunState.start_game("klondike", 5)
	r = ItemEffects.activate(GameData.item_by_id("master-key"), 0)
	check(not r["picker"].is_empty(), "enochian key opens a picker")
	var wanted: Dictionary = RunState.gs["stock"][5]
	var stock_size: int = RunState.gs["stock"].size()
	res = ItemEffects.resolve_picker(r["picker"], wanted)
	check(res["consumed"], "enochian key is consumed")
	check_eq(RunState.gs["stock"].size(), stock_size - 1, "stock shrinks by one")
	check_eq(Cards.key(RunState.gs["waste"][RunState.gs["waste"].size() - 1]), Cards.key(wanted),
		"the chosen card is on the waste")

	# ── Queen's Patronage: auto-clears the floor via the win overlay ──
	# Like a real win, it raises the floor-clear overlay and holds; the clear and
	# the routing happen when the player descends (web skip-floor calls handleWin).
	RunState.new_run()
	RunState.start_game("klondike", 0)
	r = ItemEffects.activate(GameData.item_by_id("exec-chair"), 0)
	check(r["consumed"], "patronage is consumed")
	check(bool(r.get("win", false)), "patronage raises the floor-clear overlay")
	check(RunState.win_overlay, "patronage sets the win-overlay flag")
	check(not RunState.done.has(0), "the floor clears only when the player descends")
	RunState.next_floor()  # simulate the descend button
	check(RunState.done.has(0), "descending clears the floor")
	check_eq(RunState.screen, "map", "patronage returns to the tower after descending")

	# ── Vial of Quicksilver: retreat with no life lost ──
	RunState.new_run()
	RunState.start_game("klondike", 0)
	RunState.inventory = [GameData.item_by_id("extinguisher")]
	ItemEffects.activate(GameData.item_by_id("extinguisher"), 0)
	check_eq(RunState.lives, 3, "quicksilver costs no life")
	check_eq(RunState.inventory.size(), 0, "quicksilver is consumed")
	check_eq(RunState.screen, "map", "quicksilver returns to the map")

	# Every item in the shop is reachable by the dispatcher.
	RunState.new_run()
	RunState.start_game("klondike", 5)
	for item in GameData.SHOP_ITEMS:
		var out := ItemEffects.activate(item, 0)
		check(out.has("consumed") and out.has("message"), "%s returns a result" % item["id"])
		if item["effect"] in ["skip-floor", "no-life-abandon"]:
			RunState.new_run()
			RunState.start_game("klondike", 5)

	SaveManager.erase_all()


func test_narrative() -> void:
	suite("narrative and compendium")
	SaveManager.erase_all()

	# Content survived extraction intact.
	check_eq(Narrative.PATRONS.size(), 8, "eight patrons")
	check_eq(Narrative.LORE.size(), 1, "one lore entry")
	check_eq(Narrative.DEE_DIALOGUE.size(), 38, "intro has 38 beats")
	check_eq(Narrative.DEE_FINAL.size(), 7, "final interlude has 7 beats")
	check_eq(Narrative.DEE_CHECKIN_TOPICS.size(), 4, "checkin offers 4 topics")
	check_eq(Narrative.DEE_DIALOGUE3_TOPICS.size(), 3, "third transmission offers 3 topics")
	check_eq(Narrative.VICTORY_CHOICES.size(), Narrative.VICTORY_RESPONSES.size(),
		"every victory choice has a response")

	# Every entry has the fields the compendium reads.
	for p in Narrative.PATRONS:
		check(p.has("id") and String(p["id"]) != "", "patron has an id")
		check(p.has("name"), "patron %s has a name" % p.get("id", "?"))
		# A patron only glimpsed (the Russian voice) has no known era yet, and
		# stays off the timeline until he has one.
		if not bool(p.get("appears_when_revealed", false)):
			check(p.has("year"), "patron %s has a year" % p.get("id", "?"))

	# Image references point at files that exist.
	var checked := 0
	for entry in Narrative.PATRONS + Narrative.LORE:
		if entry.has("img"):
			check(ResourceLoader.exists(str(entry["img"])),
				"compendium image exists: %s" % entry["img"])
			checked += 1
	check(checked >= 3, "at least three compendium portraits are wired")

	for beat in Narrative.DEE_DIALOGUE:
		if beat.has("img"):
			check(ResourceLoader.exists(str(beat["img"])),
				"intro image exists: %s" % beat["img"])
		if beat.has("imgs"):
			for path in beat["imgs"]:
				check(ResourceLoader.exists(str(path)), "intro image exists: %s" % path)

	# HTML did not survive into the text.
	var html := 0
	for beat in Narrative.DEE_DIALOGUE:
		if str(beat.get("text", "")).contains("<"):
			html += 1
	check_eq(html, 0, "no HTML tags left in dialogue text")

	# Topics carry their beats.
	for topic in Narrative.DEE_CHECKIN_TOPICS:
		check(topic.has("question"), "topic has a question")
		check((topic.get("beats", []) as Array).size() > 0, "topic has beats")

	# No dialogue text is left as a bracketed array literal, and the dialogue
	# screen's array-safety helper joins any array-valued text into plain prose.
	var array_text := 0
	var all_beats: Array = Narrative.DEE_DIALOGUE.duplicate()
	all_beats.append_array(Narrative.DEE_CHECKIN_INTRO)
	all_beats.append_array(Narrative.DEE_DIALOGUE3_INTRO)
	all_beats.append_array(Narrative.DEE_FINAL)
	for topic in Narrative.DEE_CHECKIN_TOPICS + Narrative.DEE_DIALOGUE3_TOPICS:
		all_beats.append_array(topic.get("beats", []))
	for beat in all_beats:
		if beat.get("text", "") is Array:
			array_text += 1
	check_eq(array_text, 0, "no dialogue text is left as an array literal")

	var dlg: Control = load("res://scenes/screens/dialogue_screen.tscn").instantiate()
	add_child(dlg)
	check_eq(dlg._beat_text({"text": ["one", "two"]}), "one two",
		"array-valued beat text is joined to plain prose")
	check_eq(dlg._beat_text({"text": "plain"}), "plain", "string beat text is unchanged")
	dlg.queue_free()

	# The relocated "role" check-in topic carries the punster line as plain text.
	var role := {}
	for topic in Narrative.DEE_CHECKIN_TOPICS:
		if String(topic.get("id", "")) == "role":
			role = topic
	check(not role.is_empty(), "the 'role' check-in topic exists")

	# ── Interlude routing ──
	# Dee interrupts after floors 3, 6 and 9 (indices 2, 5, 8) on every run.
	# Match the screen names exactly: "dee-dialogue3" does not end in
	# "dialogue", and a suffix test silently skipped it.
	const DIALOGUE_SCREENS := ["dee-checkin-dialogue", "dee-dialogue3",
		"dee-final-dialogue", "victory-dialogue", "patron-dialogue"]
	RunState.new_run()
	var seen := {}
	for f in GameData.TOTAL_FLOORS:
		RunState.start_game("klondike", f)
		RunState.next_floor()
		if DIALOGUE_SCREENS.has(RunState.screen):
			seen[f] = RunState.screen
			# Dismissing the interlude continues to the shop.
			RunState.proceed_to_shop()
	check(seen.has(2), "an interlude fires after floor index 2")
	check(seen.has(5), "an interlude fires after floor index 5")
	check(seen.has(8), "an interlude fires after floor index 8")
	check_eq(String(seen.get(2, "")), "dee-checkin-dialogue", "floor 2 is the check-in")
	check_eq(String(seen.get(5, "")), "dee-dialogue3", "floor 5 is the third transmission")
	check_eq(String(seen.get(8, "")), "dee-final-dialogue", "floor 8 is the final word")

	# Second run: the interludes fire again — they are part of every descent, not
	# a one-time unlock. (The compendium unlocks and the dialogues' ✓ topic marks
	# persist separately, so replaying them costs nothing already seen.)
	RunState.new_run()
	var seen2 := {}
	for f in GameData.TOTAL_FLOORS - 1:
		RunState.start_game("klondike", f)
		RunState.next_floor()
		if DIALOGUE_SCREENS.has(RunState.screen):
			seen2[f] = RunState.screen
			RunState.proceed_to_shop()
	check(seen2.has(2) and seen2.has(5) and seen2.has(8),
		"interludes fire again on a later run")

	# ── Compendium economy ──
	SaveManager.erase_all()
	check(not SaveManager.has_seen("unlocked_connections", "johndee"),
		"connections start locked")
	SaveManager.add_banked_credits(400)
	check(not SaveManager.spend_banked_credits(500), "cannot buy a connection under-funded")
	SaveManager.add_banked_credits(200)
	check(SaveManager.spend_banked_credits(500), "can buy once funded")
	SaveManager.mark_seen("unlocked_connections", "johndee")
	check(SaveManager.has_seen("unlocked_connections", "johndee"), "connection unlock persists")
	check_eq(int(SaveManager.profile["banked_credits"]), 100, "credits are deducted")

	SaveManager.save_game()
	SaveManager.load_game()
	check(SaveManager.has_seen("unlocked_connections", "johndee"),
		"connection survives a reload")

	# The revealed patron shows her true name. (The reveal *chain* — John Dee's
	# connection revealing Mary — is covered in full by test_unlockables; here
	# the save already has that connection unlocked, so she is revealed.)
	var marie := {}
	for p in Narrative.PATRONS:
		if String(p["id"]) == "marie":
			marie = p
	check(marie.has("true_name"), "the other queen has a true name")
	check(SaveManager.is_patron_revealed("marie"),
		"Mary is revealed once John Dee's connection is unlocked")

	SaveManager.erase_all()


## The compendium's web-parity extras: the "new content" badge signature, the
## Timeline of Civilization, and John Dee's Recorded Transmissions.
func test_compendium_features() -> void:
	suite("compendium extras")
	SaveManager.erase_all()

	# ── Signature / badge (compendiumSignature/compendiumUnseenCount) ──
	var sig: Array = SaveManager.compendium_signature()
	check(sig.has("entry:johndee"), "John Dee is a visible entry in the signature")
	check(sig.has("entry:cult"), "the Cult lore is a visible entry")
	check(not sig.has("conn-ready:johndee"),
		"Dee's connection is not offered before the third transmission")
	check(SaveManager.compendium_unseen_count() > 0, "a fresh profile has unseen content")
	SaveManager.mark_compendium_seen()
	check_eq(SaveManager.compendium_unseen_count(), 0, "marking seen clears the badge")

	# Reaching Dee's third transmission opens his connection and re-badges.
	SaveManager.profile["dee_dialogue3_done"] = true
	check(SaveManager.compendium_signature().has("conn-ready:johndee"),
		"Dee's connection becomes ready after the third transmission")
	check(SaveManager.compendium_unseen_count() > 0, "the newly ready connection badges as new")

	# ── Screen renders the timeline and the transmissions ──
	SaveManager.erase_all()
	SaveManager.profile["dee_dialogue3_done"] = true
	SaveManager.profile["dee_final_done"] = true
	SaveManager.mark_seen("seen_dee_topics", String(Narrative.DEE_CHECKIN_TOPICS[0]["id"]))
	SaveManager.mark_seen("unlocked_connections", "johndee")  # reveals Mary; links the timeline

	RunState.set_screen("compendium")
	var screen: Control = load("res://scenes/screens/compendium_screen.tscn").instantiate()
	add_child(screen)
	var texts := ""
	for l in screen.find_children("*", "Label", true, false):
		texts += (l as Label).text + "\n"
	check(texts.contains("TIMELINE OF CIVILIZATION"), "the timeline heading renders")
	check(texts.contains("Recorded Transmissions"), "John Dee's transmissions render")
	check(texts.contains("The First Contact"), "the intro transmission subsection renders")
	check(texts.contains("The Final Threshold"), "the final-threshold subsection renders")
	check(texts.contains("Time Energy"), "the banked-credits strip renders")
	# A discovered checkin topic surfaces its question transcript.
	check(texts.contains(String(Narrative.DEE_CHECKIN_TOPICS[0]["question"])),
		"a reached check-in topic shows its question")
	# Opening the compendium clears the badge (mark_compendium_seen on _ready).
	check_eq(SaveManager.compendium_unseen_count(), 0, "opening the compendium clears the badge")
	screen.queue_free()

	# ── Mary Stuart's transmissions, like Dee's ──
	SaveManager.erase_all()
	SaveManager.mark_seen("unlocked_connections", "johndee")  # reveals Mary
	SaveManager.mark_compendium_seen()
	var marie_page := func() -> String:
		var s: Control = load("res://scenes/screens/compendium_screen.tscn").instantiate()
		add_child(s)
		for i in s._entries.size():
			if String(s._entries[i]["id"]) == "marie":
				s._selected = i
		s._refresh()
		var all := ""
		for l in s.find_children("*", "Label", true, false):
			var live := true
			var n: Node = l
			while n != null and n != s:
				live = live and not n.is_queued_for_deletion()
				n = n.get_parent()
			if live:
				all += (l as Label).text + "\n"
		s.free()
		return all
	var before: String = marie_page.call()
	check(before.contains("Recorded Transmissions"), "Mary's page has Recorded Transmissions")
	check(not before.contains(String(Narrative.MARIE_GREETING[0]["text"])),
		"her greeting is not logged before she has been chosen")

	# Choosing her on the picker files the greeting.
	RunState.set_screen("patron-select")
	var picker: Control = load("res://scenes/screens/patron_select_screen.tscn").instantiate()
	add_child(picker)
	picker._choose("marie")
	picker.free()
	check(bool(SaveManager.profile.get("marie_greeting_done", false)),
		"choosing Mary stamps her greeting")
	check(SaveManager.compendium_signature().has("dlg-marie_greeting_done"),
		"a newly logged transmission of hers badges the compendium")

	SaveManager.profile["marie_checkin_done"] = true
	SaveManager.profile["marie_dialogue3_done"] = true
	SaveManager.profile["marie_final_done"] = true
	SaveManager.mark_seen("seen_marie_topics", String(Narrative.MARIE_CHECKIN_TOPICS[0]["id"]))
	SaveManager.mark_seen("seen_marie3_topics", String(Narrative.MARIE_DIALOGUE3_TOPICS[0]["id"]))
	var after: String = marie_page.call()
	for pair in [["greeting", Narrative.MARIE_GREETING], ["check-in opening", Narrative.MARIE_CHECKIN_INTRO],
			["second-pause opening", Narrative.MARIE_DIALOGUE3_INTRO], ["final call", Narrative.MARIE_FINAL]]:
		check(after.contains("Mary: " + String(pair[1][0]["text"])),
			"her %s is logged, credited to Mary" % pair[0])
	check(after.contains("Elizabeth"), "the log carries her theory about Elizabeth")
	check(after.contains(String(Narrative.MARIE_CHECKIN_TOPICS[0]["question"])),
		"an asked check-in topic shows its question")
	check(after.contains(String(Narrative.MARIE_DIALOGUE3_TOPICS[0]["question"])),
		"an asked second-pause topic shows its question")
	check(not after.contains(String(Narrative.MARIE_CHECKIN_TOPICS[1]["question"])),
		"a topic never asked stays out of the log")
	check(after.contains("???: Алло?"), "the stranger's line is credited to ???")
	check(not after.contains("You have not yet reached"), "nothing stays locked once all four are reached")

	# The topic questions follow the language, like the lines under them.
	var lang_before := Locale.lang
	Locale.lang = "fr"
	var fr_page: String = marie_page.call()
	Locale.lang = lang_before
	check(fr_page.contains(String(Locale._FR.MAP[String(Narrative.MARIE_CHECKIN_TOPICS[0]["question"])])),
		"a topic question is shown in French")

	# ── The Cult's suspected members, and where the suspicion was voiced ──
	SaveManager.erase_all()
	var page_of := func(id: String) -> String:
		var s: Control = load("res://scenes/screens/compendium_screen.tscn").instantiate()
		add_child(s)
		for i in s._entries.size():
			if String(s._entries[i]["id"]) == id:
				s._selected = i
		s._refresh()
		var all := ""
		for l in s.find_children("*", "Label", true, false):
			var live := true
			var n: Node = l
			while n != null and n != s:
				live = live and not n.is_queued_for_deletion()
				n = n.get_parent()
			if live:
				all += (l as Label).text + "\n"
		s.free()
		return all
	var cult: String = page_of.call("cult")
	check(cult.contains("Suspected Members"), "the Cult's page lists suspected members")
	check(cult.contains("No member of the Cult has been named yet."), "none before any suspicion is heard")
	check(not cult.contains("Elizabeth"), "Elizabeth is not named before Mary voices it")
	check(not SaveManager.compendium_signature().has("suspect:elizabeth"), "no suspect badge yet")

	SaveManager.mark_seen("unlocked_connections", "johndee")  # reveals Mary
	SaveManager.profile["marie_dialogue3_done"] = true
	SaveManager.mark_seen("seen_marie3_topics", "occult")
	check(SaveManager.compendium_signature().has("suspect:elizabeth"),
		"a newly named suspect badges the compendium")
	cult = page_of.call("cult")
	check(cult.contains("•  Elizabeth I"), "Elizabeth I joins the list once Mary has named her")
	check(cult.contains("Mary Stuart believes her cousin would lead the Cult."), "with who suspects her")
	check(not cult.contains("No member of the Cult has been named yet."), "the empty line goes")
	check(cult.contains("Mary Stuart — More Than Halfway"), "the transmission is logged under the list")
	check(cult.contains("Mary: Do not mistake a delay for a pardon."), "from Mary announcing her theory")
	check(cult.contains("Mary: If the Cult already existed in my time"), "through the theory itself")
	check(not cult.contains("Halfway down, and still alive"), "but not the small talk before it")
	check(cult.contains("Why would Elizabeth turn to the occult?"), "an asked question about her is logged")
	check(not cult.contains("What will you do if Elizabeth is part of it?"), "an unasked one is not")
	check(cult.contains("The Digitization Strategy"), "the Cult's own sections are still there")

	SaveManager.erase_all()


## Loads and instantiates every scene in the project.
##
## This exists because a parse error in map_screen.gd shipped undetected: the
## headless boot only ever reaches the title screen, so no other UI script was
## compiled, and the logic tests never touch scenes. Adding a child runs _ready
## synchronously, so this catches both parse errors and crashes on entry.
func test_every_scene_loads() -> void:
	suite("every scene loads")

	# Screens that read RunState.screen to decide what to show need it set first.
	var scenes := [
		["res://scenes/app.tscn", ""],
		["res://scenes/card_view.tscn", ""],
		["res://scenes/tower_menu.tscn", ""],
		["res://scenes/screens/boot_splash.tscn", "boot"],
		["res://scenes/screens/title_screen.tscn", "title"],
		["res://scenes/screens/options_screen.tscn", "options"],
		["res://scenes/screens/credits_screen.tscn", "credits"],
		["res://scenes/screens/slot_screen.tscn", "slots"],
		["res://scenes/screens/highscores_screen.tscn", "highscores"],
		["res://scenes/screens/map_screen.tscn", "map"],
		["res://scenes/screens/game_screen.tscn", "game"],
		["res://scenes/screens/shop_screen.tscn", "shop"],
		["res://scenes/screens/end_screen.tscn", "gameover"],
		["res://scenes/screens/compendium_screen.tscn", "compendium"],
		["res://scenes/screens/stats_screen.tscn", "stats"],
		["res://scenes/screens/cardback_screen.tscn", "cardback-select"],
		["res://scenes/screens/patron_select_screen.tscn", "patron-select"],
		["res://scenes/screens/dialogue_screen.tscn", "patron-dialogue"],
	]

	# Give the screens a plausible run to render, so _ready does real work
	# rather than bailing out early.
	RunState.new_run()
	RunState.start_game("klondike", 0)
	RunState.shop_items = GameData.generate_shop_items([])
	RunState.shop_gold_breakdown = GameData.floor_gold_breakdown(60000, 500, 0, true)

	for entry in scenes:
		var path: String = entry[0]
		var screen: String = entry[1]

		check(ResourceLoader.exists(path), "scene exists: %s" % path)
		var packed := ResourceLoader.load(path) as PackedScene
		check(packed != null, "scene loads as PackedScene: %s" % path)
		if packed == null:
			continue

		if screen != "":
			RunState.screen = screen

		var instance := packed.instantiate()
		check(instance != null, "scene instantiates: %s" % path)
		if instance == null:
			continue

		# add_child runs _ready synchronously; a script error surfaces here.
		add_child(instance)
		check(instance.is_inside_tree(), "scene enters the tree: %s" % path)
		# A parse error leaves the node with no script rather than failing to
		# instantiate, which is exactly how map_screen.gd shipped broken.
		if screen != "" or path.ends_with("app.tscn"):
			check(instance.get_script() != null,
				"script compiled and attached: %s" % path)
		remove_child(instance)
		instance.queue_free()

	# Every screen the router can reach must have a scene registered.
	var app_script := load("res://scripts/ui/app.gd")
	check(app_script != null, "app.gd loads")

	SaveManager.erase_all()


## Verifies the unlock chain matches the web build exactly:
##   John Dee's connection (gated behind his third transmission, costs Time
##   Energy) reveals Mary, and Mary's reveal is the only thing that unlocks the
##   Mary's Cipher card back. In-development patrons cannot be bought.
func test_unlockables() -> void:
	suite("unlockables")
	SaveManager.erase_all()

	# Mirrors cardback_screen._is_unlocked and the web cardbackUnlocked.
	var cardback_unlocked := func(id: String) -> bool:
		for cb in GameData.CARDBACKS:
			if cb["id"] == id:
				if bool(cb.get("unlocked", false)):
					return true
				if cb.has("requires_reveal"):
					return SaveManager.is_patron_revealed(String(cb["requires_reveal"]))
				return false
		return false

	# The three free backs are always available; Mary's starts locked.
	check(cardback_unlocked.call("classic"), "classic back is always unlocked")
	check(cardback_unlocked.call("cult"), "cult back is always unlocked")
	check(cardback_unlocked.call("dee"), "dee back is always unlocked")
	check(not cardback_unlocked.call("marie"), "Mary's Cipher starts locked")
	check(not SaveManager.is_patron_revealed("marie"), "Mary starts unrevealed")

	# John Dee's connection is unavailable until his third transmission.
	check(not bool(SaveManager.profile.get("dee_dialogue3_done", false)),
		"third transmission not seen yet")

	# Reveal is derived from John Dee's connection, so before it is uncovered
	# Mary is not revealed even though the flag is checked directly.
	check(not SaveManager.has_seen("unlocked_connections", "johndee"),
		"John Dee's connection starts locked")

	# Not enough Time Energy: the connection cannot be uncovered.
	SaveManager.profile["dee_dialogue3_done"] = true
	SaveManager.add_banked_credits(400)
	check(not SaveManager.spend_banked_credits(500), "cannot afford the 500 connection")
	check(not SaveManager.is_patron_revealed("marie"), "Mary still hidden after a failed buy")

	# Uncover John Dee's connection: this is the sole trigger for Mary's reveal.
	SaveManager.add_banked_credits(200)  # now 600
	check(SaveManager.spend_banked_credits(500), "can afford the connection now")
	SaveManager.mark_seen("unlocked_connections", "johndee")

	check(SaveManager.is_patron_revealed("marie"),
		"uncovering John Dee's connection reveals Mary")
	check(cardback_unlocked.call("marie"),
		"Mary's reveal unlocks the Mary's Cipher card back")
	check_eq(int(SaveManager.profile["banked_credits"]), 100, "connection cost was deducted")

	# The link survives a save/reload, since it is derived from the stored
	# connection rather than a separate reveal flag.
	SaveManager.save_game()
	SaveManager.load_game()
	check(SaveManager.has_seen("unlocked_connections", "johndee"), "connection persists")
	check(SaveManager.is_patron_revealed("marie"), "Mary stays revealed after reload")
	check(cardback_unlocked.call("marie"), "Mary's Cipher stays unlocked after reload")

	# Mary is playable now, but she is not given away: the picker only offers her
	# once the player has uncovered John Dee's thread, which is what flips
	# is_patron_revealed("marie"). The pair below is the whole gate — unlocked
	# but unrevealed — so a regression that reveals her early, or that locks her
	# again, fails here.
	var marie := {}
	for entry in Narrative.PATRONS:
		if String(entry["id"]) == "marie":
			marie = entry
	check(bool(marie.get("unlocked", false)), "Mary is playable")
	check(not bool(marie.get("revealed", false)), "but not revealed from the start")
	check(not bool(marie.get("in_development", false)), "and no longer flagged in development")
	SaveManager.erase_all()
	check(not SaveManager.is_patron_revealed("marie"), "a fresh profile has not met her")
	SaveManager.mark_seen("unlocked_connections", "johndee")
	check(SaveManager.is_patron_revealed("marie"),
		"uncovering Dee's thread is what reveals her")
	check(marie.has("patron_unlock_cost"), "Mary carries a patron unlock cost in the data")

	# A fresh save with no John Dee connection keeps Mary locked regardless of
	# how much Time Energy is banked — there is no direct purchase.
	SaveManager.erase_all()
	SaveManager.add_banked_credits(5000)
	check(not SaveManager.is_patron_revealed("marie"),
		"Time Energy alone cannot reveal an in-development patron")
	check(not cardback_unlocked.call("marie"), "Mary's Cipher stays locked without the connection")

	SaveManager.erase_all()


## Steam achievements: each condition grants the right achievement, thresholds
## fire only when reached, refresh() is retroactive, and the Sacred Shuffle (whose
## in-game feature does not exist yet) is never auto-granted. Steam is absent in
## the test run, so grants only touch the in-memory session set.
func test_achievements() -> void:
	suite("achievements")
	SaveManager.erase_all()
	Achievements._granted.clear()

	# A fresh, empty profile grants nothing.
	Achievements.refresh()
	check(not Achievements.is_granted(Achievements.MEET_JOHN_DEE),
		"007 not granted on an empty profile")
	check(not Achievements.is_granted(Achievements.KLONDIKE_MASTER),
		"Klondike Master not granted at 0 wins")

	# The original 007 — meet John Dee.
	Achievements.on_meet_john_dee()
	check(Achievements.is_granted(Achievements.MEET_JOHN_DEE), "meeting John Dee grants 007")

	# Make yourself at home — change the card back away from the default.
	check(not Achievements.is_granted(Achievements.CHANGE_CARDBACK),
		"card back not granted while on the default")
	SaveManager.set_cardback("dee")
	Achievements.on_cardback_changed()
	check(Achievements.is_granted(Achievements.CHANGE_CARDBACK), "changing the card back grants it")

	# FreeCell thresholds: 10 then 25.
	for i in 10:
		SaveManager.record_game_result("freecell", true)
	Achievements.on_game_won()
	check(Achievements.is_granted(Achievements.FREECELL_MASTER),
		"10 FreeCell wins grants Freecell Master")
	check(not Achievements.is_granted(Achievements.PATIENCE), "Patience not reached at 10 wins")
	for i in 15:
		SaveManager.record_game_result("freecell", true)
	Achievements.on_game_won()
	check(Achievements.is_granted(Achievements.PATIENCE), "25 FreeCell wins grants Patience")

	# A 100-win master, and confirm it does not bleed into another variant.
	for i in 100:
		SaveManager.record_game_result("klondike", true)
	Achievements.on_game_won()
	check(Achievements.is_granted(Achievements.KLONDIKE_MASTER),
		"100 Klondike wins grants Klondike Master")
	check(not Achievements.is_granted(Achievements.SPIDER_MASTER),
		"Spider Master needs its own 100 wins")

	# Why Solitaire? and, since John Dee's thread reveals her, The other Queen.
	check(not Achievements.is_granted(Achievements.FIRST_CONNECTION), "no connection uncovered yet")
	SaveManager.profile["dee_dialogue3_done"] = true
	SaveManager.mark_seen("unlocked_connections", "johndee")
	Achievements.on_connection_unlocked()
	check(Achievements.is_granted(Achievements.FIRST_CONNECTION),
		"uncovering a connection grants Why Solitaire?")
	check(Achievements.is_granted(Achievements.REVEAL_MARY),
		"John Dee's connection reveals Mary → The other Queen")

	# The Sacred Shuffle feature is not in the game, so it never auto-unlocks.
	check(not Achievements.is_granted(Achievements.SACRED_SHUFFLE),
		"Sacred Shuffle is registered but never auto-granted")

	# Retroactive: clearing the session set and re-deriving from the stored profile
	# grants everything the saved progress earns (a returning player is covered).
	Achievements._granted.clear()
	Achievements.refresh()
	check(Achievements.is_granted(Achievements.KLONDIKE_MASTER), "master re-derived from stored wins")
	check(Achievements.is_granted(Achievements.CHANGE_CARDBACK), "card back re-derived from profile")
	check(Achievements.is_granted(Achievements.MEET_JOHN_DEE), "meeting re-derived from prior play")

	SaveManager.erase_all()
	Achievements._granted.clear()


## Lifetime run stats feed the Statistics screen: total/best score accrue on every
## run, best time only on won runs, and the per-variant tallies aggregate.
func test_lifetime_stats() -> void:
	suite("lifetime stats")
	SaveManager.erase_all()

	# A lost run: totals move, but best time stays unset (best time is won-only).
	SaveManager.record_run_end(false, 1200, 300.0, 0)
	check_eq(int(SaveManager.profile["runs_played"]), 1, "run counted")
	check_eq(int(SaveManager.profile["runs_won"]), 0, "loss is not a win")
	check_eq(int(SaveManager.profile["total_score"]), 1200, "total score accrues on a loss")
	check_eq(int(SaveManager.profile["best_score"]), 1200, "best score set from the loss")
	check_eq(float(SaveManager.profile["best_time"]), 0.0, "best time stays unset after a loss")

	# A won run: best time is set, best score climbs, total sums.
	SaveManager.record_run_end(true, 5000, 240.0, 0)
	check_eq(int(SaveManager.profile["runs_won"]), 1, "win counted")
	check_eq(int(SaveManager.profile["total_score"]), 6200, "total score sums across runs")
	check_eq(int(SaveManager.profile["best_score"]), 5000, "best score takes the higher run")
	check_eq(float(SaveManager.profile["best_time"]), 240.0, "best time set from the won run")

	# A faster won run lowers best time; a slower one does not.
	SaveManager.record_run_end(true, 3000, 180.0, 0)
	check_eq(float(SaveManager.profile["best_time"]), 180.0, "a faster won run lowers best time")
	SaveManager.record_run_end(true, 9999, 600.0, 0)
	check_eq(float(SaveManager.profile["best_time"]), 180.0, "a slower won run leaves best time")
	check_eq(int(SaveManager.profile["best_score"]), 9999, "best score still takes the highest")

	# Per-variant tallies aggregate into the Game Stats totals the screen sums.
	SaveManager.record_game_result("klondike", true)
	SaveManager.record_game_result("klondike", false)
	SaveManager.record_game_result("spider", true)
	var stats: Dictionary = SaveManager.profile["game_stats"]
	check_eq(int(stats["klondike"]["played"]), 2, "klondike played tally")
	check_eq(int(stats["klondike"]["won"]), 1, "klondike won tally")
	var games_played := 0
	var games_won := 0
	for t in stats:
		games_played += int(stats[t]["played"])
		games_won += int(stats[t]["won"])
	check_eq(games_played, 3, "aggregate games played sums variants")
	check_eq(games_won, 2, "aggregate games won sums variants")

	# Stats survive a save/reload.
	SaveManager.save_game()
	SaveManager.load_game()
	check_eq(int(SaveManager.profile["total_score"]), 19199, "totals persist across reload")
	check_eq(float(SaveManager.profile["best_time"]), 180.0, "best time persists across reload")

	SaveManager.erase_all()


## Localization: every non-English language has a translation map, the maps all
## carry exactly the same English keys (so one language cannot silently drift
## from another), lookups return the translation, and an unknown string falls
## back to the English source rather than breaking.
## Dialogs and the score ledger were English in every language: nothing on those
## two paths went through Locale. They are translated at the point of display now
## — Modal for every dialog in the game, _reason_text for every ledger row — so
## these check the display boundary itself, not just that the maps agree.
func test_dialog_and_ledger_localization() -> void:
	suite("dialog + ledger localization")
	var original := Locale.lang
	Locale.set_language("fr")

	# A dialog built the way the Abandon and Shuffle buttons build theirs.
	# confirm() returns nothing, so the dialog is read back out of the tree.
	Modal.confirm(self, "Shuffle",
		"Re-deal this floor with a fresh shuffle?\n\nYou will lose a life.",
		Callable(), "Shuffle", "Cancel")
	await get_tree().process_frame
	var dialog := ""
	for l in get_tree().root.find_children("*", "Label", true, false):
		dialog += (l as Label).text + "\n"
	for b in get_tree().root.find_children("*", "Button", true, false):
		dialog += (b as Button).text + "\n"
	check(not dialog.contains("You will lose a life."),
		"the dialog body is not left in English")
	check(dialog.contains(Locale.t("You will lose a life.")),
		"the dialog body is translated")
	check(dialog.contains(Locale.t("Cancel")), "dialog buttons are translated")
	for node in get_tree().root.get_children():
		if node is CanvasLayer and node.layer == 100:
			node.queue_free()
	await get_tree().process_frame

	# Ledger reasons, including the streak one that carries its own number and so
	# cannot be looked up whole.
	RunState.new_run()
	RunState.start_game("tripeaks", 4)
	var screen: Control = load("res://scenes/screens/game_screen.tscn").instantiate()
	add_child(screen)
	await get_tree().process_frame
	check_eq(screen._reason_text("streak x4"), Locale.tf("streak x%d", [4]),
		"a streak reason keeps its number through translation")
	check(screen._reason_text("streak x4").contains("4"), "and still shows it")
	for reason in ["floor cleared", "card points", "suit completed",
			"card to foundation", "pair matched", "king removed"]:
		check(screen._reason_text(reason) != reason,
			"the ledger translates '%s'" % reason)
	screen.queue_free()
	await get_tree().process_frame

	# Every language must carry the whole set, not just French.
	for code in Locale.LANGUAGES:
		if code == "en":
			continue
		Locale.set_language(code)
		for key in ["Abandon Floor", "You will lose a life.", "Floor total",
				"suit completed", "Stashed %s%s", "No undos left this floor!",
				"Save reset: %s", "Save file is not valid JSON", "Player %d"]:
			check(Locale.t(key) != key, "%s translates '%s'" % [code.to_upper(), key])

	# A slot created without a typed name falls back to a localised default.
	Locale.set_language("fr")
	SaveManager.erase_all()
	SaveManager.new_game(1, "")
	check_eq(SaveManager.player_name, Locale.tf("Player %d", [2]),
		"an unnamed slot takes its default name in the player's language")
	check(SaveManager.player_name != "Player 2", "and not the English source")
	SaveManager.erase_all()

	Locale.set_language(original)


## The patron's shop: gold earned on the board, spent during the floor.
##
## The calibration is the part worth pinning. Score is not comparable between
## variants — a cleared Klondike floor scores around 1200 and a cleared Pyramid
## around 160 — so the gold rate is keyed to progress events instead, one rate
## per variant, each chosen so clearing any floor pays about the same. Get that
## wrong and the tower develops a "correct" branch.
func test_patron_shop() -> void:
	suite("patron shop")

	# Progress events in a full clear of each variant. These are what the rates
	# in GOLD_PER_PROGRESS were divided into; if a variant's scoring changes,
	# this is the table that has to move with it.
	var events := {"klondike": 52, "freecell": 52, "spider": 8, "tripeaks": 28, "pyramid": 28}
	for type in events:
		var paid: int = GameData.gold_per_progress(type) * int(events[type])
		check(absi(paid - GameData.GOLD_PER_FLOOR) <= 8,
			"%s pays %d for a full clear, near the %d target" % [type, paid, GameData.GOLD_PER_FLOOR])

	# The invariant the whole in-floor shop rests on: a floor must be able to
	# fund a purchase out of its OWN play. This failed before the rebalance —
	# a floor paid 50 on the board and the cheapest item cost 60, so every
	# purchase was really financed by the previous floor's end bonuses and the
	# shop was a between-floors shop in disguise. A third of a floor's payout
	# is the bar: reaching the cheap tier should take a few progress events,
	# not a whole board.
	var cheapest := 1 << 30
	for item in GameData.SHOP_ITEMS:
		cheapest = mini(cheapest, int(item["price"]))
	check(cheapest * 3 <= GameData.GOLD_PER_FLOOR,
		"the cheapest item (%d) is inside a third of a floor's payout (%d)"
			% [cheapest, GameData.GOLD_PER_FLOOR])
	check(GameData.REROLL_COST < cheapest,
		"a reroll (%d) stays under the cheapest item (%d)"
			% [GameData.REROLL_COST, cheapest])

	# The board pays as it is cleared, at the rate of the variant in play.
	RunState.new_run()
	RunState.start_game("spider", 4)
	check_eq(RunState.gold, 0, "a run starts broke")
	check_eq(RunState.shop_items.size(), 3, "a floor opens with three offers")
	RunState.award_progress_gold()
	check_eq(RunState.gold, GameData.gold_per_progress("spider"), "progress pays at once")
	check_eq(RunState.board_gold, RunState.gold, "and is tallied for the clear screen")

	# Buying: the offer shrinks as the floor's three purchases are spent.
	RunState.gold = 5000
	var first: Dictionary = RunState.shop_items[0]
	check(RunState.shop_buy(first), "an affordable offer can be bought")
	check_eq(RunState.inventory.size(), 1, "it reaches the inventory")
	check_eq(RunState.gold, 5000 - int(first["price"]), "and is paid for")
	check_eq(RunState.shop_items.size(), 2, "two offers remain after the first buy")
	check(RunState.shop_buy(RunState.shop_items[0]), "a second buy is allowed")
	check_eq(RunState.shop_items.size(), 1, "one offer remains")
	check(RunState.shop_buy(RunState.shop_items[0]), "a third buy is allowed")
	check_eq(RunState.shop_buys_left(), 0, "the floor's purchases are spent")
	check(RunState.shop_items.is_empty(), "and the stall is bare")

	# A fresh floor reopens the stall.
	RunState.start_game("klondike", 5)
	check_eq(RunState.shop_buys_left(), GameData.SHOP_BUYS_PER_FLOOR, "a new floor restocks the purchases")
	check_eq(RunState.shop_items.size(), 3, "and the offers")

	# The two refusals, separately — the inventory is full at this point, so a
	# single check here would pass for whichever reason fired first and prove
	# nothing about the other.
	check_eq(RunState.inventory.size(), GameData.INVENTORY_SLOTS, "the inventory is full")
	RunState.gold = 5000
	check(not RunState.shop_buy(RunState.shop_items[0]), "a full inventory refuses a buy")
	check_eq(RunState.inventory.size(), GameData.INVENTORY_SLOTS, "and nothing is added")

	RunState.inventory = []
	RunState.start_game("klondike", 6)
	RunState.gold = 0
	check(not RunState.shop_buy(RunState.shop_items[0]), "an empty purse refuses a buy")
	check(RunState.inventory.is_empty(), "and still nothing is added")

	# Rerolling costs gold and leaves the purchase count alone.
	RunState.new_run()
	RunState.start_game("klondike", 4)
	RunState.gold = 500
	check(RunState.shop_reroll(), "a reroll is allowed")
	check_eq(RunState.gold, 500 - GameData.REROLL_COST, "and is paid for")
	check_eq(RunState.shop_buys_left(), GameData.SHOP_BUYS_PER_FLOOR, "a reroll is not a purchase")
	RunState.gold = GameData.REROLL_COST - 1
	check(not RunState.shop_reroll(), "a reroll below the fee is refused")

	# The reason rerolls are paid in gold and never in score: push_undo
	# snapshots `score` and undo_move restores it, so a score-priced reroll
	# would be handed back by the player's next undo. Gold is not snapshotted,
	# so a purchase cannot be rewound into a refund.
	RunState.new_run()
	RunState.start_game("klondike", 4)
	# Comfortably above the dearest item in the catalogue (1400): the offer is
	# drawn at random, and a purse that only covers the cheap tiers makes this
	# check pass or fail on the draw.
	RunState.gold = 5000
	RunState.push_undo()
	var before_gold := RunState.gold
	RunState.shop_buy(RunState.shop_items[0])
	var after_buy := RunState.gold
	check(after_buy < before_gold, "the purchase is charged")
	RunState.undo_move()
	check_eq(RunState.gold, after_buy, "undo does not refund a purchase")
	check_eq(RunState.inventory.size(), 1, "nor take the item back")

	SaveManager.erase_all()


## The interface scale. Everything is laid out in design units, so this is the
## one setting that makes text, chrome and cards larger together; a wrong value
## reaching the window would resize the whole game.
func test_ui_scale() -> void:
	suite("interface scale")
	SaveManager.erase_all()

	check_eq(SaveManager.ui_scale(), 1.0, "a fresh profile starts at 100%")
	check(SaveManager.default_profile().has("ui_scale"), "the scale is part of the profile")

	SaveManager.set_ui_scale(1.25)
	check_eq(SaveManager.ui_scale(), 1.25, "the chosen scale is kept")
	check_eq(get_window().content_scale_factor, 1.25, "and reaches the window")

	# A value from a hand-edited or future save must not be able to blow the
	# window up or collapse it.
	SaveManager.set_ui_scale(9.0)
	check_eq(SaveManager.ui_scale(), SaveManager.UI_SCALES[-1], "an oversized value is clamped")
	SaveManager.set_ui_scale(0.1)
	check_eq(SaveManager.ui_scale(), SaveManager.UI_SCALES[0], "an undersized value is clamped")

	SaveManager.profile["ui_scale"] = "nonsense"
	check_eq(SaveManager.ui_scale(), SaveManager.UI_SCALES[0], "a corrupt value falls back")

	# It survives a save/load round trip, which is the point of storing it.
	SaveManager.set_ui_scale(1.5)
	SaveManager.save_game()
	SaveManager.load_game()
	check_eq(SaveManager.ui_scale(), 1.5, "the scale survives a reload")

	SaveManager.set_ui_scale(1.0)
	SaveManager.erase_all()


## Shuffle and Abandon both cost a life, which is the whole reason they were easy
## to confuse in the code — Shuffle was routing through the abandon path and
## throwing the player back to the tower. They differ in everything else:
## Shuffle re-deals the floor the player is on and leaves them at the table;
## Abandon gives the floor up, returns to the tower, and re-rolls what is offered
## there.
func test_shuffle_vs_abandon() -> void:
	suite("shuffle vs abandon")

	RunState.new_run()
	RunState.start_game("spider", 4)
	var before: Dictionary = (RunState.choices[4] as Dictionary).duplicate()
	var board := JSON.stringify(RunState.gs)

	check(RunState.new_shuffle(), "a shuffle costs a life")
	check_eq(RunState.lives, 2, "one life spent")
	check_eq(RunState.screen, "game", "a shuffle keeps the player at the table")
	check_eq(RunState.gtype, "spider", "and on the same variant")
	check_eq(RunState.floor_index, 4, "and on the same floor")
	check(JSON.stringify(RunState.gs) != board, "the cards are re-dealt")
	check_eq(RunState.choices[4], before, "a shuffle does not re-roll the floor's offer")
	check_eq(RunState.moves, 0, "the move count restarts")
	check(RunState.undo_stack.is_empty(), "the undo history is dropped")

	# Abandon: out to the tower, with a fresh offer waiting there.
	RunState.new_run()
	RunState.start_game("spider", 4)
	check(RunState.abandon_floor(), "an abandon costs a life")
	check_eq(RunState.screen, "map", "an abandon returns to the tower")

	# The re-roll draws from the same generator as the original offer, so it can
	# legitimately come back identical; what matters is that it was re-rolled.
	# A floor offers two of the five variants, so an identical redraw is possible
	# but will not survive a dozen attempts.
	var rerolled := false
	for attempt in 12:
		RunState.new_run()
		RunState.start_game("spider", 4)
		var offer: Dictionary = (RunState.choices[4] as Dictionary).duplicate()
		RunState.abandon_floor()
		if RunState.choices[4] != offer:
			rerolled = true
			break
	check(rerolled, "an abandon re-rolls the floor\'s offered variants")


## The briefing opens itself the first time a profile meets a variant, and never
## again. This replaced the always-on rules strip, so getting it wrong means
## either a player never sees the rules or sees them on every single floor.
func test_first_briefing() -> void:
	suite("first-time briefing")
	SaveManager.erase_all()

	var packed := load("res://scenes/screens/game_screen.tscn") as PackedScene

	RunState.new_run()
	RunState.start_game("spider", 4)
	var first := packed.instantiate()
	add_child(first)
	await get_tree().process_frame
	check(first._patron_coach._sticky, "a first visit to Spider opens the briefing")
	check(SaveManager.has_seen("seen_variant_briefings", "spider"),
		"the visit is remembered on the profile")
	first.queue_free()

	# Same variant again: the player has had the rules, so the corner stays shut.
	RunState.start_game("spider", 5)
	var second := packed.instantiate()
	add_child(second)
	await get_tree().process_frame
	check(not second._patron_coach._sticky, "a second visit to Spider stays quiet")
	second.queue_free()

	# A different variant is a different first time.
	RunState.start_game("pyramid", 5)
	var other := packed.instantiate()
	add_child(other)
	await get_tree().process_frame
	check(other._patron_coach._sticky, "a first visit to Pyramid opens its own briefing")
	other.queue_free()

	# Muted: nothing opens, and the variant stays unseen so the briefing is still
	# waiting if the patron is switched back on.
	SaveManager.erase_all()
	SaveManager.profile["patron_coach_muted"] = true
	RunState.start_game("freecell", 4)
	var muted := packed.instantiate()
	add_child(muted)
	await get_tree().process_frame
	check(not muted._patron_coach._sticky, "a muted patron opens nothing")
	check(not SaveManager.has_seen("seen_variant_briefings", "freecell"),
		"and leaves the variant unseen, so muting does not burn the briefing")
	muted.queue_free()
	SaveManager.profile["patron_coach_muted"] = false
	await get_tree().process_frame


## The patron names the rule that refused a move, so a wrong line teaches a wrong
## rule. These check the two refusals that are easiest to get backwards, and that
## every line the corner can show exists in every language the picker offers —
## test_localization only proves the maps agree with EACH OTHER, not that a
## string the code actually asks for is in them.
func test_patron_coach() -> void:
	suite("patron coach")

	# Spider refuses a deal while any column is empty, and says so. The same
	# board with every column occupied has nothing to explain.
	var sp := Rules.init_spider(8)
	check_eq(Coach.deal(sp), "", "a dealable Spider board draws no comment")
	(sp["tableau"][3] as Array).clear()
	check(Coach.deal(sp).contains("empty"), "an empty column explains the blocked deal")
	sp["stock_groups"] = []
	check(Coach.deal(sp).contains("stock is spent"), "a spent stock says so, not 'empty column'")
	check_eq(Coach.deal(Rules.init_klondike(4)), "", "only Spider can refuse a deal")

	# FreeCell quotes the live supermove capacity: (free cells + 1) × 2^empties.
	var fc := Rules.init_freecell(4, false)
	var deep := -1
	for c in (fc["tableau"] as Array).size():
		if (fc["tableau"][c] as Array).size() > Rules.freecell_max_movable(fc):
			deep = c
			break
	check(deep >= 0, "a FreeCell column holds more than one move can carry")
	if deep >= 0:
		var line := Coach.pickup(fc, {"kind": "tableau", "col": deep, "index": 0})
		check(line.contains(str(Rules.freecell_max_movable(fc))),
			"the carry limit quotes the live capacity")

	var original := Locale.lang
	for code in Locale.LANGUAGES:
		Locale.set_language(code)
		for label in ["HOW TO PLAY", "MUTE", "MUTED"]:
			check(code == "en" or Locale.t(label) != label,
				"%s translates the corner button '%s'" % [code.to_upper(), label])
		for type in ["klondike", "spider", "freecell", "tripeaks", "pyramid"]:
			var brief := Coach.how_to_play(type)
			check(not brief.is_empty(), "%s has a How to play briefing" % type)
			check(code == "en" or Locale.t(brief) != brief,
				"%s translates the %s briefing" % [code.to_upper(), type])
	Locale.set_language(original)


func test_localization() -> void:
	suite("localization")

	var original := Locale.lang

	# English needs no map and must pass source text straight through.
	Locale.set_language("en")
	check_eq(Locale.t("NEW GAME"), "NEW GAME", "English returns the source unchanged")

	var maps := {"fr": Locale._FR.MAP, "pt": Locale._PT.MAP, "es": Locale._ES.MAP}

	# Every language offered in the picker (other than English) must have a map.
	for code in Locale.LANGUAGES:
		if code == "en":
			continue
		check(maps.has(code), "language '%s' has a translation map" % code)

	# Every map must agree key-for-key with the French reference. A key present in
	# one language but not another means a string was translated somewhere and
	# forgotten elsewhere — or, as happened once, a key was corrupted and silently
	# stopped matching its English source.
	var reference: Dictionary = maps["fr"]
	for code in maps:
		var other: Dictionary = maps[code]
		check_eq(other.size(), reference.size(),
			"%s holds the same number of keys as FR" % code.to_upper())
		var missing := 0
		for k in reference:
			if not other.has(k):
				missing += 1
				print("    missing in %s: %s" % [code.to_upper(), str(k).substr(0, 60)])
		check_eq(missing, 0, "every FR key exists in %s" % code.to_upper())
		var unknown := 0
		for k in other:
			if not reference.has(k):
				unknown += 1
				print("    unknown key in %s: %s" % [code.to_upper(), str(k).substr(0, 60)])
		check_eq(unknown, 0, "%s introduces no key that FR lacks" % code.to_upper())

	# Each language actually translates, and leaves unknown strings alone.
	Locale.set_language("fr")
	check_eq(Locale.t("NEW GAME"), "NOUVELLE PARTIE", "French translates a known key")
	check_eq(Locale.t("__not a real string__"), "__not a real string__",
		"French falls back to the source for an unknown key")

	Locale.set_language("pt")
	check_eq(Locale.t("NEW GAME"), "NOVO JOGO", "Portuguese translates a known key")
	check_eq(Locale.t("Time Patron"), "Patrono do Tempo", "Portuguese translates narrative terms")
	check_eq(Locale.t("__not a real string__"), "__not a real string__",
		"Portuguese falls back to the source for an unknown key")

	Locale.set_language("es")
	check_eq(Locale.t("NEW GAME"), "NUEVA PARTIDA", "Spanish translates a known key")
	check_eq(Locale.t("Time Patron"), "Mecenas del Tiempo", "Spanish translates narrative terms")
	check_eq(Locale.t("__not a real string__"), "__not a real string__",
		"Spanish falls back to the source for an unknown key")

	# Format strings keep their placeholders through translation. Set the language
	# explicitly here so the assertion does not depend on what ran above it.
	for code in ["fr", "pt", "es"]:
		Locale.set_language(code)
		check(Locale.t("Floor %d of %d").contains("%d"),
			"placeholders survive translation in %s" % code.to_upper())
	Locale.set_language("pt")
	check_eq(Locale.tf("Floor %d of %d", [3, 10]), "Andar 3 de 10", "tf() formats after translating")
	Locale.set_language("es")
	check_eq(Locale.tf("Floor %d of %d", [3, 10]), "Piso 3 de 10", "tf() formats in Spanish too")

	# Every line, reply and question in Mary Stuart's scenes has a translation in
	# each language. The stranger's Russian is the one line meant to stay as is.
	var marie_lines := []
	for scene in [Narrative.MARIE_GREETING, Narrative.MARIE_CHECKIN_INTRO,
			Narrative.MARIE_CHECKIN_TOPICS, Narrative.MARIE_DIALOGUE3_INTRO,
			Narrative.MARIE_DIALOGUE3_TOPICS, Narrative.MARIE_FINAL,
			Narrative.MARIE_VICTORY, Narrative.MARIE_DEFEAT]:
		_collect_dialogue_text(scene, marie_lines)
	check(marie_lines.size() > 100, "Mary's scenes yield their lines (%d)" % marie_lines.size())
	for code in maps:
		var untranslated := 0
		for line in marie_lines:
			if not (maps[code] as Dictionary).has(line):
				untranslated += 1
				print("    untranslated in %s: %s" % [code.to_upper(), String(line).substr(0, 60)])
		check_eq(untranslated, 0, "every line of Mary's scenes is translated in %s" % code.to_upper())

	# An unsupported code falls back to English rather than erroring.
	Locale.set_language("xx")
	check_eq(Locale.lang, "en", "an unknown language code falls back to English")

	# Restore without going through set_language(): it early-returns when the code
	# already matches, which would leave the *saved* language on a test value and
	# make the next run of the whole suite start in another language.
	Locale.lang = original
	SaveManager.profile["language"] = original
	SaveManager.mark_dirty()
	SaveManager.save_game()


## The draw-pile counter and the dead-end warning both read Rules.stock_state,
## so this pins what that helper reports for each variant — including the two
## sentinels for "unlimited", which are different numbers in different variants
## and were the reason the helper exists at all.
func test_stock_counter_and_stuck() -> void:
	suite("stock counter + dead ends")

	# Klondike counts redeals DOWN from 999. Easy and medium use 999 as the
	# "unlimited" sentinel; hard gets three.
	var easy := Rules.init_klondike(0)
	var e := Rules.stock_state(easy)
	check_eq(int(e["cards"]), 24, "a fresh Klondike stock holds 24 cards")
	check(bool(e["infinite"]), "redeals are unlimited on an easy floor")
	check(bool(e["shows_redeals"]), "Klondike shows a redeal count")
	check(bool(e["can_draw"]), "a full stock can be drawn")

	var hard := Rules.init_klondike(9)
	var h := Rules.stock_state(hard)
	check(not bool(h["infinite"]), "redeals are limited on a hard floor")
	check_eq(int(h["redeals"]), 3, "and there are three of them")

	# Pyramid counts cycles UP toward max_cycles, whose unlimited sentinel is a
	# different number again (9999).
	var pyr := Rules.init_pyramid(0)
	var py := Rules.stock_state(pyr)
	check_eq(int(py["cards"]), 23, "Pyramid deals 28 to the board and one to the waste")
	check(bool(py["infinite"]), "Pyramid redeals freely on an easy floor")
	check_eq(int(Rules.stock_state(Rules.init_pyramid(9))["redeals"]), 1,
		"a hard Pyramid floor allows one redeal")

	# TriPeaks never redeals, whatever its unused max_recycle key says.
	var tri := Rules.stock_state(Rules.init_tripeaks(0))
	check(not bool(tri["shows_redeals"]), "TriPeaks shows no redeal count")

	# Spider counts DEALS, not cards.
	var spi := Rules.stock_state(Rules.init_spider(0))
	check_eq(int(spi["cards"]), 5, "Spider has five deals left after the opening")

	# FreeCell has no stock at all, and must not be reported as stuck the moment
	# it has no hint — it has no draw to fall back on, so the guard that matters
	# is the win test and the hint finder, not the stock.
	var fc := Rules.stock_state(Rules.init_freecell(0))
	check_eq(int(fc["cards"]), 0, "FreeCell has no stock")
	check(not bool(fc["can_draw"]), "and nothing to draw")

	# A partial state is not a board. is_stuck must answer no rather than reach
	# into keys that are not there — the move loop calls it after every move.
	check(not Rules.is_stuck({}), "an empty state is not stuck")
	check(not Rules.is_stuck({"type": "klondike"}), "a stub state is not stuck")
	check(not Rules.is_board_complete({"type": "klondike"}), "a stub is not a board")
	check(Rules.is_board_complete(easy), "a real deal is a board")

	# A real dead end: a TriPeaks board with nothing playable and no stock left.
	var dead := Rules.init_tripeaks(0)
	dead["stock"] = []
	dead["waste"] = [Cards.make_card(0, 7, true)]
	# Strip the peaks down to one card that cannot pair with a 7 (needs 6 or 8).
	for i in 28:
		dead["pyramid"][i] = null
	dead["pyramid"][27] = Cards.make_card(1, 13, true)
	Rules.tripeaks_update_face_up(dead["pyramid"])
	check(Hints.find(dead, false).is_empty(), "the test board really has no move")
	check(Rules.is_stuck(dead), "no move and no draw is a dead end")
	check(not Coach.stuck(dead).is_empty(), "and the patron has something to say")

	# The dead-end line is the only place the game explains the two ways out, and
	# BOTH of them cost a life — new_shuffle calls _lose_life exactly as
	# abandon_floor does (pinned in "shuffle vs abandon" above). The first
	# version of this line said only Abandon charged one, which would have walked
	# players into a free-looking re-deal that quietly took a life. Every variant
	# has to say so, and each has its own sentence.
	var seen := {}
	for type in ["klondike", "spider", "freecell", "tripeaks", "pyramid"]:
		var line := Coach.stuck({"type": type})
		check(line.contains("cost a life"),
			"%s's dead-end line says both ways out cost a life" % type)
		check(line.contains("Shuffle") and line.contains("Abandon"),
			"%s's dead-end line names both buttons" % type)
		seen[line] = true
	check_eq(seen.size(), 4,
		"Pyramid, TriPeaks and Spider each get their own wording; Klondike and FreeCell share one")

	# The same board with one card back in the stock is not a dead end: the draw
	# is exactly what can rescue it.
	dead["stock"] = [Cards.make_card(2, 6, false)]
	check(Rules.is_stuck(dead) == false, "a drawable stock is not a dead end")

	# A won board is never "stuck", however few moves it has left.
	var won := Rules.init_tripeaks(0)
	for i in 28:
		won["pyramid"][i] = null
	check(Rules.is_won(won), "the board is won")
	check(not Rules.is_stuck(won), "a won board is not reported as a dead end")


## The map's second compendium badge. It answers "you can afford to uncover
## something", which is a different question from the unseen-content badge —
## a player who has read every locked thread would never be told about the
## first by the second.
func test_affordable_unlocks() -> void:
	suite("affordable unlocks badge")
	SaveManager.erase_all()

	# John Dee's thread is gated behind his third dialogue, so a fresh profile
	# cannot afford it no matter how rich it is.
	SaveManager.profile["banked_credits"] = 100000
	check_eq(SaveManager.affordable_unlocks_count(), 0,
		"a gated thread is not offered however much energy is banked")

	SaveManager.profile["dee_dialogue3_done"] = true
	check(SaveManager.affordable_unlocks_count() > 0,
		"once the gate opens a rich profile can afford a thread")

	SaveManager.profile["banked_credits"] = 0
	check_eq(SaveManager.affordable_unlocks_count(), 0, "a broke profile is offered none")

	# Exactly the price counts as affordable; a credit short does not.
	var cost := int(Narrative.PATRONS[0].get("connection_cost", 500))
	SaveManager.profile["banked_credits"] = cost - 1
	check_eq(SaveManager.affordable_unlocks_count(), 0, "one short of the price is not enough")
	SaveManager.profile["banked_credits"] = cost
	check_eq(SaveManager.affordable_unlocks_count(), 1, "exactly the price is enough")

	# An already-uncovered thread stops counting, or the badge would never clear.
	SaveManager.mark_seen("unlocked_connections", String(Narrative.PATRONS[0]["id"]))
	check_eq(SaveManager.affordable_unlocks_count(), 0,
		"an uncovered thread no longer counts")

	SaveManager.erase_all()


## Mary Stuart's nine items. Each effect is pinned on the variant it is sold
## for, plus the rule changes two of them make (Cloth of Estate, Fotheringhay
## Block) and the floor flags that must outlive an undo and a re-deal.
func test_mary_items() -> void:
	suite("mary stuart items")
	SaveManager.erase_all()
	var c := func(suit: int, rank: int, up := true) -> Dictionary:
		return Cards.make_card(suit, rank, up)

	# Every one of her nine effects is handled — none falls through to "does nothing".
	for id in GameData.PATRON_ITEMS["marie"]:
		var item := GameData.item_by_id(id)
		check(not item.is_empty(), "%s is in the catalogue" % id)

	# ── Nomenclator Disc: a rank picker, then the rank is marked for the floor ──
	RunState.new_run()
	RunState.start_game("pyramid", 3)
	var r := ItemEffects.activate(GameData.item_by_id("nomenclator"), 0)
	check(not r["consumed"], "disc waits for a choice")
	check(bool(r["picker"].get("ranks", false)), "disc opens a RANK picker")
	check_eq((r["picker"]["cards"] as Array).size(), 13, "the picker offers all thirteen ranks")
	var res := ItemEffects.resolve_picker(r["picker"], {"suit": 0, "rank": 7})
	check(res["consumed"], "disc is consumed once a rank is named")
	check((RunState.gs["marked_ranks"] as Array).has(7), "the 7s are marked")
	res = ItemEffects.resolve_picker(r["picker"], {"suit": 0, "rank": 7})
	check(not res["consumed"], "naming a rank twice wastes nothing")
	# The mark survives an undo of a later move and a re-deal of the floor.
	RunState.push_undo()
	RunState.gs = Rules.pyramid_draw(RunState.gs)
	RunState.undo_move()
	check((RunState.gs.get("marked_ranks", []) as Array).has(7), "the mark survives an undo")
	RunState.new_shuffle(true)
	check((RunState.gs.get("marked_ranks", []) as Array).has(7), "the mark survives a re-deal")
	RunState.start_game("pyramid", 4)
	check(not RunState.gs.has("marked_ranks"), "a new floor starts unmarked")

	# ── Chartley Ale Cask: draws the BOTTOM card of the stock ──
	RunState.start_game("klondike", 5)
	var bottom: Dictionary = RunState.gs["stock"][0]
	var stock_n: int = RunState.gs["stock"].size()
	r = ItemEffects.activate(GameData.item_by_id("ale-cask"), 0)
	check(r["consumed"], "ale cask is consumed in klondike")
	check_eq(RunState.gs["stock"].size(), stock_n - 1, "exactly one card leaves the stock")
	check_eq(Cards.key(RunState.gs["waste"].back()), Cards.key(bottom),
		"klondike: the bottom card is now on the waste")
	RunState.start_game("tripeaks", 5)
	bottom = RunState.gs["stock"].back()  # TriPeaks draws from the front
	r = ItemEffects.activate(GameData.item_by_id("ale-cask"), 0)
	check_eq(Cards.key(RunState.gs["waste"].back()), Cards.key(bottom),
		"tripeaks: the bottom card is now on the waste")
	RunState.start_game("spider", 5)
	r = ItemEffects.activate(GameData.item_by_id("ale-cask"), 0)
	check(not r["consumed"], "ale cask is refused in spider")
	check(not ItemEffects.usable_in("draw-bottom", "freecell"), "and not offered in freecell")

	# ── Walsingham's Ledger: the stock stays open for the floor ──
	RunState.start_game("tripeaks", 5)
	r = ItemEffects.activate(GameData.item_by_id("ledger"), 0)
	check(r["consumed"], "ledger is consumed")
	check(bool(RunState.gs.get("ledger", false)), "the ledger flag is set")
	r = ItemEffects.activate(GameData.item_by_id("ledger"), 0)
	check(not r["consumed"], "a second ledger on the same floor is refused")
	RunState.start_game("freecell", 5)
	r = ItemEffects.activate(GameData.item_by_id("ledger"), 0)
	check(not r["consumed"], "ledger is refused where there is no stock")

	# ── Rizzio's Dagger reuses the Athame's remove-card ──
	check_eq(String(GameData.item_by_id("dagger")["effect"]), "remove-card",
		"the dagger shares the athame's effect")
	RunState.start_game("pyramid", 5)
	r = ItemEffects.activate(GameData.item_by_id("dagger"), 0)
	res = ItemEffects.resolve_mode(r["mode"], {"kind": "pyramid", "index": 27})
	check(res["consumed"], "the dagger removes a pyramid card")
	check(RunState.gs["pyramid"][27] == null, "the slot is empty")

	# ── Laundress's Cloak: two clicks, two cards trade places ──
	RunState.start_game("freecell", 5)
	var a: Dictionary = RunState.gs["tableau"][0].back()
	var b: Dictionary = RunState.gs["tableau"][5][2]  # mid-pile: "wherever they lie"
	r = ItemEffects.activate(GameData.item_by_id("cloak"), 0)
	check_eq(String(r["mode"]["effect"]), "swap-cards", "cloak arms swap-cards")
	var first := {"kind": "tableau", "col": 0, "index": RunState.gs["tableau"][0].size() - 1}
	res = ItemEffects.resolve_mode(r["mode"], first)
	check(not res["consumed"], "the first click does not spend the cloak")
	check(res["mode"].has("first"), "the first click re-arms the mode with its card")
	var again := ItemEffects.resolve_mode(res["mode"], first)
	check(not again["consumed"], "clicking the same card twice is refused")
	res = ItemEffects.resolve_mode(res["mode"], {"kind": "tableau", "col": 5, "index": 2})
	check(res["consumed"], "the second click spends the cloak")
	check_eq(Cards.key(RunState.gs["tableau"][0].back()), Cards.key(b), "B now sits where A was")
	check_eq(Cards.key(RunState.gs["tableau"][5][2]), Cards.key(a), "A now sits where B was")
	RunState.start_game("klondike", 5)
	r = ItemEffects.activate(GameData.item_by_id("cloak"), 0)
	res = ItemEffects.resolve_mode(r["mode"], {"kind": "tableau", "col": 6, "index": 0})
	check(not res["consumed"] and not res["mode"].has("first"),
		"a face-down card cannot be picked")
	res = ItemEffects.resolve_mode(r["mode"], {"kind": "foundation", "col": 0})
	check(not res["consumed"], "a foundation cannot be picked")

	# ── The Black Pearls: every Queen comes to hand ──
	RunState.start_game("klondike", 5)
	var gs := Cards.clone_state(RunState.gs)
	gs["tableau"] = [[c.call(0, 12, false), c.call(1, 5)], [c.call(1, 12, false), c.call(0, 9, false), c.call(3, 2)],
		[], [], [], [], []]
	gs["stock"] = [c.call(2, 12, false), c.call(2, 3, false)]
	gs["waste"] = [c.call(3, 12)]
	gs["foundations"] = [[], [], [], []]
	RunState.gs = gs
	r = ItemEffects.activate(GameData.item_by_id("pearls"), 0)
	check(r["consumed"], "pearls are consumed")
	var queens := 0
	for w in RunState.gs["waste"]:
		if int(w["rank"]) == 12:
			queens += 1
			check(bool(w["face_up"]), "a gathered Queen is face-up")
	check_eq(queens, 4, "all four Queens are on the waste")
	check_eq(int(RunState.gs["waste"].back()["rank"]), 12, "and one is playable on top")
	check_eq(RunState.gs["tableau"][1].size(), 2, "the buried Queen left its pile")
	r = ItemEffects.activate(GameData.item_by_id("pearls"), 0)
	check(not r["consumed"], "with no Queen left to gather, nothing is spent")
	# FreeCell: into the free cells, the most deeply buried first.
	RunState.start_game("freecell", 5)
	gs = Cards.clone_state(RunState.gs)
	gs["freecells"] = [c.call(0, 2), c.call(0, 3), null, null]
	gs["tableau"] = [[c.call(0, 12), c.call(1, 4), c.call(1, 5), c.call(1, 6)],
		[c.call(1, 12)], [c.call(2, 12), c.call(2, 4)], [c.call(3, 12)], [], [], [], []]
	RunState.gs = gs
	r = ItemEffects.activate(GameData.item_by_id("pearls"), 0)
	check(r["consumed"], "pearls work in freecell")
	check_eq(int(RunState.gs["freecells"][2]["rank"]), 12, "a Queen fills the first empty cell")
	check_eq(Cards.key(RunState.gs["freecells"][2]), Cards.key(c.call(0, 12)),
		"the most deeply buried Queen is taken first")
	check_eq(Cards.key(RunState.gs["freecells"][3]), Cards.key(c.call(2, 12)),
		"then the next most buried")
	RunState.gs["freecells"] = [c.call(0, 2), c.call(0, 3), c.call(0, 4), c.call(0, 5)]
	r = ItemEffects.activate(GameData.item_by_id("pearls"), 0)
	check(not r["consumed"], "pearls refused when every cell is full")

	# ── Fotheringhay Block: a rank leaves the floor; nothing is stranded ──
	check(not ItemEffects.usable_in("purge-rank", "klondike"), "the block is not sold for klondike")
	check(ItemEffects.usable_in("purge-rank", "tripeaks"), "the block works in tripeaks")
	RunState.start_game("pyramid", 5)
	r = ItemEffects.activate(GameData.item_by_id("block"), 0)
	check(bool(r["picker"].get("ranks", false)), "block opens a rank picker")
	res = ItemEffects.resolve_picker(r["picker"], {"suit": 0, "rank": 7})
	check(res["consumed"], "block is consumed")
	var sevens := 0
	for p in RunState.gs["pyramid"]:
		if p != null and int(p["rank"]) == 7:
			sevens += 1
	for z in ["stock", "waste"]:
		for p in RunState.gs[z]:
			if int(p["rank"]) == 7:
				sevens += 1
	check_eq(sevens, 0, "no 7 is left anywhere on the floor")
	check(Rules.pyramid_clears_alone(c.call(0, 6), RunState.gs), "the orphaned 6s now clear alone")
	check(not Rules.pyramid_clears_alone(c.call(0, 5), RunState.gs), "other ranks still need a pair")
	res = ItemEffects.resolve_picker(r["picker"], {"suit": 0, "rank": 7})
	check(not res["consumed"], "purging a rank already gone is refused")
	RunState.undo_move()
	check(not RunState.gs.has("lone_ranks"), "an undo brings the 7s back and un-orphans the 6s")
	# TriPeaks: the purged rank drops out of the ring.
	check(Rules.tripeaks_can_play(c.call(0, 6), c.call(1, 8), false, [7]), "6 plays on 8 once the 7s are gone")
	check(not Rules.tripeaks_can_play(c.call(0, 6), c.call(1, 8)), "but not otherwise")
	check(Rules.tripeaks_can_play(c.call(0, 1), c.call(1, 13)), "A and K still wrap")
	check(Rules.tripeaks_can_play(c.call(0, 1), c.call(1, 12), false, [13]), "and A reaches Q past a purged K")

	# ── Lochleven Deed: a re-deal that costs no life ──
	RunState.new_run()
	RunState.start_game("klondike", 5)
	RunState.gold = 400
	var lives := RunState.lives
	var old_key := Cards.key(RunState.gs["tableau"][6].back())
	RunState.push_undo()
	r = ItemEffects.activate(GameData.item_by_id("deed"), 0)
	check(r["consumed"], "the deed is consumed")
	check_eq(RunState.lives, lives, "no life is spent")
	check_eq(RunState.gold, 400, "gold is kept")
	check_eq(RunState.screen, "game", "the player stays at the table")
	check(RunState.undo_stack.is_empty(), "the old deal cannot be undone back into")
	check_eq(RunState.gs["stock"].size(), 24, "the floor is dealt from scratch")
	check(old_key != "" , "re-deal ran")

	# ── Cloth of Estate: a Queen plays on anything ──
	var q: Dictionary = c.call(1, 12)
	var five: Array = [c.call(1, 5)]
	check(not Rules.klondike_can_tableau([q], five), "normally a Queen cannot go on a 5")
	check(Rules.klondike_can_tableau([q], five, true), "under the Cloth it can")
	check(Rules.freecell_can_tableau(q, five, true), "freecell too")
	check(Rules.spider_can_drop([q], five, true), "spider too")
	check(Rules.tripeaks_can_play(q, c.call(0, 3), true), "tripeaks: a Queen plays on a 3")
	check(not Rules.klondike_can_tableau([c.call(0, 4)], [q], true), "only the Queen is freed")
	RunState.start_game("pyramid", 5)
	r = ItemEffects.activate(GameData.item_by_id("estate"), 0)
	check(r["consumed"], "the cloth is consumed")
	check(Rules.pyramid_clears_alone(q, RunState.gs), "pyramid: a Queen clears alone")
	r = ItemEffects.activate(GameData.item_by_id("estate"), 0)
	check(not r["consumed"], "a second cloth on the same floor is refused")
	RunState.start_game("klondike", 5)
	gs = Cards.clone_state(RunState.gs)
	gs["queens_wild"] = true
	gs["waste"] = [q]
	gs["tableau"][0] = [c.call(1, 5)]
	RunState.gs = gs
	var found := Hints.klondike(RunState.gs, true)
	var wild_hint := false
	for h in found:
		if String(h["src"]) == "waste" and String(h["tsrc"]) == "tab" and int(h["tcol"]) == 0:
			wild_hint = true
	check(wild_hint, "the hint finder sees the Queen's wild move")

	RunState.new_run()
	SaveManager.erase_all()


## The board-side wiring: the Cloak's two clicks through the real screen, the
## marked-rank ring and the Ledger strip.
func test_mary_items_on_board() -> void:
	suite("mary stuart items on the board")
	RunState.new_run()
	RunState.start_game("freecell", 5)
	RunState.inventory = [GameData.item_by_id("cloak")]
	var screen := (load("res://scenes/screens/game_screen.tscn") as PackedScene).instantiate()
	add_child(screen)
	await get_tree().process_frame
	var a: Dictionary = RunState.gs["tableau"][0].back()
	var b: Dictionary = RunState.gs["tableau"][1].back()
	screen._on_item_pressed(0)
	screen._click_slot({"kind": "tableau", "col": 0, "index": RunState.gs["tableau"][0].size() - 1})
	check_eq(RunState.inventory.size(), 1, "the cloak is held after the first click")
	check(screen._item_mode.has("first"), "the board remembers the first card")
	screen._click_slot({"kind": "tableau", "col": 1, "index": RunState.gs["tableau"][1].size() - 1})
	check_eq(RunState.inventory.size(), 0, "the cloak is spent after the second")
	check_eq(Cards.key(RunState.gs["tableau"][0].back()), Cards.key(b), "the swap happened")
	check(screen._item_mode.is_empty(), "the mode is disarmed")

	# Marked rank: every face-up card of that rank carries the ring.
	var gs := Cards.clone_state(RunState.gs)
	gs["marked_ranks"] = [int(a["rank"])]
	RunState.gs = gs
	screen._rebuild()
	var rings := 0
	var expected := 0
	for view in screen._board.get_children():
		if view.has_meta("card_ref"):
			var card: Dictionary = view.get_meta("card_ref")
			if int(card["rank"]) == int(a["rank"]) and bool(card["face_up"]):
				expected += 1
				if view.marked:
					rings += 1
			elif view.marked:
				rings += 100
	check(expected > 0 and rings == expected, "exactly the marked rank's cards are ringed")
	remove_child(screen)
	screen.queue_free()
	await get_tree().process_frame

	# A card or rank picker closes once a choice is made. It used to stay open
	# and live (its buttons captured a null layer), so a second click replayed
	# the item and removed another one from the inventory.
	RunState.start_game("klondike", 5)
	RunState.inventory = [GameData.item_by_id("nomenclator"), GameData.item_by_id("cloak")]
	screen = (load("res://scenes/screens/game_screen.tscn") as PackedScene).instantiate()
	add_child(screen)
	await get_tree().process_frame
	var before_layers := []
	for c in get_tree().root.get_children():
		if c is CanvasLayer:
			before_layers.append(c)
	screen._on_item_pressed(0)
	var picker_layer: CanvasLayer = null
	for c in get_tree().root.get_children():
		if c is CanvasLayer and not before_layers.has(c):
			picker_layer = c
	check(picker_layer != null, "the disc opens its rank picker")
	var q_button: Button = null
	for btn in picker_layer.find_children("*", "Button", true, false):
		if (btn as Button).text == "Q":
			q_button = btn
	q_button.pressed.emit()
	await get_tree().process_frame
	check(not is_instance_valid(picker_layer), "choosing a rank closes the picker")
	check_eq(RunState.inventory.size(), 1, "and spends only the disc")
	check_eq(String(RunState.inventory[0]["id"]), "cloak", "the other item is untouched")
	remove_child(screen)
	screen.queue_free()
	await get_tree().process_frame

	# Item icons are emoji: every game font names the system emoji font as a
	# fallback, so they render instead of showing as hex-code boxes.
	for key in ["pixel", "body", "display", "dos"]:
		var font_file: FontFile = UITheme.font(key)
		var has_emoji := false
		for fb in font_file.fallbacks:
			if fb is SystemFont and Array((fb as SystemFont).font_names).has("Segoe UI Emoji"):
				has_emoji = true
		check(has_emoji, "the %s font falls back to the system emoji font" % key)
	var fallback_count := UITheme.font("pixel").fallbacks.size()
	UITheme.font("pixel")
	check_eq(UITheme.font("pixel").fallbacks.size(), fallback_count,
		"asking again adds no second fallback")

	# The stall wears the Compendium's look, and hovering an offer shows the same
	# item card as an inventory slot, price included.
	RunState.start_game("klondike", 5)
	RunState.patron = "marie"
	RunState.gold = 300
	RunState.shop_items = [GameData.item_by_id("cloak")]
	screen = (load("res://scenes/screens/game_screen.tscn") as PackedScene).instantiate()
	add_child(screen)
	await get_tree().process_frame
	var offer: Button = null
	for btn in screen.find_children("*", "Button", true, false):
		if (btn as Button).text.contains("Laundress"):
			offer = btn
	check(offer != null, "the stall offers the cloak")
	check((offer.get_theme_stylebox("normal") as StyleBoxFlat) != null, "offers are drawn in the stall's own style")
	offer.mouse_entered.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	var cards := get_tree().get_nodes_in_group("item_tooltip")
	check_eq(cards.size(), 1, "hovering an offer shows its item card")
	if cards.size() == 1:
		var texts := []
		for l in (cards[0] as Node).find_children("*", "Label", true, false):
			texts.append((l as Label).text)
		check(texts.has("Laundress's Cloak"), "the card names the item")
		check(texts.has("⏳ 135"), "and shows its price")
	offer.mouse_exited.emit()
	await get_tree().process_frame
	check_eq(get_tree().get_nodes_in_group("item_tooltip").filter(
		func(n): return not n.is_queued_for_deletion()).size(), 0, "leaving the offer hides the card")
	remove_child(screen)
	screen.queue_free()
	await get_tree().process_frame

	# Every shop item has its pixel-art icon, and the stall, the inventory and
	# the item card show it instead of the emoji.
	var missing_icons := []
	for shop_item in GameData.SHOP_ITEMS:
		var icon_tex := AssetPaths.item_icon(String(shop_item["id"]))
		if icon_tex == null or icon_tex.get_width() != 32:
			missing_icons.append(shop_item["id"])
	check_eq(missing_icons, [], "every shop item has a 32x32 icon")
	check(AssetPaths.item_icon("no-such-item") == null, "an unknown item has no icon")
	RunState.start_game("klondike", 5)
	RunState.patron = "marie"
	RunState.gold = 300
	RunState.inventory = [GameData.item_by_id("pearls")]
	RunState.shop_items = [GameData.item_by_id("cloak")]
	screen = (load("res://scenes/screens/game_screen.tscn") as PackedScene).instantiate()
	add_child(screen)
	await get_tree().process_frame
	var icon_offer: Button = null
	for btn in screen.find_children("*", "Button", true, false):
		if (btn as Button).text.contains("Laundress"):
			icon_offer = btn
	check(icon_offer != null and icon_offer.icon != null, "the stall offer shows the item's icon")
	check(not icon_offer.text.contains("🧥"), "and no longer its emoji")
	var slot_btn: Button = null
	for btn in screen._inventory_bar.find_children("*", "Button", true, false):
		if (btn as Button).icon != null:
			slot_btn = btn
	check(slot_btn != null, "the inventory slot shows the item's icon")
	var card := ItemCard.build(GameData.item_by_id("pearls"))
	check(card.find_children("*", "TextureRect", true, false).size() == 1, "the item card shows the icon")
	card.free()
	remove_child(screen)
	screen.queue_free()
	await get_tree().process_frame

	# The tower map names the run's patron by her true name once revealed.
	SaveManager.erase_all()
	var map_screen: Control = load("res://scenes/screens/map_screen.tscn").instantiate()
	check_eq(map_screen._patron_name("marie"), "The Other Queen", "before the reveal the map shows her alias")
	SaveManager.mark_seen("unlocked_connections", "johndee")
	check_eq(map_screen._patron_name("marie"), "Mary, Queen of Scots", "after it, her true name")
	map_screen.free()
	SaveManager.erase_all()

	# Ledger: the strip lists the stock in draw order.
	RunState.start_game("klondike", 5)
	RunState.gs["ledger"] = true
	screen = (load("res://scenes/screens/game_screen.tscn") as PackedScene).instantiate()
	add_child(screen)
	await get_tree().process_frame
	check(screen._ledger != null and screen._ledger.visible, "the ledger strip is shown")
	var next: Dictionary = RunState.gs["stock"].back()
	check(screen._ledger.text.contains("%s%s" % [Cards.rank_name(next), Cards.symbol(next)]),
		"the next card to draw is listed")
	remove_child(screen)
	screen.queue_free()
	await get_tree().process_frame
	RunState.new_run()


## Mary Stuart's conversations: where each plays, where each leaves to, and that
## the call window wears her face when she is the one calling.
func test_mary_dialogue() -> void:
	suite("mary stuart dialogue")
	SaveManager.erase_all()

	# Choosing her on the picker opens her greeting before the tower.
	RunState.new_run()
	var picker: Control = load("res://scenes/screens/patron_select_screen.tscn").instantiate()
	add_child(picker)
	picker._choose("marie")
	check_eq(RunState.patron, "marie", "she becomes the run's patron")
	check_eq(RunState.screen, "marie-greeting", "her greeting plays on choosing her")
	picker._choose("johndee")
	check_eq(RunState.screen, "map", "choosing Dee still goes straight to the tower")
	picker.queue_free()

	# Her interludes fire on Dee's floors, under her own screen names.
	RunState.new_run()
	RunState.patron = "marie"
	var seen := {}
	for f in GameData.TOTAL_FLOORS:
		RunState.start_game("klondike", f)
		RunState.next_floor()
		if RunState.screen.begins_with("marie-") or RunState.screen.begins_with("dee-"):
			seen[f] = RunState.screen
			RunState.proceed_to_shop()
	check_eq(String(seen.get(2, "")), "marie-checkin", "floor 3 brings her check-in")
	check_eq(String(seen.get(5, "")), "marie-dialogue3", "floor 6 her third call")
	check_eq(String(seen.get(8, "")), "marie-final", "floor 9 her final word")
	check_eq(seen.size(), 3, "and Dee never interrupts her run")
	check_eq(RunState.screen, "victory-dialogue", "the last floor leads to the victory exchange")
	check_eq(Narrative.patron_for_screen("victory-dialogue", "marie"), "marie",
		"which she, not Dee, speaks")
	check_eq(Narrative.patron_for_screen("victory-dialogue", "johndee"), "johndee",
		"Dee keeps his own victory")

	# Every scene has lines, and every speaking line is hers or the player's.
	var scenes := [Narrative.MARIE_GREETING, Narrative.MARIE_CHECKIN_INTRO,
		Narrative.MARIE_DIALOGUE3_INTRO, Narrative.MARIE_FINAL, Narrative.MARIE_DEFEAT]
	for topic in Narrative.MARIE_CHECKIN_TOPICS + Narrative.MARIE_DIALOGUE3_TOPICS:
		scenes.append(topic["beats"])
	var stray := 0
	for scene in scenes:
		check((scene as Array).size() > 0, "a Mary scene has beats")
		for beat in scene:
			var who := String(beat.get("speaker", "scene"))
			if not ["marie", "you", "scene", "glitch"].has(who) and not bool(beat.get("scene", false)):
				stray += 1
	check_eq(stray, 0, "no Mary line is attributed to anyone else")
	check_eq(String(Narrative.MARIE_VICTORY.back()["text"]), "I promise, my queen.",
		"her victory ends on the player's promise")
	check_eq(String(Narrative.MARIE_VICTORY.back()["speaker"]), "you", "spoken by the player")

	# Winning a run with her plays her scene straight through to the victory
	# screen, with no choice of reply.
	RunState.new_run()
	RunState.patron = "marie"
	RunState.set_screen("victory-dialogue")
	var vdlg: Control = load("res://scenes/screens/dialogue_screen.tscn").instantiate()
	add_child(vdlg)
	check_eq(vdlg._beats.size(), Narrative.MARIE_VICTORY.size(), "her victory plays her own scene")
	var vpress := 0
	var saw_choices := false
	while RunState.screen == "victory-dialogue" and vpress < 80:
		vdlg._advance()
		vpress += 1
		if vdlg._index >= vdlg._beats.size():
			saw_choices = true
	check_eq(RunState.screen, "victory", "it ends on the victory screen")
	check(not saw_choices, "without a choice of reply")
	vdlg.queue_free()

	# Dee's victory still asks the player to choose. It used to skip the choice:
	# Continue on his last line closed the scene before the choice could show.
	RunState.new_run()
	RunState.patron = "johndee"
	RunState.set_screen("victory-dialogue")
	vdlg = load("res://scenes/screens/dialogue_screen.tscn").instantiate()
	add_child(vdlg)
	vpress = 0
	while vdlg._victory_choice < 0 and RunState.screen == "victory-dialogue" and vpress < 40:
		vdlg._advance()
		vpress += 1
		var buttons: Array = vdlg._content.find_children("*", "Button", true, false)
		if buttons.size() == Narrative.VICTORY_CHOICES.size():
			break
	check_eq(RunState.screen, "victory-dialogue", "Dee's victory waits for the player's choice")
	check_eq(vdlg._content.get_children().filter(func(c): return c is Button and not c.is_queued_for_deletion()).size(),
		Narrative.VICTORY_CHOICES.size(), "and offers both replies")
	vdlg._choose_victory(0)
	vpress = 0
	while RunState.screen == "victory-dialogue" and vpress < 40:
		vdlg._advance()
		vpress += 1
	check_eq(RunState.screen, "victory", "his answer then leads to the victory screen")
	vdlg.queue_free()

	# Losing the last life under her goes through her last word to game over.
	RunState.new_run()
	RunState.patron = "marie"
	RunState.start_game("klondike", 0)
	RunState.lives = 1
	RunState.new_shuffle()
	check_eq(RunState.screen, "marie-defeat", "her defeat line plays when the last life goes")
	var dlg: Control = load("res://scenes/screens/dialogue_screen.tscn").instantiate()
	add_child(dlg)
	check_eq(dlg._patron, "marie", "the call window is hers")
	check(dlg._portrait.texture.resource_path.ends_with("mary_stuart_portrait.png"),
		"and wears her portrait")
	dlg._finish()
	check_eq(RunState.screen, "gameover", "then the game-over screen follows")
	dlg.queue_free()
	RunState.new_run()
	RunState.start_game("klondike", 0)
	RunState.lives = 1
	RunState.new_shuffle()
	check_eq(RunState.screen, "gameover", "Dee's runs still go straight to game over")

	# Her greeting (the authored "Conversation 1") plays through to the tower,
	# its two choice beats included.
	check_eq(String(Narrative.MARIE_GREETING[0]["text"]),
		"Hello? Are you the savior Lord Dee just announced to me?", "the greeting opens on her first line")
	check_eq((Narrative.MARIE_GREETING.back()["choices"] as Array).size(), 3,
		"and closes on the player's three answers")
	RunState.new_run()
	RunState.patron = "marie"
	RunState.set_screen("marie-greeting")
	dlg = load("res://scenes/screens/dialogue_screen.tscn").instantiate()
	add_child(dlg)
	var presses := 0
	while RunState.screen == "marie-greeting" and presses < 80:
		dlg._advance()
		presses += 1
	check_eq(RunState.screen, "map", "clicking through the greeting reaches the tower")
	dlg.queue_free()

	# Her floor-3 check-in is the authored "D1": four questions, the long one
	# about her execution included, each returning to the menu.
	var questions := []
	for t in Narrative.MARIE_CHECKIN_TOPICS:
		questions.append(String(t["question"]))
	check_eq(questions, ["How do you know John Dee?", "Why will you be executed?",
		"What do you know about the Cult of Patience?", "What's your connection to Solitaire?"],
		"her check-in asks the four authored questions, in order")
	check_eq(String(Narrative.MARIE_CHECKIN_INTRO[0]["text"]),
		"You are doing well, but we are far from done.", "and opens on her first line")
	RunState.set_screen("marie-checkin")
	dlg = load("res://scenes/screens/dialogue_screen.tscn").instantiate()
	add_child(dlg)
	dlg._index = dlg._beats.size()
	dlg._render()
	dlg._open_topic(Narrative.MARIE_CHECKIN_TOPICS[1])
	var guard := 0
	while not dlg._active_topic.is_empty() and guard < 60:
		dlg._advance()
		guard += 1
	check(dlg._active_topic.is_empty(), "the execution topic plays through and returns to the menu")
	check(SaveManager.has_seen("seen_marie_topics", "execution"), "and is ticked as seen")
	dlg.queue_free()

	# Her floor-6 pause opens on her theory about Elizabeth, then asks three
	# questions about it.
	check_eq(String(Narrative.MARIE_DIALOGUE3_INTRO[0]["text"]),
		"Halfway down, and still alive. One of us is doing well.", "the second pause opens on her line")
	check_eq(String(Narrative.MARIE_DIALOGUE3_INTRO.back()["text"]), "Smallpox. How convenient.",
		"and the opening ends on the smallpox line")
	var questions3 := []
	for t3 in Narrative.MARIE_DIALOGUE3_TOPICS:
		questions3.append(String(t3["question"]))
	check_eq(questions3, ["Why would Elizabeth turn to the occult?",
		"Isn't John Dee Elizabeth's astrologer?", "What will you do if Elizabeth is part of it?"],
		"the second pause asks the three questions, in order")

	# Her final call, before the last floor: one choice of three replies, all
	# answered alike, then a stranger cuts in, speaking Russian.
	var glitch_at := -1
	var choice_beats := 0
	for i in Narrative.MARIE_FINAL.size():
		var fb: Dictionary = Narrative.MARIE_FINAL[i]
		if String(fb.get("speaker", "")) == "glitch":
			glitch_at = i
		if fb.has("choices"):
			choice_beats += 1
			check_eq(fb["choices"], ["You will also live forever.", "You will be remembered.",
				"We will speak again."], "the player's three replies")
	check_eq(choice_beats, 1, "the final call has a single choice")
	check(glitch_at > 0, "the final call carries a glitch beat")
	check_eq(String(Narrative.MARIE_FINAL[glitch_at]["text"]), "Алло? Алло? Здесь кто-нибудь есть?",
		"the stranger speaks Russian")
	check_eq(String(Narrative.MARIE_FINAL[glitch_at + 1]["text"]), "Did you hear that? It sounded Russian.",
		"and the player names the language")
	RunState.new_run()
	RunState.patron = "marie"
	RunState.floor_index = 8
	RunState.set_screen("marie-final")
	dlg = load("res://scenes/screens/dialogue_screen.tscn").instantiate()
	add_child(dlg)
	check(not dlg._snow.visible, "no snow on an ordinary line")
	dlg._index = glitch_at
	dlg._render()
	check(dlg._snow.visible, "the glitch turns her feed to snow")
	check(dlg._patron_plate.text.ends_with("???"), "under an unknown name plate")
	check(dlg._title_label.text.ends_with("???"), "and the caller's name drops from the title bar")
	dlg._index = glitch_at + 1
	dlg._render()
	check(not dlg._snow.visible, "the picture comes back on the next line")
	check(dlg._title_label.text.ends_with("Mary Stuart"), "and so does her name")
	check(dlg._self_plate.text.begins_with("●"), "the player is the one speaking")
	var final_presses := 0
	while RunState.screen == "marie-final" and final_presses < 120:
		dlg._advance()
		final_presses += 1
	check_eq(RunState.screen, "map", "the final call plays through to the tower")
	dlg.queue_free()

	# The Russian voice: absent from the compendium and the picker until heard,
	# then present in both, in development and coming early 2027.
	SaveManager.erase_all()
	var russian := {}
	for p in Narrative.PATRONS:
		if p["id"] == "russian":
			russian = p
	check(not russian.is_empty(), "the Russian patron is in the data")
	var comp: Control = load("res://scenes/screens/compendium_screen.tscn").instantiate()
	add_child(comp)
	var ids := []
	for e in comp._entries:
		ids.append(String(e["id"]))
	check(not ids.has("russian"), "before the call, the compendium has no entry for him")
	comp.queue_free()
	var picker_r: Control = load("res://scenes/screens/patron_select_screen.tscn").instantiate()
	add_child(picker_r)
	check_eq(picker_r._grid.get_child_count(), 6, "nor does the picker show a card for him")
	picker_r.queue_free()
	RunState.new_run()
	RunState.patron = "marie"
	RunState.set_screen("marie-final")
	dlg = load("res://scenes/screens/dialogue_screen.tscn").instantiate()
	add_child(dlg)
	for i in Narrative.MARIE_FINAL.size():
		if String(Narrative.MARIE_FINAL[i].get("speaker", "")) == "glitch":
			dlg._index = i
	dlg._render()
	check(SaveManager.is_patron_revealed("russian"), "hearing the stranger reveals him")
	dlg.queue_free()
	await get_tree().process_frame
	comp = load("res://scenes/screens/compendium_screen.tscn").instantiate()
	add_child(comp)
	ids = []
	for e in comp._entries:
		ids.append(String(e["id"]))
	check(ids.has("russian"), "then the compendium has his entry")
	check(comp._entry_unlocked(russian), "readable, not a silhouette")
	check(SaveManager._compendium_entry_visible(russian), "and counts as new content")
	comp.queue_free()
	picker_r = load("res://scenes/screens/patron_select_screen.tscn").instantiate()
	add_child(picker_r)
	check_eq(picker_r._grid.get_child_count(), 7, "and the picker shows his card")
	var card_texts := []
	for l in picker_r._grid.get_child(2).find_children("*", "Label", true, false):
		card_texts.append((l as Label).text)
	check(card_texts.has("In development\nComing early 2027"), "marked in development, coming early 2027")
	check(not picker_r._is_playable(russian), "and not selectable")
	picker_r.queue_free()
	await get_tree().process_frame
	SaveManager.erase_all()

	# A save that reached Mary's final call before the stranger was a patron
	# (or skipped the call) has the call's flag but no reveal on record. He
	# appears there too.
	SaveManager.profile["marie_final_done"] = true
	check(SaveManager.is_patron_revealed("russian"), "reaching Mary's final call reveals him")
	comp = load("res://scenes/screens/compendium_screen.tscn").instantiate()
	add_child(comp)
	ids = []
	for e in comp._entries:
		ids.append(String(e["id"]))
	check(ids.has("russian"), "an older save that reached the call lists him in the compendium")
	comp.free()
	picker_r = load("res://scenes/screens/patron_select_screen.tscn").instantiate()
	add_child(picker_r)
	check_eq(picker_r._grid.get_child_count(), 7, "and shows his card on the picker")
	picker_r.free()
	SaveManager.erase_all()

	# The call is a two-way video link: whoever speaks has the live feed.
	RunState.set_screen("marie-greeting")
	dlg = load("res://scenes/screens/dialogue_screen.tscn").instantiate()
	add_child(dlg)
	dlg._index = 0
	dlg._render()
	check(dlg._patron_plate.text.begins_with("●"), "when Mary speaks, her feed is live")
	check(not dlg._self_plate.text.begins_with("●"), "and the player's camera is not")
	check(dlg._self_picture.modulate != Color.WHITE, "the player's camera dims while she talks")
	dlg._index = 1
	dlg._render()
	check(dlg._self_plate.text.begins_with("●"), "when the player speaks, their camera is live")
	check(not dlg._patron_plate.text.begins_with("●"), "and Mary's feed is not")
	check(dlg._portrait.modulate != Color.WHITE, "Mary's feed dims while the player talks")
	dlg._index = 10  # the player's first choice of reply
	dlg._render()
	check(dlg._self_plate.text.begins_with("●"), "choosing a reply is the player's turn")
	check(dlg._self_picture.texture is AtlasTexture \
		and (dlg._self_picture.texture as AtlasTexture).atlas.resource_path.ends_with("intro_face_glimpse.jpg"),
		"the player's camera shows the face from the intro")
	dlg.queue_free()

	# An interlude hands on to the tower, like Dee's.
	RunState.new_run()
	RunState.patron = "marie"
	RunState.floor_index = 2
	RunState.set_screen("marie-checkin")
	dlg = load("res://scenes/screens/dialogue_screen.tscn").instantiate()
	add_child(dlg)
	check(not dlg._topics.is_empty(), "her check-in offers topics")
	dlg._finish()
	check_eq(RunState.screen, "map", "dismissing her check-in returns to the tower")
	check_eq(RunState.floor_index, 3, "one floor further down")
	dlg.queue_free()

	RunState.new_run()
	SaveManager.erase_all()


## Gathers the words a player reads in a dialogue scene (beat text, replies,
## topic questions), skipping lines with no Latin letters (the Russian glitch,
## a bare "...") which are shown as written in every language.
func _collect_dialogue_text(v, out: Array) -> void:
	if v is Array:
		for x in v:
			_collect_dialogue_text(x, out)
	elif v is Dictionary:
		for k in ["text", "question"]:
			if v.has(k):
				_add_dialogue_line(String(v[k]), out)
		for x in v.get("choices", []):
			_add_dialogue_line(String(x), out)
		for k in ["beats", "responses", "lines"]:
			if v.has(k):
				_collect_dialogue_text(v[k], out)
	elif v is String:
		_add_dialogue_line(v, out)


func _add_dialogue_line(s: String, out: Array) -> void:
	var latin := RegEx.create_from_string("[A-Za-z]")
	if latin.search(s) != null and not s in out:
		out.append(s)


## Russian Solitaire: the deal, the one-suit building rule, the dispatch and the
## fact that it is never a regular floor choice.
func test_russian_solitaire() -> void:
	suite("russian solitaire")
	var rng := RandomNumberGenerator.new()
	rng.seed = 1869
	var gs := Rules.init_game("russian", 4, false, rng)
	check_eq(String(gs["type"]), "russian", "the deal is a Russian game")
	var sizes := []
	var down := []
	var total := 0
	for col in gs["tableau"]:
		sizes.append((col as Array).size())
		total += (col as Array).size()
		var d := 0
		for card in col:
			if not bool(card["face_up"]):
				d += 1
		down.append(d)
		check(bool((col as Array).back()["face_up"]), "every column ends face up")
	check_eq(sizes, [1, 6, 7, 8, 9, 10, 11], "columns hold 1, then 6 to 11 cards")
	check_eq(down, [0, 1, 2, 3, 4, 5, 6], "column c hides c cards")
	check_eq(total, 52, "the whole deck is on the table")
	check(not gs.has("stock") or (gs["stock"] as Array).is_empty(), "there is no stock")

	var S := Cards.Suit
	var six_h := Cards.make_card(S.HEARTS, 6, true)
	check(Rules.russian_can_tableau([six_h], [Cards.make_card(S.HEARTS, 7, true)]),
		"a Six of Hearts goes on the Seven of Hearts")
	check(not Rules.russian_can_tableau([six_h], [Cards.make_card(S.DIAMONDS, 7, true)]),
		"not on another red Seven")
	check(not Rules.russian_can_tableau([six_h], [Cards.make_card(S.SPADES, 7, true)]),
		"nor on a black one")
	check(not Rules.russian_can_tableau([six_h], [Cards.make_card(S.HEARTS, 8, true)]),
		"nor two ranks up")
	check(not Rules.russian_can_tableau([six_h], [Cards.make_card(S.HEARTS, 7, false)]),
		"nor on a face-down card")
	check(Rules.russian_can_tableau([Cards.make_card(S.CLUBS, 13, true)], []),
		"a King opens an empty column")
	check(not Rules.russian_can_tableau([Cards.make_card(S.CLUBS, 12, true)], []),
		"a Queen does not")
	# The rest of the moving pile is never checked: it can be in any order.
	check(Rules.russian_can_tableau([six_h, Cards.make_card(S.SPADES, 2, true),
		Cards.make_card(S.CLUBS, 11, true)], [Cards.make_card(S.HEARTS, 7, true)]),
		"whatever lies on the moving card goes with it")

	var hints := Hints.find(gs, true)
	for h in hints:
		check(not h.is_empty(), "a Russian hint is a real move")
	var won := gs.duplicate(true)
	won["tableau"] = [[], [], [], [], [], [], []]
	won["foundations"] = []
	for suit in 4:
		var pile := []
		for rank in range(1, 14):
			pile.append(Cards.make_card(suit, rank, true))
		won["foundations"].append(pile)
	check(Rules.is_won(won), "four full foundations win")
	check(not Rules.is_won(gs), "a fresh deal is not won")

	check(not GameData.TYPES.has("russian"), "Russian is never a regular floor choice")
	check_eq(GameData.boss_type("tolstoy"), "russian", "Tolstoy's runs end on his game")
	check_eq(GameData.boss_type("johndee"), "freecell", "everyone else's on FreeCell")
	check_eq(GameData.boss_type("marie"), "freecell", "Mary's too")
	check(Coach.how_to_play("russian") != "", "the coach can brief Russian")
	check(ItemEffects.usable_in("reveal-all", "russian"), "Reveal All works on Russian")


## Leo Tolstoy's secret floor, from the call that opens it to his challenge won
## or lost, and what each leaves behind on the profile.
func test_tolstoy_secret_floor() -> void:
	suite("tolstoy secret floor")
	SaveManager.erase_all()
	var tolstoy: Dictionary = {}
	var stranger: Dictionary = {}
	for p in Narrative.PATRONS:
		if String(p["id"]) == "tolstoy":
			tolstoy = p
		elif String(p["id"]) == "russian":
			stranger = p
	check(not tolstoy.is_empty(), "Tolstoy is a patron")
	check(not SaveManager.patron_listed(tolstoy), "unseen until his call")
	check(not SaveManager.is_patron_unlocked(tolstoy), "and not playable")
	check(not SaveManager.is_patron_revealed("tolstoy"), "his card back stays locked")

	# A floor 10 or 9 that costs a life earns no call.
	RunState.new_run()
	RunState.start_game("klondike", 0)
	RunState.next_floor()
	RunState.lives = GameData.STARTING_LIVES - 1
	RunState.start_game("klondike", 1)
	RunState.next_floor()
	check(RunState.screen != "tolstoy-call", "a life lost on floor 10 or 9 earns no call")
	check(not RunState.secret_offer, "and opens no path")

	# Floors 10 and 9 flawless: he calls.
	RunState.new_run()
	RunState.start_game("klondike", 0)
	RunState.next_floor()
	check_eq(RunState.floor_index, 1, "floor 10 cleared")
	RunState.start_game("klondike", 1)
	RunState.next_floor()
	check_eq(RunState.screen, "tolstoy-call", "a flawless floor 9 brings Tolstoy's call")
	check(RunState.secret_offer, "and opens his path")
	check(SaveManager.is_patron_revealed("tolstoy"), "the call reveals him")
	check(SaveManager.patron_listed(tolstoy), "his entry is listed")
	check(not SaveManager.patron_listed(stranger), "the unnamed Russian voice gives way to him")
	check(not SaveManager.is_patron_unlocked(tolstoy), "but he is not playable yet")
	var cb_unlocked := false
	for cb in GameData.CARDBACKS:
		if String(cb["id"]) == "tolstoy":
			cb_unlocked = SaveManager.is_patron_revealed(String(cb["requires_reveal"]))
	check(cb_unlocked, "his portrait card back is unlocked")
	check(AssetPaths.CARDBACKS.has("tolstoy") and ResourceLoader.exists(AssetPaths.CARDBACKS["tolstoy"]),
		"and its art exists")
	check(ResourceLoader.exists(AssetPaths.PATRONS["tolstoy"]), "so does his portrait")

	var dlg: Control = load("res://scenes/screens/dialogue_screen.tscn").instantiate()
	add_child(dlg)
	check_eq(dlg._patron, "tolstoy", "the call window is his")
	check_eq(dlg._beats, Narrative.TOLSTOY_FIRST_CALL, "his first call is the long one")
	dlg._finish()
	dlg.queue_free()
	check_eq(RunState.screen, "map", "the call ends on the map")
	check_eq(RunState.floor_index, 2, "at floor 8")

	# The map draws his path and its single button.
	var map: Control = load("res://scripts/ui/tower_map.gd").new()
	map.size = Vector2(800, 1000)
	add_child(map)
	var secret_button := map.find_child("SecretOption", true, false) as Button
	check(secret_button != null, "the map offers the detour")
	if secret_button != null:
		check(secret_button.text.contains(Locale.t("Russian Solitaire")), "a single Russian Solitaire choice")
	map.queue_free()

	# Losing a life at his table keeps the path open; leaving changes nothing below.
	var floor_choice: Dictionary = RunState.choices[2]
	check(RunState.start_secret_floor(), "the detour can be taken")
	check(RunState.secret_floor, "the game is his challenge")
	check_eq(RunState.gtype, "russian", "Russian Solitaire")
	var seal := GameData.item_by_id("exec-chair")
	var skip := ItemEffects.activate(seal, 0)
	check(not bool(skip["consumed"]) and not RunState.win_overlay, "his challenge cannot be skipped")
	RunState.abandon_floor()
	check_eq(RunState.screen, "map", "walking out returns to the tower")
	check(RunState.secret_offer, "with his door still open")
	check(not RunState.secret_floor, "and the tower floor in play again")
	check_eq(RunState.choices[2], floor_choice, "the floor's own choices are not re-rolled")
	check_eq(RunState.lives, GameData.STARTING_LIVES - 1, "it cost a life")

	# Winning it unlocks him and returns to floor 8, path closed.
	RunState.start_secret_floor()
	var lives_before := RunState.lives
	RunState.next_floor()
	check_eq(RunState.screen, "tolstoy-victory", "his challenge won plays his line")
	check(bool(SaveManager.profile["tolstoy_unlocked"]), "and unlocks him")
	check(SaveManager.is_patron_unlocked(tolstoy), "as a Time Patron")
	check(not RunState.secret_offer and not RunState.secret_floor, "the detour closes")
	check_eq(RunState.floor_index, 2, "the player is still on floor 8")
	check(not RunState.done.has(2), "which is still to be played")
	check_eq(RunState.lives, lives_before, "no life changes hands")
	dlg = load("res://scenes/screens/dialogue_screen.tscn").instantiate()
	add_child(dlg)
	check_eq(dlg._beats, Narrative.TOLSTOY_CHALLENGE_WON, "his challenge-won scene")
	dlg._finish()
	dlg.queue_free()
	check_eq(RunState.screen, "map", "back to the tower")

	# Once he is unlocked, a flawless descent no longer calls him.
	RunState.new_run()
	RunState.start_game("klondike", 0)
	RunState.next_floor()
	RunState.start_game("klondike", 1)
	RunState.next_floor()
	check(RunState.screen != "tolstoy-call", "no call once he is a patron")
	check(not RunState.secret_offer, "and no path")

	# A Tolstoy run ends on Russian Solitaire.
	RunState.new_run()
	RunState.patron = "tolstoy"
	RunState.floor_index = 9
	map = load("res://scripts/ui/tower_map.gd").new()
	map.size = Vector2(800, 1000)
	add_child(map)
	var boss_buttons: Array = map.find_children("*", "Button", true, false)
	check_eq(boss_buttons.size(), 1, "his last floor offers one game")
	if boss_buttons.size() == 1:
		check((boss_buttons[0] as Button).text.contains(Locale.t("Russian Solitaire")),
			"Russian Solitaire")
	map.queue_free()

	# Losing every life at his table: his last word, then game over, still locked.
	SaveManager.erase_all()
	RunState.new_run()
	RunState.start_game("klondike", 0)
	RunState.next_floor()
	RunState.start_game("klondike", 1)
	RunState.next_floor()
	check_eq(int(SaveManager.profile["tolstoy_calls"]), 1, "one call so far")
	RunState.proceed_to_shop()
	RunState.start_secret_floor()
	RunState.lives = 1
	RunState.abandon_floor()
	check_eq(RunState.screen, "tolstoy-defeat", "his last word when the last life goes")
	check(not bool(SaveManager.profile["tolstoy_unlocked"]), "he is not unlocked")
	dlg = load("res://scenes/screens/dialogue_screen.tscn").instantiate()
	add_child(dlg)
	check_eq(dlg._beats, Narrative.TOLSTOY_DEFEAT, "the not-worthy scene")
	dlg._finish()
	dlg.queue_free()
	check_eq(RunState.screen, "gameover", "then game over")

	# The next flawless descent: the path is back, with a shorter call.
	RunState.new_run()
	RunState.start_game("klondike", 0)
	RunState.next_floor()
	RunState.start_game("klondike", 1)
	RunState.next_floor()
	check_eq(RunState.screen, "tolstoy-call", "he calls again on the next flawless descent")
	dlg = load("res://scenes/screens/dialogue_screen.tscn").instantiate()
	add_child(dlg)
	check_eq(dlg._beats, Narrative.TOLSTOY_RETURN_CALL, "with the short call")
	dlg.queue_free()

	# The offer survives a save and reload, and taking a tower floor turns it down.
	var snap := RunState.to_snapshot()
	RunState.secret_offer = false
	RunState.from_snapshot(snap)
	check(RunState.secret_offer, "the open path is saved with the run")
	RunState.proceed_to_shop()
	RunState.start_game("klondike", 2)
	check(not RunState.secret_offer, "playing floor 8 instead forfeits the detour")

	SaveManager.erase_all()
	RunState.new_run()
