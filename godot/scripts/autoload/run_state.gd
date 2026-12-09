extends Node

## The active run: lives, floor, score, gold, inventory and the current board.
## Ported from the `A` object and the progression functions in index.html.
##
## UI listens to the signals here rather than being told to redraw. The web
## build called a global render() after every mutation; in Godot each screen
## reacts to the specific signal it cares about.

signal screen_changed(screen: String)
signal state_changed
signal score_changed(total: int, delta: int, reason: String)
signal lives_changed(lives: int)
signal floor_cleared(floor_index: int)
signal game_won
signal run_ended(won: bool)
signal toast(message: String)

const MAX_UNDO_STACK := 50

var screen := "title"

var lives := GameData.STARTING_LIVES
var floor_index := 0
var choices: Array = []
var done: Array = []

var gtype := ""
var gs: Dictionary = {}
var undo_stack: Array = []
var moves := 0
var win_overlay := false

var score := 0
var score_log: Array = []

## TriPeaks streak counter. Each card played from the pyramid scores the current
## streak length and lengthens it; a failed play resets it to zero. Ported from
## A.tpStreak — note the web build does NOT reset it on a stock draw, only on a
## failed play or leaving the board, so neither does this.
var tp_streak := 0

var gold := 0
var inventory: Array = []
var shop_items: Array = []
var shop_gold_earned := 0
## Gold the board paid out during the floor in progress, and how many of the
## floor's purchases are spent. Both reset when a floor starts.
var board_gold := 0
var floor_buys := 0
## True once the cleared floor has been settled (its score bonus and gold
## awarded). Guards against paying twice: the win overlay settles so it has
## numbers to show, and next_floor settles too for the paths that never raise an
## overlay — the skip-floor item and the test cheat.
var floor_settled := false
var shop_gold_breakdown: Array = []

var patron := "johndee"

## True while the intro is being replayed from the map's Watch Intro button, so
## finishing it returns to the map instead of starting a new run.
var intro_replay := false

## Where the card back chooser returns to when closed. Set by whoever opens it.
var cardback_return := "map"

## How the slot-select screen behaves: "load" resumes an existing save, "new"
## creates one. Set by the title menu before opening the slots screen.
var slot_mode := "load"

# Per-floor tracking, for the end-of-floor gold breakdown.
var floor_start_lives := GameData.STARTING_LIVES
var floor_undos_used := 0
var floor_start_time := 0
var floor_start_score := 0

# Active item state.
var bonus_undos := 0
var extra_freecell := false
var toolbox_card = null
var toolbox_uses := 0

## Leo Tolstoy's secret floor. `secret_offer`: his path to the house beside the
## tower is open on the map (floor 8, after a flawless floors 10 and 9).
## `secret_floor`: the game in play is his Russian Solitaire challenge, not a
## floor of the tower — winning it does not descend, and it cannot be skipped.
var secret_offer := false
var secret_floor := false

var _timer_start := 0
var _timer_elapsed := 0
var _timer_running := false


# ══════════════════════════════════════════════════════════════════════════════
#  Run lifecycle
# ══════════════════════════════════════════════════════════════════════════════

func new_run() -> void:
	lives = GameData.STARTING_LIVES
	floor_index = 0
	choices = GameData.generate_choices()
	done = []
	gtype = ""
	gs = {}
	undo_stack = []
	moves = 0
	win_overlay = false
	score = 0
	score_log = []
	tp_streak = 0
	gold = 0
	inventory = []
	shop_items = []
	shop_gold_earned = 0
	shop_gold_breakdown = []
	board_gold = 0
	floor_buys = 0
	floor_settled = false
	patron = "johndee"
	bonus_undos = 0
	extra_freecell = false
	toolbox_card = null
	toolbox_uses = 0
	secret_offer = false
	secret_floor = false
	_timer_start = 0
	_timer_elapsed = 0
	_timer_running = false
	SaveManager.clear_run()
	state_changed.emit()


func set_screen(next: String) -> void:
	screen = next
	screen_changed.emit(next)
	_persist()


func start_game(type: String, target_floor: int, secret := false) -> void:
	# Taking a floor of the tower turns Tolstoy's detour down for this run.
	secret_floor = secret
	if not secret:
		secret_offer = false
	gtype = type
	floor_index = target_floor
	moves = 0
	undo_stack = []
	win_overlay = false
	floor_start_lives = lives
	floor_undos_used = 0
	floor_start_time = Time.get_ticks_msec()
	floor_start_score = score
	toolbox_card = null
	toolbox_uses = 0
	extra_freecell = false
	tp_streak = 0
	board_gold = 0
	floor_buys = 0
	floor_settled = false
	restock_shop()

	gs = Rules.init_game(type, target_floor, extra_freecell)
	Cards.assign_uids(gs)
	start_timer()
	set_screen("game")
	state_changed.emit()


## Clears the floor and routes to the next beat: victory, a patron interlude,
## or the shop. Ported from nextFloor.
## Closes the books on a cleared floor: the clear bonus, and the gold the floor
## is owed on top of what the board already paid. Split out of next_floor so the
## floor-clear overlay can SHOW these numbers — it opens before the player
## descends, and used to have nothing to report because none of this had
## happened yet.
##
## Idempotent, because two paths reach it: the overlay settles so it has figures
## to display, and next_floor settles for the paths that raise no overlay at all
## (the skip-floor item, the test cheat).
func settle_floor() -> void:
	if floor_settled:
		return
	floor_settled = true
	add_score(100 * (GameData.TOTAL_FLOORS - floor_index), "floor cleared")

	var elapsed := Time.get_ticks_msec() - floor_start_time
	shop_gold_breakdown = GameData.floor_gold_breakdown(
		elapsed, score - floor_start_score, floor_undos_used,
		lives >= floor_start_lives, board_gold)
	shop_gold_earned = 0
	for row in shop_gold_breakdown:
		if row["earned"] and not bool(row.get("already_paid", false)):
			shop_gold_earned += int(row["amount"])
	gold += shop_gold_earned


## Takes Tolstoy's detour: his Russian Solitaire, played from the floor the
## player stands on. Only while his path is offered.
func start_secret_floor() -> bool:
	if not secret_offer:
		return false
	start_game("russian", floor_index, true)
	return true


## Whether this clear earns Tolstoy's call: floors 10 and 9 cleared without a
## life lost, by a player who has not yet won his challenge, on another
## patron's run.
func _tolstoy_call_due() -> bool:
	return floor_index == 1 and lives >= GameData.STARTING_LIVES \
		and patron != "tolstoy" \
		and not bool(SaveManager.profile.get("tolstoy_unlocked", false))


func next_floor() -> void:
	if secret_floor:
		_win_secret_floor()
		return
	if not done.has(floor_index):
		done.append(floor_index)
	tp_streak = 0
	SaveManager.record_game_result(gtype, true)
	Achievements.on_game_won()
	settle_floor()
	floor_cleared.emit(floor_index)

	if floor_index >= GameData.TOTAL_FLOORS - 1:
		stop_timer()
		game_won.emit()
		set_screen("victory-dialogue")
		return

	# John Dee interrupts after floors 3, 6 and 9 (indices 2, 5, 8), once each
	# per profile. Ported from the patron checks in nextFloor.
	if _tolstoy_call_due():
		stop_timer()
		secret_offer = true
		SaveManager.profile["tolstoy_met"] = true
		SaveManager.profile["tolstoy_calls"] = int(SaveManager.profile.get("tolstoy_calls", 0)) + 1
		SaveManager.mark_dirty()
		set_screen("tolstoy-call")
		return

	var interlude := _pending_interlude()
	if interlude != "":
		stop_timer()
		set_screen(interlude)
		return

	proceed_to_shop()


## Tolstoy's challenge won: he becomes a patron, and the player goes back to the
## tower on the same floor, the detour closed. The game's gold and score stand,
## but the floor is not marked done and nobody descends.
func _win_secret_floor() -> void:
	tp_streak = 0
	SaveManager.record_game_result(gtype, true)
	Achievements.on_game_won()
	settle_floor()
	secret_floor = false
	secret_offer = false
	SaveManager.profile["tolstoy_unlocked"] = true
	SaveManager.mark_dirty()
	stop_timer()
	set_screen("tolstoy-victory")


## Back to the tower after Tolstoy's victory line, on the floor the detour left.
func return_from_secret_floor() -> void:
	_reset_board_flags()
	set_screen("map")
	state_changed.emit()


## Returns the dialogue screen owed at this floor, or "" if none.
##
## The descent interludes play on EVERY run, not just the first, so the story
## beats are part of each descent. Each still stamps its profile flag the first
## time — the compendium's lore / Recorded Transmission unlocks key off these —
## and the dialogues' own topic menus keep their ✓ marks across runs through the
## separate seen_* records, so choices already explored stay checked.
func _pending_interlude() -> String:
	if patron == "marie":
		return _pending_marie_interlude()
	if patron != "johndee":
		return ""
	match floor_index:
		2:
			SaveManager.profile["dee_checkin_done"] = true
			SaveManager.mark_dirty()
			return "dee-checkin-dialogue"
		5:
			SaveManager.profile["dee_dialogue3_done"] = true
			SaveManager.mark_dirty()
			return "dee-dialogue3"
		8:
			SaveManager.profile["dee_final_done"] = true
			SaveManager.mark_dirty()
			return "dee-final-dialogue"
	return ""


## Mary's interludes land on the same floors as Dee's and stamp their own
## profile flags the first time, for whatever the compendium comes to key off.
func _pending_marie_interlude() -> String:
	var beats := {2: "marie-checkin", 5: "marie-dialogue3", 8: "marie-final"}
	if not beats.has(floor_index):
		return ""
	SaveManager.profile["%s_done" % String(beats[floor_index]).replace("-", "_")] = true
	SaveManager.mark_dirty()
	return beats[floor_index]


## Moves on to the next floor. The between-floors shop is gone — the patron
## sells during a floor now — so this goes straight back to the tower, and the
## floor's earnings have already been settled and shown on the clear overlay.
func proceed_to_shop() -> void:
	settle_floor()
	floor_index += 1
	set_screen("map")
	state_changed.emit()


## Gives up the floor. Consumes a no-life-abandon item if held.
## Returns true when a life was spent. Abandoning re-rolls this floor's two
## variant choices — the payoff for the sacrifice is a fresh set of games.
func abandon_floor() -> bool:
	SaveManager.record_game_result(gtype, false)
	# Walking out of Tolstoy's house leaves the tower floor as it was offered,
	# and his door open: the path is still there on the map.
	if not secret_floor:
		_reshuffle_floor_choice()
	var free_idx := _find_item_by_effect("no-life-abandon")
	if free_idx >= 0:
		inventory.remove_at(free_idx)
		secret_floor = false
		tp_streak = 0
		_reset_board_flags()
		set_screen("map")
		state_changed.emit()
		return false
	return _lose_life()


## Re-rolls the current floor's offered variants (Klondike stays guaranteed on
## floor 0, the boss stays FreeCell on the last floor).
func _reshuffle_floor_choice() -> void:
	if floor_index >= 0 and floor_index < choices.size():
		choices[floor_index] = GameData.floor_choice(floor_index)


## Ends the run immediately as a loss — the "New Run" option on the map. Routes
## through the same game-over/score-entry flow as losing the last life.
func forfeit_run() -> void:
	lives = 0
	lives_changed.emit(0)
	tp_streak = 0
	_reset_board_flags()
	stop_timer()
	set_screen("gameover")
	end_run(false)


## A fresh deal of the floor the player is already on: same variant, same floor,
## new cards, and they stay at the table. It costs a life, like abandoning, but
## it is not abandoning — it must not bounce the player out to the tower.
##
## `free` is Mary Stuart's Lochleven Deed: the same re-deal at no cost. No life
## is spent and the abandoned deal is not recorded as a loss. Gold, score and the
## inventory are untouched either way; so are the floor's lasting item effects
## (ItemEffects.CARRIED_FLAGS), which belong to the floor, not to the deal.
func new_shuffle(free := false) -> bool:
	if not free:
		SaveManager.record_game_result(gtype, false)
		if not _lose_life(false):
			return false
	else:
		tp_streak = 0
		_reset_board_flags()
	undo_stack = []
	moves = 0
	floor_undos_used = 0
	floor_start_time = Time.get_ticks_msec()
	floor_start_score = score
	var old := gs
	gs = Rules.init_game(gtype, floor_index, extra_freecell)
	Cards.assign_uids(gs)
	ItemEffects.carry_floor_flags(old, gs)
	state_changed.emit()
	return true


## Spends a life. Returns false when that was the last one — the run is over and
## the screen has already been routed to game over.
##
## `to_map` is the whole difference between the two buttons that cost a life.
## Abandoning gives the floor up, so it sends the player back to the tower, where
## the variant choice has been re-rolled. A shuffle only asks for a different
## deal of the SAME floor, so it must leave the player at the table; it also
## emits its own state_changed once the new board exists, which is why nothing is
## emitted here on that path — doing both would rebuild the screen once on the
## old board before the new one is dealt.
func _lose_life(to_map := true) -> bool:
	lives -= 1
	lives_changed.emit(lives)
	tp_streak = 0
	_reset_board_flags()
	if lives <= 0:
		stop_timer()
		# Mary has a last word before the game-over screen; Dee has none. The
		# run is recorded as ended here either way.
		var last_word := "gameover"
		if secret_floor:
			last_word = "tolstoy-defeat"
		elif patron == "marie":
			last_word = "marie-defeat"
		secret_floor = false
		secret_offer = false
		set_screen(last_word)
		end_run(false)
		return false
	if to_map:
		secret_floor = false
		set_screen("map")
		state_changed.emit()
	return true


func _reset_board_flags() -> void:
	win_overlay = false


func end_run(won: bool) -> void:
	SaveManager.record_run_end(won, score, get_elapsed_seconds(), gold)
	run_ended.emit(won)


func _find_item_by_effect(effect: String) -> int:
	for i in inventory.size():
		if inventory[i]["effect"] == effect:
			return i
	return -1


# ══════════════════════════════════════════════════════════════════════════════
#  Scoring
# ══════════════════════════════════════════════════════════════════════════════

## Score never drops below zero, matching the web build.
func add_score(amount: int, reason: String = "") -> void:
	if amount == 0:
		return
	score = maxi(0, score + amount)
	start_timer()
	score_log.append({
		"amount": amount,
		"reason": reason if reason != "" else "score",
		"floor": floor_index,
		"gtype": gtype,
		"total": score,
	})
	score_changed.emit(score, amount, reason)


## Awards up to 20 points per distinct card across its whole journey. Returns
## the points actually granted. Ported from klCardScore.
func award_card_points(card: Dictionary, points: int) -> int:
	if not gs.has("card_points"):
		gs["card_points"] = {}
	var ledger: Dictionary = gs["card_points"]
	var key := Cards.key(card)
	var earned := int(ledger.get(key, 0))
	var give := mini(points, Rules.MAX_CARD_POINTS - earned)
	if give > 0:
		ledger[key] = earned + give
		add_score(give, "card points")
	return give


func total_card_points() -> int:
	if gs.is_empty() or not gs.has("card_points"):
		return 0
	var total := 0
	for v in (gs["card_points"] as Dictionary).values():
		total += int(v)
	return total


# ══════════════════════════════════════════════════════════════════════════════
#  Undo
# ══════════════════════════════════════════════════════════════════════════════

# ══════════════════════════════════════════════════════════════════════════════
#  The patron's shop — open during a floor, not between them
# ══════════════════════════════════════════════════════════════════════════════

## One progress event on the board: a card reaching a foundation, a suit
## completed, a card cleared from a pyramid. Paid at the variant's own rate so
## clearing any floor pays about the same, whichever variant it was.
##
## Deliberately NOT routed through add_score: score is not comparable between
## variants, and gold must be.
func award_progress_gold() -> void:
	var rate := GameData.gold_per_progress(gtype)
	if rate <= 0:
		return
	gold += rate
	board_gold += rate
	state_changed.emit()


## Refills the offer to whatever the floor's remaining purchases allow, skipping
## anything already in the inventory. Called on arrival, after a buy, and after
## a reroll.
func restock_shop() -> void:
	var owned := []
	for it in inventory:
		owned.append(it["id"])
	var slots := GameData.SHOP_BUYS_PER_FLOOR - floor_buys
	shop_items = GameData.generate_shop_items(owned, null, patron, slots)


func shop_buys_left() -> int:
	return maxi(0, GameData.SHOP_BUYS_PER_FLOOR - floor_buys)


## Buys one of the offered items. The offer then shrinks by one and the rest are
## redrawn, so a second visit is a fresh decision rather than the same two cards
## the player already turned down.
func shop_buy(item: Dictionary) -> bool:
	if shop_buys_left() <= 0:
		return false
	if inventory.size() >= GameData.INVENTORY_SLOTS:
		toast.emit(Locale.t("Your inventory is full."))
		return false
	var price := int(item.get("price", 0))
	if gold < price:
		return false
	gold -= price
	inventory.append(item)
	floor_buys += 1
	restock_shop()
	toast.emit(Locale.t("Acquired %s") % Locale.t(String(item.get("name", ""))))
	state_changed.emit()
	return true


## Redraws the offers for a flat fee. Paid in GOLD, never in score: push_undo
## snapshots `score` and undo_move restores it, so a reroll charged to the score
## would be refunded by the player's next undo.
func shop_reroll() -> bool:
	if shop_items.is_empty() or shop_buys_left() <= 0:
		return false
	if gold < GameData.REROLL_COST:
		return false
	gold -= GameData.REROLL_COST
	restock_shop()
	state_changed.emit()
	return true


# ══════════════════════════════════════════════════════════════════════════════

func push_undo() -> void:
	undo_stack.append({
		"gs": Cards.clone_state(gs),
		"moves": moves,
		"score": score,
		"tp_streak": tp_streak,
	})
	if undo_stack.size() > MAX_UNDO_STACK:
		undo_stack.pop_front()


func undos_remaining() -> int:
	return maxi(0, GameData.UNDOS_PER_FLOOR - floor_undos_used) + bonus_undos


func undo_move() -> bool:
	if undo_stack.is_empty():
		return false
	if undos_remaining() <= 0:
		toast.emit(Locale.t("No undos left this floor!"))
		return false
	var prev: Dictionary = undo_stack.pop_back()
	var now := gs
	gs = prev["gs"]
	ItemEffects.carry_floor_flags(now, gs)
	moves = int(prev["moves"])
	score = int(prev["score"])
	tp_streak = int(prev.get("tp_streak", 0))
	win_overlay = false
	if bonus_undos > 0:
		bonus_undos -= 1
	else:
		floor_undos_used += 1
	state_changed.emit()
	return true


# ══════════════════════════════════════════════════════════════════════════════
#  Timer
# ══════════════════════════════════════════════════════════════════════════════

func start_timer() -> void:
	if _timer_running:
		return
	_timer_start = Time.get_ticks_msec() - _timer_elapsed
	_timer_running = true


func stop_timer() -> void:
	if not _timer_running:
		return
	_timer_elapsed = Time.get_ticks_msec() - _timer_start
	_timer_running = false


func get_elapsed_seconds() -> float:
	if _timer_running:
		return (Time.get_ticks_msec() - _timer_start) / 1000.0
	return _timer_elapsed / 1000.0


func format_elapsed() -> String:
	var total := int(get_elapsed_seconds())
	@warning_ignore("integer_division")
	return "%d:%02d" % [total / 60, total % 60]


# ══════════════════════════════════════════════════════════════════════════════
#  Persistence
# ══════════════════════════════════════════════════════════════════════════════

func to_snapshot() -> Dictionary:
	return {
		"screen": screen,
		"lives": lives,
		"floor": floor_index,
		"choices": choices,
		"done": done,
		"gtype": gtype,
		"gs": gs,
		"score": score,
		"score_log": score_log,
		"tp_streak": tp_streak,
		"gold": gold,
		"inventory": inventory,
		"shop_items": shop_items,
		"shop_gold_earned": shop_gold_earned,
		"shop_gold_breakdown": shop_gold_breakdown,
		"patron": patron,
		"floor_start_lives": floor_start_lives,
		"floor_undos_used": floor_undos_used,
		"floor_start_score": floor_start_score,
		"bonus_undos": bonus_undos,
		"extra_freecell": extra_freecell,
		"secret_offer": secret_offer,
		"secret_floor": secret_floor,
		"elapsed": get_elapsed_seconds(),
	}


## Restores a saved run. Missing keys fall back to defaults so a save from an
## older build still loads — the web build did the same via fillSaveDefaults.
func from_snapshot(snap: Dictionary) -> void:
	screen = snap.get("screen", "map")
	lives = int(snap.get("lives", GameData.STARTING_LIVES))
	floor_index = int(snap.get("floor", 0))
	choices = snap.get("choices", [])
	if choices.is_empty():
		choices = GameData.generate_choices()
	done = snap.get("done", [])
	gtype = snap.get("gtype", "")
	gs = snap.get("gs", {})
	Cards.assign_uids(gs)
	score = int(snap.get("score", 0))
	score_log = snap.get("score_log", [])
	tp_streak = int(snap.get("tp_streak", 0))
	gold = int(snap.get("gold", 0))
	inventory = snap.get("inventory", [])
	shop_items = snap.get("shop_items", [])
	shop_gold_earned = int(snap.get("shop_gold_earned", 0))
	shop_gold_breakdown = snap.get("shop_gold_breakdown", [])
	patron = snap.get("patron", "johndee")
	floor_start_lives = int(snap.get("floor_start_lives", lives))
	floor_undos_used = int(snap.get("floor_undos_used", 0))
	floor_start_score = int(snap.get("floor_start_score", score))
	bonus_undos = int(snap.get("bonus_undos", 0))
	extra_freecell = bool(snap.get("extra_freecell", false))
	secret_offer = bool(snap.get("secret_offer", false))
	secret_floor = bool(snap.get("secret_floor", false))
	undo_stack = []
	moves = 0
	win_overlay = false
	floor_start_time = Time.get_ticks_msec()
	_timer_elapsed = int(float(snap.get("elapsed", 0.0)) * 1000.0)
	_timer_running = false
	state_changed.emit()


func _persist() -> void:
	# The undo stack is deliberately not saved: it can be large and a resumed
	# run starting with a clean history is the same choice the web build made.
	SaveManager.store_run(to_snapshot())
