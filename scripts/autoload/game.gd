## The game loop state machine (autoload "Game"). Port of the Unity GameManager.
##
##   MAIN_MENU → [starter Lexicon pick] → DRAWING → PLACEMENT → SCORING
##   (during PLACEMENT, the ink spreads after every other play)
##        → pass: SHOP → UPGRADE → next blind (DRAWING)
##        → fail: lose a Draft → retry the same blind, or GAME_OVER
##   Clearing the last Exam of the last Chapter → VICTORY
##
## The tutorial is a one-round run with `tutorial` set: Tutorial fixes the hand and ink and
## says which moves are allowed; finishing it emits tutorial_finished instead of going on
## to the shop.
##
## The UI listens to the signals below and calls the public methods; all rules live here
## and in scripts/core.
extends Node

signal state_changed(state: int)
signal board_changed
signal hand_changed
signal hud_changed
signal message(text: String, is_error: bool)
signal boss_preview_requested
signal progression_requested(rewards: Dictionary)
signal life_lost(remaining: int)
signal play_committed(cells: Array[Vector2i])
signal ink_spread(cells: Array[Vector2i])
signal tutorial_changed
signal tutorial_finished

var state: int = GameData.State.MAIN_MENU
var run := RunState.new()
var board := Board.new()
var hand := Hand.new()
var shop := Shop.new()
var run_active: bool = false
var tutorial: Tutorial = null              ## set while the practice round is running

## Scoring results for the round that just ended (read by the scoring screen).
var last_result: Scorer.Result = null
var last_ink_summary: Dictionary = {"sealed": 0, "open": 0}
var score_before_round: int = 0

## Upgrade screen options (Lexicon ids).
var upgrade_options: Array[String] = []

## Run summary from Meta for the end screen.
var last_run_summary: Dictionary = {}

## Previous board radius when the board just grew — the board view flashes the new ring.
var pending_flash_radius: int = -1

# Placement-phase UI state shared by the board and hand views
var selected_tile: Tile = null
var redraw_mode: bool = false
var redraw_selection: Array[Tile] = []
var lifted_tile: Tile = null              ## tile picked up from the board by a drag
var lifted_from: Vector2i = Vector2i(-1, -1)

# Words validated by each play this round, keyed by Word.key(); used to re-score
# words that were later extended (CAT played, then S added to make CATS).
var _round_played: Dictionary = {}
var _bingo_this_round: bool = false
var _boss_preview_shown: bool = false
var ink_countdown: int = 0                ## Plays until the ink next spreads (1 = after the next play)


func change_state(new_state: int) -> void:
	state = new_state
	state_changed.emit(new_state)
	hud_changed.emit()


# ── Run lifecycle ─────────────────────────────────────────────────────────────
func start_run(mode_id: String, edition: int = 0) -> void:
	var mode := GameData.mode(mode_id)
	if mode.is_empty():
		mode = GameData.mode("standard")
	tutorial = null
	run = RunState.new()
	run.start(mode, edition, Meta.gold_bonus(), Meta.hand_bonus(), Meta.research_bonuses())
	run_active = true
	_boss_preview_shown = false
	pending_flash_radius = -1
	last_result = null
	if run.is_starter_pick:
		_enter_upgrade()
	else:
		_enter_drawing()


func restart_run() -> void:
	start_run(str(run.mode.get("id", "standard")), run.edition)


func quit_to_menu() -> void:
	run_active = false
	tutorial = null
	change_state(GameData.State.MAIN_MENU)


# ── Tutorial ──────────────────────────────────────────────────────────────────
## Starts the practice round: Standard rules with no meta bonuses, one set Lexicon and a
## low target. Tutorial deals the fixed hand and ink in _enter_drawing.
func start_tutorial() -> void:
	Meta.set_tutorial_seen()
	run = RunState.new()
	run.start(GameData.mode("standard"), 0, 0, 0, {})
	run.is_starter_pick = false
	run.add_lexicon(Tutorial.LEXICON)
	run.target_override = Tutorial.TARGET
	tutorial = Tutorial.new()
	run_active = true
	_boss_preview_shown = false
	pending_flash_radius = -1
	last_result = null
	_enter_drawing()
	tutorial_changed.emit()


## The coach's NEXT button.
func tutorial_next() -> void:
	if tutorial == null or tutorial.wait() != "next":
		return
	_tutorial_advance()


func skip_tutorial() -> void:
	if tutorial != null:
		quit_to_menu()


func _tutorial_advance() -> void:
	tutorial.advance()
	tutorial_changed.emit()
	board_changed.emit()
	hand_changed.emit()


## Can `tile` go on `p` right now? The board's rules, and in the tutorial only the
## current step's ghost squares.
func can_place(p: Vector2i, tile: Tile) -> bool:
	if not board.can_place(p, tile):
		return false
	return tutorial == null or tutorial.can_place(p, tile)


func _finish_run(won: bool) -> void:
	run_active = false
	last_run_summary = Meta.on_run_completed(won, run)
	change_state(GameData.State.VICTORY if won else GameData.State.GAME_OVER)


# ── Round setup ───────────────────────────────────────────────────────────────
func _enter_drawing() -> void:
	_round_played.clear()
	_bingo_this_round = false
	selected_tile = null
	redraw_mode = false
	redraw_selection.clear()
	lifted_tile = null

	run.score = 0
	if run.boost_pct > 0:
		run.score = roundi(run.current_target() * run.boost_pct / 100.0)
		run.boost_pct = 0
	board.reset(run.radius, run.boss_modifier() == GameData.Boss.RARE_TILES_LOCKED)
	board.seed_ink(run.ink_blots())
	# Ellipsis skips the round's first spread.
	ink_countdown = run.ink_interval() * (2 if run.has_lexicon("ellipsis") else 1)
	hand.init_round(run.hand_size, run.bonus_redraws)
	if tutorial != null:
		tutorial.setup_round(board, hand)

	if run.is_boss() and not _boss_preview_shown:
		_boss_preview_shown = true
		change_state(GameData.State.DRAWING)
		boss_preview_requested.emit()
		return
	change_state(GameData.State.PLACEMENT)
	if run.score > 0:
		message.emit("Head Start: round begins with %d points." % run.score, false)


func proceed_from_boss_preview() -> void:
	if state == GameData.State.DRAWING:
		change_state(GameData.State.PLACEMENT)


func proceed_from_progression() -> void:
	_enter_drawing()


# ── Placement ─────────────────────────────────────────────────────────────────
func can_interact() -> bool:
	return state == GameData.State.PLACEMENT


func redraw_cost() -> int:
	return 2 if run.boss_modifier() == GameData.Boss.DOUBLE_REDRAW_COST else 1


## Chip value shown on a tile right now (Exam: vowels are worth 0).
func display_chips(letter: String) -> int:
	if run.boss_modifier() == GameData.Boss.VOWELS_WORTH_ZERO and GameData.is_vowel(letter):
		return 0
	return run.chips_for(letter)


func select_tile(tile: Tile) -> void:
	if not can_interact():
		return
	if redraw_mode:
		toggle_redraw_tile(tile)
		return
	selected_tile = null if selected_tile == tile else tile
	hand_changed.emit()
	board_changed.emit()


func place_from_hand(tile: Tile, p: Vector2i) -> bool:
	if not can_interact() or redraw_mode or not hand.has(tile):
		return false
	if not can_place(p, tile) or not board.place(p, tile):
		return false
	hand.remove(tile)
	if selected_tile == tile:
		selected_tile = null
	GameAudio.play_place()
	board_changed.emit()
	hand_changed.emit()
	return true


## Pick up an unsubmitted tile from the board (start of a drag).
func lift_turn_tile(p: Vector2i) -> Tile:
	if not can_interact() or redraw_mode or lifted_tile != null:
		return null
	var tile := board.remove_turn_tile(p)
	if tile == null:
		return null
	lifted_tile = tile
	lifted_from = p
	board_changed.emit()
	return tile


## Drop the lifted tile on another board cell.
func drop_lifted(tile: Tile, p: Vector2i) -> bool:
	if tile == null or tile != lifted_tile:
		return false
	if not can_place(p, tile) or not board.place(p, tile):
		return false
	lifted_tile = null
	GameAudio.play_place()
	board_changed.emit()
	return true


## Drop the lifted tile back into the hand.
func return_lifted_to_hand(tile: Tile) -> void:
	if tile == null or tile != lifted_tile:
		return
	lifted_tile = null
	hand.add(tile)
	hand_changed.emit()
	board_changed.emit()


## Drag ended without a valid drop: put the lifted tile back where it came from.
func cancel_lift() -> void:
	if lifted_tile == null:
		return
	var tile := lifted_tile
	lifted_tile = null
	if not board.place(lifted_from, tile):
		hand.add(tile)
	board_changed.emit()
	hand_changed.emit()


## Move a hand tile to a new position in the hand (drag-to-reorder).
func reorder_hand(tile: Tile, index: int) -> void:
	if not hand.has(tile):
		return
	hand.tiles.erase(tile)
	hand.tiles.insert(clampi(index, 0, hand.tiles.size()), tile)
	hand_changed.emit()


func recall_tile(p: Vector2i) -> void:
	if not can_interact():
		return
	var tile := board.remove_turn_tile(p)
	if tile != null:
		hand.add(tile)
		board_changed.emit()
		hand_changed.emit()


func recall_all() -> void:
	if not board.has_turn_tiles():
		return
	for tile: Tile in board.rollback_turn():
		hand.add(tile)
	board_changed.emit()
	hand_changed.emit()


func submit_play() -> void:
	if not can_interact() or redraw_mode:
		return
	if not board.has_turn_tiles():
		message.emit("Drag tiles from your hand onto the board first.", true)
		return
	if hand.plays_remaining <= 0:
		return
	if tutorial != null and not tutorial.can_submit(board):
		message.emit("Place the outlined letters first.", true)
		return
	var shape_error := board.check_turn_shape()
	if shape_error != "":
		message.emit(shape_error, true)
		return
	var new_words := board.words_touching_turn()
	if new_words.is_empty():
		message.emit("Your tiles must form a word of at least 2 letters.", true)
		return
	var bad := PackedStringArray()
	for w: Word in new_words:
		if not WordList.is_valid(w.text):
			bad.append(w.text.to_upper())
	if not bad.is_empty():
		message.emit("Not in the dictionary: %s" % ", ".join(bad), true)
		return

	# Valid play: lock it in, remember its words, draw replacements.
	if board.turn_cells.size() >= GameData.BINGO_TILES or hand.tiles.is_empty():
		_bingo_this_round = true
	var played := PackedStringArray()
	for w: Word in new_words:
		_round_played[w.key()] = w
		played.append(w.text.to_upper())
	var placed_cells: Array[Vector2i] = board.turn_cells.duplicate()
	board.commit_turn()
	var spread := next_spread()
	ink_countdown -= 1
	if ink_countdown <= 0:
		ink_countdown = run.ink_interval()
	board.add_ink(spread)
	hand.plays_remaining -= 1
	hand.draw_to(run.hand_size)
	selected_tile = null
	var note := "Played %s" % ", ".join(played)
	if not spread.is_empty():
		note += ".  The ink spreads."
	elif ink_countdown == 1:
		note += ".  The ink spreads after your next play."
	else:
		note += ".  The ink spreads in %d plays." % ink_countdown
	message.emit(note, false)
	GameAudio.play_place(1.25)
	board_changed.emit()
	hand_changed.emit()
	hud_changed.emit()
	play_committed.emit(placed_cells)
	if not spread.is_empty():
		ink_spread.emit(spread)
	if tutorial != null:
		_tutorial_advance()
	if hand.plays_remaining <= 0:
		end_round()


func end_round() -> void:
	if not can_interact():
		return
	if tutorial != null and tutorial.wait() != "end_round":
		return
	_exit_redraw_mode()
	recall_all()
	selected_tile = null
	var outcome := evaluate_round()
	last_result = outcome["result"]
	last_ink_summary = ink_summary(outcome["ink"])
	score_before_round = run.score
	for ws: Scorer.WordScore in last_result.words:
		run.register_scored_word(ws.text, ws.score)
	run.score += last_result.total
	if tutorial != null:
		tutorial.advance()
	change_state(GameData.State.SCORING)
	if tutorial != null:
		tutorial_changed.emit()


# ── Ink ───────────────────────────────────────────────────────────────────────
## Does the ink spread when the next play is made?
func spreads_after_next_play() -> bool:
	return ink_countdown <= 1


## The cells the ink will take at its next spread (whenever that is), with the board as
## it is now.
func upcoming_spread() -> Array[Vector2i]:
	return board.ink_spread_plan(run.ink_speed())


## The cells the ink will take after the next play: none if it isn't due to spread.
func next_spread() -> Array[Vector2i]:
	if not spreads_after_next_play():
		return []
	return upcoming_spread()


## "every play" or "every other play", for rule text.
func ink_cadence_text() -> String:
	return "every play" if run.ink_interval() == 1 else "every other play"


## The ink as it will be scored: after this play's spread if tiles are waiting to be
## played and the ink is due, otherwise as it is now (ending the round doesn't spread it).
## {"telegraph": next spread's cells, "imminent": true if that spread follows the next
##  play, "projected": cells counted as ink for scoring on top of the board's ink,
##  "blots": Board.blots(projected), "cell_blot": {cell: blot index}}
func ink_preview() -> Dictionary:
	var telegraph := upcoming_spread()
	var imminent := spreads_after_next_play()
	var projected: Array[Vector2i] = []
	if board.has_turn_tiles() and imminent:
		projected = telegraph
	var blots := board.blots(projected)
	var cell_blot := {}
	for i in blots.size():
		for c: Vector2i in blots[i]["cells"]:
			cell_blot[c] = i
	return {"telegraph": telegraph, "imminent": imminent, "projected": projected,
		"blots": blots, "cell_blot": cell_blot}


## {"sealed": n, "open": n} for an ink preview. Indelible ink never counts as sealed.
func ink_summary(preview: Dictionary) -> Dictionary:
	var sealed := 0
	var total := 0
	for b: Dictionary in preview["blots"]:
		total += 1
		if bool(b["sealed"]) and run.boss_modifier() != GameData.Boss.INDELIBLE:
			sealed += 1
	return {"sealed": sealed, "open": total - sealed}


# ── Scoring ───────────────────────────────────────────────────────────────────
## Does `text` count toward score under the current Exam rule?
func word_counts(text: String) -> bool:
	if not WordList.is_valid(text):
		return false
	var boss := run.boss_modifier()
	if boss == GameData.Boss.NO_SHORT_WORDS and text.length() <= 3:
		return false
	if boss == GameData.Boss.RARE_TILES_LOCKED:
		for ch in text:
			if GameData.is_rare(ch):
				return false
	return true


## Scores everything currently on the board (including unsubmitted tiles, for the live
## preview) plus earlier-play words that were since extended, with the ink as
## `ink_preview` projects it.
## Returns {"result": Scorer.Result, "invalid": Array[Word], "extended": Dictionary(key→true),
##          "ink": ink_preview()}
func evaluate_round() -> Dictionary:
	var board_words := board.get_all_words()
	var valid_board: Array[Word] = []
	var invalid: Array[Word] = []
	var on_board := {}
	for w: Word in board_words:
		on_board[w.key()] = true
		if word_counts(w.text):
			valid_board.append(w)
		else:
			invalid.append(w)

	var scored: Array[Word] = []
	scored.append_array(valid_board)
	var extended := {}
	for key: String in _round_played:
		if on_board.has(key):
			continue
		var w: Word = _round_played[key]
		if word_counts(w.text):
			scored.append(w)
			extended[key] = true

	var bingo := _bingo_this_round or board.turn_cells.size() >= GameData.BINGO_TILES
	var ink := ink_preview()
	var result := Scorer.score_words(scored, valid_board, board, run, run.boss_modifier(), bingo, ink)
	return {"result": result, "invalid": invalid, "extended": extended, "ink": ink}


func on_scoring_complete() -> void:
	if state != GameData.State.SCORING:
		return
	if tutorial != null:
		# The practice round ends here; main offers a real run or the menu.
		run_active = false
		tutorial_finished.emit()
		return
	if run.score >= run.current_target():
		# Passing the final Exam wins the run straight away (no shop or pick first).
		if run.is_boss() and not run.infinite and run.ante >= run.max_antes:
			run.exams_cleared += 1
			_finish_run(true)
			return
		if bool(run.mode["no_shop"]):
			_enter_upgrade()
		else:
			run.earn_gold(run.current_gold_reward())
			_enter_shop()
	else:
		run.lose_life()
		life_lost.emit(run.lives)
		if run.lives <= 0:
			_finish_run(false)
		else:
			_enter_drawing()


# ── Redraw (Reshuffle) ────────────────────────────────────────────────────────
func toggle_redraw_mode() -> void:
	if not can_interact():
		return
	if tutorial != null:
		message.emit("Reshuffling is off in the practice round.", true)
		return
	if redraw_mode:
		_exit_redraw_mode()
	elif hand.redraws_remaining < redraw_cost():
		message.emit("No reshuffles left this round.", true)
		return
	else:
		recall_all()
		selected_tile = null
		redraw_mode = true
		redraw_selection.clear()
	hand_changed.emit()
	hud_changed.emit()


func toggle_redraw_tile(tile: Tile) -> void:
	if not redraw_mode or not hand.has(tile):
		return
	if redraw_selection.has(tile):
		redraw_selection.erase(tile)
	else:
		redraw_selection.append(tile)
	hand_changed.emit()


func confirm_redraw() -> void:
	if not redraw_mode:
		return
	if redraw_selection.is_empty():
		message.emit("Click the tiles you want to swap out.", true)
		return
	hand.redraw(redraw_selection.duplicate(), redraw_cost(), run.hand_size)
	_exit_redraw_mode()
	hand_changed.emit()
	hud_changed.emit()


func _exit_redraw_mode() -> void:
	redraw_mode = false
	redraw_selection.clear()


# ── Shop ──────────────────────────────────────────────────────────────────────
func _enter_shop() -> void:
	shop.generate(run,
		GameData.SHOP_LEXICON_SLOTS + Meta.lexicon_slot_bonus(),
		GameData.SHOP_MISC_SLOTS + Meta.misc_slot_bonus(),
		Meta.highest_tier())
	change_state(GameData.State.SHOP)


func buy(item: Dictionary) -> bool:
	if state != GameData.State.SHOP:
		return false
	var ok := shop.purchase(item, run)
	if ok:
		GameAudio.play_place(0.8)
		hud_changed.emit()
	return ok


func sell_lexicon(id: String) -> void:
	run.sell_lexicon(id)
	hud_changed.emit()


func leave_shop() -> void:
	if state == GameData.State.SHOP:
		_enter_upgrade()


# ── Upgrade (free Lexicon pick) ───────────────────────────────────────────────
func _enter_upgrade() -> void:
	if bool(run.mode["no_upgrades"]) and not run.is_starter_pick:
		advance_blind()
		return
	var available: Array[String] = []
	for lex: Dictionary in GameData.LEXICONS:
		var id := str(lex["id"])
		if Meta.is_discovered(id) and not run.has_lexicon(id):
			available.append(id)
	available.shuffle()
	upgrade_options.clear()
	for i in mini(3 + Meta.upgrade_choice_bonus(), available.size()):
		upgrade_options.append(available[i])
	if upgrade_options.is_empty():
		advance_blind()
		return
	change_state(GameData.State.UPGRADE)


func choose_upgrade(id: String) -> void:
	if state != GameData.State.UPGRADE or not upgrade_options.has(id):
		return
	run.add_lexicon(id)
	advance_blind()


func skip_upgrade() -> void:
	if state == GameData.State.UPGRADE and not run.is_starter_pick:
		advance_blind()


## Moves to the next blind (after Upgrade, or straight after the Shop in no-upgrade modes).
func advance_blind() -> void:
	if run.is_starter_pick:
		run.is_starter_pick = false
		_enter_drawing()
		return
	var was_exam := run.is_boss()
	_boss_preview_shown = false
	if not run.advance_blind():
		_finish_run(true)
		return
	if was_exam:
		var rewards := run.on_exam_cleared()
		if bool(rewards["board_expanded"]):
			pending_flash_radius = int(rewards["prev_radius"])
		progression_requested.emit(rewards)
		return
	_enter_drawing()
