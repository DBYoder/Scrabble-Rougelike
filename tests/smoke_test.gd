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

	Game.quit_to_menu()
	await _frames(3)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	# Stop playback so streams are released before exit (keeps the log free of leak warnings).
	for player in GameAudio.find_children("*", "AudioStreamPlayer", true, false):
		(player as AudioStreamPlayer).stop()
		(player as AudioStreamPlayer).stream = null
	await _frames(2)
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
func _find_word(tiles: Array[Tile]) -> Array[Tile]:
	var best: Array[Tile] = []
	for length in [5, 4, 3, 2]:
		var result := _search(tiles, [], length)
		if not result.is_empty():
			return result
	return best


func _search(pool: Array[Tile], picked: Array[Tile], length: int) -> Array[Tile]:
	if picked.size() == length:
		var w := ""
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
		var r := _search(rest, next, length)
		if not r.is_empty():
			return r
	return []


func _has_rare(w: String) -> bool:
	for ch in w:
		if GameData.is_rare(ch):
			return true
	return false


## Places a word from the hand through the centre (first play) or crossing nothing
## (later plays are placed below the first word, touching it), and submits it.
func _play_a_word() -> bool:
	var word := _find_word(Game.hand.tiles)
	if word.is_empty():
		return false
	var start := Vector2i(Board.CENTER.x - 1, Board.CENTER.y)
	if Game.board.has_committed_tiles():
		# Hang the new word down from the first committed tile in the centre row.
		for x in range(Board.CENTER.x - 4, Board.CENTER.x + 5):
			var p := Vector2i(x, Board.CENTER.y)
			if Game.board.is_occupied(p) and not Game.board.is_occupied(p + Vector2i(0, 1)):
				start = p + Vector2i(0, 1)
				break
		for i in word.size():
			if not Game.place_from_hand(word[i], start + Vector2i(0, i)):
				Game.recall_all()
				return false
	else:
		for i in word.size():
			if not Game.place_from_hand(word[i], start + Vector2i(i, 0)):
				Game.recall_all()
				return false
	var plays_before := Game.hand.plays_remaining
	Game.submit_play()
	await _frames(2)
	if Game.hand.plays_remaining == plays_before:
		Game.recall_all()   # rejected (e.g. side words not in the dictionary)
		return false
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
	_check(Game.board.radius == 6, "board should be fully grown")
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
