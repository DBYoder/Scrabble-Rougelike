## Captures a PNG of each screen. Needs a display (use xvfb-run on Linux).
##   SHOT_DIR=/tmp/shots godot --path . res://tests/screenshots.tscn
extends Node

var _dir: String
var _main: Control


func _ready() -> void:
	_dir = OS.get_environment("SHOT_DIR")
	if _dir == "":
		_dir = "user://screenshots"
	DirAccess.make_dir_recursive_absolute(_dir)
	_run.call_deferred()


func _shot(name: String, settle: int = 20) -> void:
	for i in settle:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [_dir, name])
	print("saved ", name)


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


func _place_word(word: String, start: Vector2i, horizontal: bool) -> void:
	for i in word.length():
		var t: Tile = null
		for h in Game.hand.tiles:
			if h.letter == word[i]:
				t = h
				break
		if t == null:
			t = Tile.new(word[i])
			Game.hand.tiles.append(t)
		var p := start + (Vector2i(i, 0) if horizontal else Vector2i(0, i))
		Game.place_from_hand(t, p)


func _set_hand(letters: String) -> void:
	Game.hand.tiles.clear()
	for ch in letters:
		Game.hand.tiles.append(Tile.new(ch))
	Game.hand_changed.emit()


func _place_ghost() -> void:
	var ghost := Game.tutorial.ghost()
	for cell: Vector2i in ghost:
		for h: Tile in Game.hand.tiles:
			if h.letter == str(ghost[cell]):
				Game.place_from_hand(h, cell)
				break


## Every step of the practice round, then its wrap-up.
func _tutorial_shots() -> void:
	Game.quit_to_menu()
	await get_tree().process_frame
	Game.start_tutorial()
	await _shot("12_tutorial_welcome", 40)
	Game.tutorial_next()
	await _shot("13_tutorial_target", 30)
	Game.tutorial_next()
	await _shot("14_tutorial_first_word", 30)
	_place_ghost()
	await _shot("15_tutorial_play_it", 30)
	Game.submit_play()
	await _shot("16_tutorial_ink", 40)
	Game.tutorial_next()
	await _shot("17_tutorial_countdown", 30)
	Game.tutorial_next()
	await _shot("18_tutorial_seal", 30)
	_place_ghost()
	await _shot("19_tutorial_sealed", 30)
	Game.submit_play()
	await _shot("20_tutorial_spread", 50)
	Game.tutorial_next()
	await _shot("21_tutorial_lexicons", 30)
	Game.tutorial_next()
	await _shot("22_tutorial_end", 30)
	Game.end_round()
	var scoring := _find("ScoringScreen")
	scoring.set("_fast", true)
	await _shot("23_tutorial_scoring", 70)
	scoring.call("_on_continue")
	await _shot("24_tutorial_done", 30)


func _run() -> void:
	seed(7)
	Meta.use_save_file("user://screenshot_progress.json")
	Meta.reset_progress()
	Meta.data["runs"] = 4
	Meta.data["wins"] = 1
	Meta.data["folios"] = 23
	Meta.data["unique_words"] = 96
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(_main)
	# A fresh save is offered the tutorial first.
	await _shot("00_welcome", 40)
	Meta.set_tutorial_seen()
	for overlay in get_tree().get_first_node_in_group("modal_host").get_children():
		UIKit.close_modal(overlay)
	await _shot("01_main_menu", 20)

	var menu := _find("MainMenu")
	menu.call("show_page", "modes")
	await _shot("02_new_run")
	menu.call("show_page", "index")
	await _shot("03_index")

	# Starter pick
	Game.start_run("standard")
	await _shot("04_starter_pick")
	Game.choose_upgrade(Game.upgrade_options[0])
	Game.run.add_lexicon("verbosity")
	Game.run.add_lexicon("glossary")
	Game.run.add_lexicon("isogram")
	Game.run.featured_letter = "r"
	Game.hud_changed.emit()

	# Build a board with ink: a blot on the centre row about to be sealed against CROWN,
	# one creeping up beside RIDE (smudging it) and one coming down from the top.
	var c := Board.CENTER
	Game.board.clear_ink()
	for off: Vector2i in [Vector2i(5, 0), Vector2i(-2, 4), Vector2i(2, -5)]:
		Game.board.set_ink(c + off)
	Game.board_changed.emit()
	_set_hand("crownedlai")
	_place_word("crown", c + Vector2i(-2, 0), true)
	Game.ink_countdown = 1   # spread after CROWN, and again after the next play (the
	Game.submit_play()       # ink normally waits two plays)
	Game.ink_countdown = 1
	_set_hand("aeidtsqlop")
	await get_tree().process_frame
	_place_word("ide", c + Vector2i(-1, 1), false)  # hangs off the R of CROWN: RIDE
	_set_hand("aetsqlpour")
	Game.select_tile(Game.hand.tiles[2])
	await _shot("05_game_screen", 40)

	Game.recall_all()
	Game.select_tile(Game.hand.tiles[2])
	_place_word("des", c + Vector2i(0, 1), false)  # hangs off the O of CROWN: ODES
	Game.submit_play()
	Game.run.score = 20
	Game.end_round()
	await _shot("06_scoring_mid", 70)
	var scoring := _find("ScoringScreen")
	scoring.set("_fast", true)
	await _shot("07_scoring_done", 60)
	scoring.call("_on_continue")
	await _shot("08_shop", 20)
	Game.leave_shop()
	await _shot("09_upgrade", 20)
	Game.skip_upgrade()
	# Jump to the Exam to show its preview
	Game.run.blind = 2
	Game.proceed_from_progression()
	await _shot("10_exam_preview", 20)
	Game.proceed_from_boss_preview()
	Game.run.lives = 1
	Game.end_round()
	var s2 := _find("ScoringScreen")
	s2.set("_fast", true)
	await get_tree().create_timer(0.5).timeout
	s2.call("_on_continue")
	await _shot("11_game_over", 40)

	await _tutorial_shots()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://screenshot_progress.json"))
	# Stop playback so streams are released before exit (keeps the log free of leak warnings).
	for player in GameAudio.find_children("*", "AudioStreamPlayer", true, false):
		(player as AudioStreamPlayer).stop()
		(player as AudioStreamPlayer).stream = null
	await get_tree().create_timer(0.3).timeout
	get_tree().quit()
