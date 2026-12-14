## Headless smoke test: boots the real UI, then plays through runs via the Game API so
## every screen, dialog and scoring path executes at least once.
##
##   godot --headless --path . res://tests/smoke_test.tscn
##
## Prints "SMOKE TEST PASSED" and exits 0, or prints the failures and exits 1.
## Script errors raised along the way show up in the log as "SCRIPT ERROR".
extends Node

const TEST_SAVE := "user://smoke_test_progress.json"

var _failures: PackedStringArray = PackedStringArray()
var _main: Control


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	seed(12345)
	# Never touch the player's real progress.
	Meta.use_save_file(TEST_SAVE)
	Meta.reset_progress()
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(_main)
	await _frames(5)

	print("- ink rules")
	_ink_rules()
	print("- menu pages")
	await _visit_menu_pages()
	print("- standard run to victory")
	await _play_standard_run_to_victory()
	print("- losing a quick run")
	await _lose_a_run()
	print("- scoring with every Lexicon")
	await _all_lexicons_score()
	print("- one round in every mode")
	await _play_every_mode()
	print("- ink cadence: every other play, Ellipsis, Flood")
	await _ink_cadence()

	Game.quit_to_menu()
	await _frames(3)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	# Stop playback so streams are released before exit (keeps the log free of leak warnings).
	for player in GameAudio.find_children("*", "AudioStreamPlayer", true, false):
		(player as AudioStreamPlayer).stop()
		(player as AudioStreamPlayer).stream = null
	# The audio server releases finished playbacks a little later.
	await get_tree().create_timer(0.3).timeout
	if _failures.is_empty():
		print("SMOKE TEST PASSED")
		get_tree().quit(0)
	else:
		for f in _failures:
			printerr("FAIL: ", f)
		print("SMOKE TEST FAILED (%d)" % _failures.size())
		get_tree().quit(1)


# ── Helpers ───────────────────────────────────────────────────────────────────
func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _check(cond: bool, what: String) -> void:
	if not cond:
		_failures.append(what)


func _find(type_name: String, node: Node = null) -> Node:
	if node == null:
		node = _main
	for c in node.get_children():
		var s: Script = c.get_script()
		if s != null and s.get_global_name() == type_name:
			return c
		var found := _find(type_name, c)
		if found != null:
			return found
	return null


func _modal_count() -> int:
	var host := get_tree().get_first_node_in_group("modal_host")
	var n := 0
	for c in host.get_children():
		if not c.is_queued_for_deletion():
			n += 1
	return n


## Finds a dictionary word (2-5 letters) that can be spelled from the hand.
## Tiles from `tiles` that spell a word after `prefix` (a letter already on the board).
func _find_word(tiles: Array[Tile], prefix: String = "") -> Array[Tile]:
	var best: Array[Tile] = []
	for length in [5, 4, 3, 2]:
		if length <= prefix.length():
			continue
		var result := _search(tiles, [], length - prefix.length(), prefix)
		if not result.is_empty():
			return result
	return best


func _search(pool: Array[Tile], picked: Array[Tile], length: int, prefix: String = "") -> Array[Tile]:
	if picked.size() == length:
		var w := prefix
		for t in picked:
			w += t.letter
		if WordList.is_valid(w) and not (Game.board.rare_locked and _has_rare(w)):
			return picked
		return []
	var seen := {}
	for t in pool:
		if seen.has(t.letter):
			continue
		seen[t.letter] = true
		var rest: Array[Tile] = pool.duplicate()
		rest.erase(t)
		var next: Array[Tile] = picked.duplicate()
		next.append(t)
		var r := _search(rest, next, length, prefix)
		if not r.is_empty():
			return r
	return []


func _has_rare(w: String) -> bool:
	for ch in w:
		if GameData.is_rare(ch):
			return true
	return false


## Places a word from the hand through the centre (first play), or (later plays) a word
## down from a letter of the centre row that starts with that letter, and submits it.
func _play_a_word() -> bool:
	var word: Array[Tile] = []
	var start := Vector2i(Board.CENTER.x - 1, Board.CENTER.y)
	if Game.board.has_committed_tiles():
		var down := Vector2i(0, 1)
		for x in range(Board.CENTER.x - 4, Board.CENTER.x + 5):
			var p := Vector2i(x, Board.CENTER.y)
			var tile := Game.board.get_tile(p)
			if tile == null or Game.board.is_occupied(p + down) or Game.board.is_occupied(p - down) \
					or Game.board.is_occupied(p + down + Vector2i.LEFT) \
					or Game.board.is_occupied(p + down + Vector2i.RIGHT):
				continue
			word = _find_word(Game.hand.tiles, tile.letter)
			if not word.is_empty():
				start = p + down
				break
		if word.is_empty():
			return false
		for i in word.size():
			if not Game.place_from_hand(word[i], start + Vector2i(0, i)):
				Game.recall_all()
				return false
	else:
		word = _find_word(Game.hand.tiles)
		if word.is_empty():
			return false
		for i in word.size():
			if not Game.place_from_hand(word[i], start + Vector2i(i, 0)):
				Game.recall_all()
				return false
	var plays_before := Game.hand.plays_remaining
	var ink_before := Game.board.ink_cells().size()
	var spread := Game.next_spread().size()
	Game.submit_play()
	await _frames(2)
	if Game.hand.plays_remaining == plays_before:
		Game.recall_all()   # rejected (e.g. side words not in the dictionary)
		return false
	_check(Game.board.ink_cells().size() == ink_before + spread,
		"ink should grow by the previewed spread (%d + %d, got %d)" % [ink_before, spread, Game.board.ink_cells().size()])
	return true


func _finish_scoring() -> void:
	await _frames(2)
	_check(Game.state == GameData.State.SCORING, "expected SCORING, got %d" % Game.state)
	var screen := _find("ScoringScreen")
	_check(screen != null, "scoring screen missing")
	if screen != null:
		screen.set("_fast", true)
		for i in 200:
			if bool(screen.get("_done")):
				break
			await _frames(1)
		_check(bool(screen.get("_done")), "scoring animation never finished")
		screen.call("_on_continue")
	await _frames(3)


# ── Scenarios ─────────────────────────────────────────────────────────────────
func _visit_menu_pages() -> void:
	var menu := _find("MainMenu")
	_check(menu != null, "main menu missing")
	for page in ["modes", "scholars", "index", "howto", "settings", "landing"]:
		menu.call("show_page", page)
		await _frames(2)


## Plays a real word each round, then tops the score up so every blind passes.
func _play_standard_run_to_victory() -> void:
	Game.start_run("standard")
	await _frames(3)
	_check(Game.state == GameData.State.UPGRADE, "standard run should start with the starter pick")
	_check(_find("UpgradeScreen") != null, "upgrade screen missing")
	Game.choose_upgrade(Game.upgrade_options[0])
	await _frames(3)

	var rounds := 0
	while Game.run_active and rounds < 40:
		rounds += 1
		if Game.state == GameData.State.DRAWING:
			_check(_modal_count() == 1, "Exam preview should be open")
			Game.proceed_from_boss_preview()
			await _frames(2)
		_check(Game.state == GameData.State.PLACEMENT, "expected PLACEMENT, got %d" % Game.state)
		_check(_find("GameScreen") != null, "game screen missing")
		_check(Game.board.ink_cells().size() == Game.run.ink_blots(),
			"round %d should start with %d blots, got %d" % [rounds, Game.run.ink_blots(), Game.board.ink_cells().size()])

		# Exercise placement helpers on the first round
		if rounds == 1:
			await _exercise_placement()

		var played := await _play_a_word()
		_check(played or rounds > 1, "could not play a word in the first round")
		if played and Game.hand.plays_remaining > 0:
			await _play_a_word()

		# Ensure the blind passes so the whole run is covered.
		if Game.state == GameData.State.PLACEMENT:
			var preview: Dictionary = Game.evaluate_round()
			var projected: int = Game.run.score + (preview["result"] as Scorer.Result).total
			if projected < Game.run.current_target():
				Game.run.score += Game.run.current_target() - projected
			Game.end_round()
		await _finish_scoring()

		if Game.state == GameData.State.SHOP:
			_check(_find("ShopScreen") != null, "shop screen missing")
			Game.run.gold += 20
			Game.hud_changed.emit()
			await _frames(2)
			for item: Dictionary in Game.shop.items.duplicate():
				if Game.shop.blocked_reason(item, Game.run) == "":
					Game.buy(item)
					await _frames(2)
			if Game.run.lexicons.size() >= 2:
				Game.sell_lexicon(Game.run.lexicons[0])
				await _frames(2)
			Game.leave_shop()
			await _frames(3)
		if Game.state == GameData.State.UPGRADE:
			if Game.run.can_add_lexicon() and not Game.upgrade_options.is_empty():
				Game.choose_upgrade(Game.upgrade_options[0])
			else:
				Game.skip_upgrade()
			await _frames(3)
		if _modal_count() > 0 and Game.state != GameData.State.DRAWING:
			# Chapter-cleared dialog
			Game.proceed_from_progression()
			for c in get_tree().get_first_node_in_group("modal_host").get_children():
				UIKit.close_modal(c)
			await _frames(3)

	print("  rounds %d, unique words %d, best %s (%d), lexicons %s, folios +%d" % [rounds,
		Game.run.total_words_scored, Game.run.best_word, Game.run.highest_word_score, Game.run.lexicons,
		int(Game.last_run_summary.get("folios", 0))])
	_check(Game.state == GameData.State.VICTORY, "standard run should end in VICTORY (state %d)" % Game.state)
	_check(_find("EndScreen") != null, "end screen missing")
	_check(Game.run.exams_cleared == 6, "6 exams should be cleared, got %d" % Game.run.exams_cleared)
	_check(Game.board.radius == 8, "board should be fully grown")
	_check(Game.run.hand_size == mini(10 + 5, GameData.MAX_HAND_SIZE), "hand grows with each Exam (got %d)" % Game.run.hand_size)
	await _frames(3)


func _exercise_placement() -> void:
	var t: Tile = Game.hand.tiles[0]
	Game.select_tile(t)
	_check(Game.selected_tile == t, "select_tile")
	Game.select_tile(t)
	_check(Game.selected_tile == null, "deselect")
	_check(Game.place_from_hand(t, Board.CENTER), "place on centre")
	var lifted := Game.lift_turn_tile(Board.CENTER)
	_check(lifted == t, "lift")
	_check(Game.drop_lifted(t, Board.CENTER + Vector2i(1, 0)), "drop lifted")
	Game.lift_turn_tile(Board.CENTER + Vector2i(1, 0))
	Game.cancel_lift()
	_check(Game.board.get_tile(Board.CENTER + Vector2i(1, 0)) == t, "cancel lift returns tile")
	Game.lift_turn_tile(Board.CENTER + Vector2i(1, 0))
	Game.return_lifted_to_hand(t)
	_check(Game.hand.has(t), "return lifted to hand")
	Game.reorder_hand(t, 0)
	_check(Game.hand.tiles[0] == t, "reorder hand")
	Game.place_from_hand(t, Board.CENTER)
	Game.submit_play()   # single tile: should be rejected, not crash
	Game.recall_all()
	_check(not Game.board.has_turn_tiles(), "recall all")
	# Reshuffle
	var redraws := Game.hand.redraws_remaining
	Game.toggle_redraw_mode()
	Game.toggle_redraw_tile(Game.hand.tiles[0])
	Game.toggle_redraw_tile(Game.hand.tiles[1])
	Game.confirm_redraw()
	_check(Game.hand.redraws_remaining == redraws - 1, "reshuffle spends a charge")
	_check(Game.hand.tiles.size() == Game.run.hand_size, "hand refilled after reshuffle")
	# Pause menu opens and closes
	var bar := _find("RunTopBar")
	bar.call("open_pause_menu")
	await _frames(2)
	_check(_modal_count() == 1, "pause menu open")
	UIKit.close_modal(bar.get("_pause_overlay"))
	await _frames(2)
	await _frames(2)


## Board and scorer checks on hand-built positions (no UI).
func _ink_rules() -> void:
	var c := Board.CENTER
	var b := Board.new()
	b.reset(6)
	_check(b.open_span() == 13, "board starts 13x13")
	# CRANE across the centre.
	for i in 5:
		b.place(c + Vector2i(i - 2, 0), Tile.new("crane"[i]))
	b.commit_turn()

	# A blot on the centre row creeps straight in and seals against the word.
	b.set_ink(c + Vector2i(6, 0))
	var plan := b.ink_spread_plan(1)
	_check(plan.size() == 1 and plan[0] == c + Vector2i(5, 0), "ink creeps toward the centre: %s" % [plan])
	b.add_ink(plan)
	_check(not bool(b.blots()[0]["sealed"]), "blot should still be open")
	b.add_ink(b.ink_spread_plan(2))
	var blots := b.blots()
	_check(blots.size() == 1 and bool(blots[0]["sealed"]), "blot should seal against the word")
	_check(b.ink_spread_plan(3).is_empty(), "a sealed blot doesn't spread")
	_check(not b.can_place(c + Vector2i(3, 0), Tile.new("s")), "no tiles on ink")

	# An off-axis blot takes the open cell nearest the centre.
	var b2 := Board.new()
	b2.reset(6)
	b2.set_ink(c + Vector2i(5, 3))
	var p2 := b2.ink_spread_plan(1)
	_check(p2.size() == 1 and p2[0] == c + Vector2i(4, 3), "off-axis ink heads for the centre: %s" % [p2])
	_check(b2.ink_spread_plan(0).is_empty(), "speed 0 means no spread")

	# Scoring: CRANE (12 chips with C=3) sits on the centre DW. The row blot is sealed.
	var run := RunState.new()
	run.start(GameData.mode("standard"), 0, 0, 0, {})
	var word: Word = null
	for w: Word in b.get_all_words():
		if w.text == "crane":
			word = w
	_check(word != null, "CRANE on the board")
	if word == null:
		return
	var words: Array[Word] = [word]
	var plain := Scorer.score_words(words, words, b, run, GameData.Boss.NONE, false).words[0].score
	_check(plain == 7 * 2, "CRANE without ink scores 14, got %d" % plain)
	var sealed := Scorer.score_words(words, words, b, run, GameData.Boss.NONE, false, _ink_of(b)).words[0]
	_check(sealed.seals == 1 and not sealed.smudged and sealed.score == 28, "sealed blot doubles: %d" % sealed.score)
	# An open blot under the C smudges the word as well (×2 then ×½).
	b.set_ink(c + Vector2i(-2, 1))
	var both := Scorer.score_words(words, words, b, run, GameData.Boss.NONE, false, _ink_of(b)).words[0]
	_check(both.seals == 1 and both.smudged and both.score == 14, "sealed and smudged: %d" % both.score)
	var indelible := Scorer.score_words(words, words, b, run, GameData.Boss.INDELIBLE, false, _ink_of(b)).words[0]
	_check(indelible.seals == 0 and indelible.smudged and indelible.score == 7, "indelible ink smudges: %d" % indelible.score)
	b.set_ink(c + Vector2i(-2, 1), false)
	run.lexicons.assign(["blotter"])
	var blotter := Scorer.score_words(words, words, b, run, GameData.Boss.NONE, false, _ink_of(b)).words[0]
	_check(blotter.score == 42, "Blotter makes a seal ×3: %d" % blotter.score)
	run.lexicons.assign(["redaction"])
	var redaction := Scorer.score_words(words, words, b, run, GameData.Boss.NONE, false, _ink_of(b)).words[0]
	_check(redaction.score == (7 + 15) * 2 * 2, "Redaction adds 15 chips per seal: %d" % redaction.score)


func _ink_of(b: Board) -> Dictionary:
	var blots := b.blots()
	var cell_blot := {}
	for i in blots.size():
		for cell: Vector2i in blots[i]["cells"]:
			cell_blot[cell] = i
	return {"blots": blots, "cell_blot": cell_blot}


## The ink spreads after every other play; Ellipsis skips the first spread; Flood
## spreads it after every play.
func _ink_cadence() -> void:
	var rs := RunState.new()
	rs.ante = 3
	rs.blind = 2
	_check(rs.boss_modifier() == GameData.Boss.FLOOD and rs.ink_interval() == 1,
		"Flood: the ink spreads after every play")
	rs.blind = 0
	_check(rs.ink_interval() == 2, "the ink normally spreads every other play")

	# A plain round: nothing after the first play, a spread after the second.
	await _start_cadence_round(false)
	_check(Game.ink_countdown == 2 and Game.next_spread().is_empty(), "the ink waits for the second play")
	_check(not Game.upcoming_spread().is_empty(), "the stains show the coming spread")
	_check(not bool(Game.ink_preview()["imminent"]), "the stains are faint while the spread is a play away")
	var before := Game.board.ink_cells().size()
	_check(await _play_a_word(), "cadence: first word")
	_check(Game.board.ink_cells().size() == before, "the first play doesn't spread the ink")
	_check(Game.spreads_after_next_play() and not Game.next_spread().is_empty(),
		"the ink is due after the second play")
	_check(bool(Game.ink_preview()["imminent"]), "the stains darken when the spread is due")
	var due := Game.next_spread().size()
	_check(await _play_a_word(), "cadence: second word")
	_check(Game.board.ink_cells().size() == before + due, "the second play spreads the ink")
	_check(Game.ink_countdown == 2, "the countdown restarts after a spread")
	await _end_cadence_round()

	# Ellipsis: the first spread (after play 2) is skipped, so the ink waits for play 4.
	await _start_cadence_round(true)
	_check(Game.ink_countdown == 4, "Ellipsis: the ink waits for the fourth play")
	before = Game.board.ink_cells().size()
	_check(await _play_a_word(), "Ellipsis round: first word")
	_check(await _play_a_word(), "Ellipsis round: second word")
	_check(Game.board.ink_cells().size() == before, "Ellipsis: no spread in the first two plays")
	_check(Game.ink_countdown == 2, "Ellipsis: two plays to go")
	await _end_cadence_round()


## Starts a Standard run with two blots placed away from where `_play_a_word` writes.
func _start_cadence_round(ellipsis: bool) -> void:
	Game.start_run("standard")
	await _frames(2)
	if ellipsis:
		Game.run.add_lexicon("ellipsis")
	var pick: String = Game.upgrade_options[0]
	if pick == "ellipsis":
		pick = Game.upgrade_options[1]
	Game.choose_upgrade(pick)
	await _frames(2)
	Game.board.clear_ink()
	for off: Vector2i in [Vector2i(6, -3), Vector2i(-6, -3)]:
		Game.board.set_ink(Board.CENTER + off)
	Game.board_changed.emit()


func _end_cadence_round() -> void:
	Game.end_round()
	await _finish_scoring()
	Game.quit_to_menu()
	await _frames(2)


func _lose_a_run() -> void:
	Game.start_run("quick")
	await _frames(3)
	_check(Game.state == GameData.State.PLACEMENT, "quick run starts in placement (no starter pick)")
	for i in 3:
		Game.end_round()
		await _finish_scoring()
	_check(Game.state == GameData.State.GAME_OVER, "three empty rounds should end the run (state %d)" % Game.state)
	_check(_find("EndScreen") != null, "game over screen missing")


func _all_lexicons_score() -> void:
	Game.start_run("standard")
	await _frames(2)
	Game.choose_upgrade(Game.upgrade_options[0])
	await _frames(2)
	var all: Array[String] = []
	for lex: Dictionary in GameData.LEXICONS:
		all.append(str(lex["id"]))
	Game.run.lexicons = all
	Game.run.max_lexicons = all.size()
	Game.hud_changed.emit()
	await _frames(2)
	await _play_a_word()
	await _play_a_word()
	var outcome := Game.evaluate_round()
	var result: Scorer.Result = outcome["result"]
	_check(result.words.size() > 0, "all-lexicon round should score words")
	for ws in result.words:
		_check(ws.score >= 0, "negative score for %s" % ws.text)
		print("  %s: %d x %.1f = %d  [%s]" % [ws.text, ws.chips, ws.mult, ws.score, ", ".join(ws.effects)])
	Game.end_round()
	await _finish_scoring()
	Game.quit_to_menu()
	await _frames(2)


func _play_every_mode() -> void:
	for mode: Dictionary in GameData.MODES:
		Game.start_run(str(mode["id"]), 1)
		await _frames(3)
		if Game.state == GameData.State.UPGRADE:
			Game.choose_upgrade(Game.upgrade_options[0])
			await _frames(2)
		_check(Game.state == GameData.State.PLACEMENT, "%s: expected PLACEMENT" % mode["id"])
		_check(Game.run.radius == int(mode["radius"]), "%s: radius" % mode["id"])
		var ok := await _play_a_word()
		print("  %s: played=%s state=%d target=%d" % [mode["id"], ok, Game.state, Game.run.current_target()])
		Game.end_round()
		await _finish_scoring()
		Game.quit_to_menu()
		await _frames(2)
