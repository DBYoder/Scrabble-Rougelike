## Victory / game-over summary with run stats, Folios earned and any unlocks.
class_name EndScreen
extends Control


func _ready() -> void:
	var run := Game.run
	var won := Game.state == GameData.State.VICTORY
	var summary := Game.last_run_summary

	var cc := CenterContainer.new()
	UIKit.full_rect(cc)
	add_child(cc)
	var col := UIKit.vbox(16)
	col.custom_minimum_size.x = 760
	cc.add_child(col)

	var title := UIKit.label("RUN COMPLETE!" if won else "GAME OVER", "TitleLabel", 80,
		UIKit.PASS if won else UIKit.FAIL, HORIZONTAL_ALIGNMENT_CENTER)
	col.add_child(title)
	var mode_text := str(run.mode.get("name", ""))
	if run.edition > 0:
		mode_text += "  ·  %s Edition" % GameData.EDITION_NAMES[run.edition]
	var reached := "Cleared all %d chapters" % run.max_antes if won else "Reached %s" % run.chapter_label()
	col.add_child(UIKit.label("%s  ·  %s" % [mode_text, reached], "SubLabel", 22, Color.TRANSPARENT,
		HORIZONTAL_ALIGNMENT_CENTER))
	col.add_child(UIKit.gap(6))

	var stats := UIKit.panel("DarkCard")
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 40)
	grid.add_theme_constant_override("v_separation", 10)
	stats.add_child(grid)
	var best := "-"
	if run.best_word != "":
		best = "%s  (%s)" % [run.best_word.to_upper(), UIKit.format_number(run.highest_word_score)]
	var lex_names := PackedStringArray()
	for id: String in run.lexicons:
		lex_names.append(str(GameData.lexicon(id).get("name", id)))
	var rows := [
		["Unique words scored", str(run.total_words_scored)],
		["Best word", best],
		["Longest word", "%d letters" % run.longest_word_length],
		["Exams cleared", str(run.exams_cleared)],
		["Lexicons", ", ".join(lex_names) if not lex_names.is_empty() else "none"],
	]
	for row: Array in rows:
		var k := UIKit.label(str(row[0]), "SubLabel", 20)
		grid.add_child(k)
		var v := UIKit.wrap_label(str(row[1]), "StatLabel", 20)
		v.custom_minimum_size.x = 420
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(v)
	col.add_child(stats)

	var folios := int(summary.get("folios", 0))
	col.add_child(UIKit.label("+%d Folios   (%d total)" % [folios, Meta.folios()], "StatLabel", 26, UIKit.LAVENDER,
		HORIZONTAL_ALIGNMENT_CENTER))
	col.add_child(UIKit.label("Spend Folios in The Index for permanent upgrades.", "MutedLabel", 16,
		Color.TRANSPARENT, HORIZONTAL_ALIGNMENT_CENTER))
	for note: String in summary.get("notes", []):
		col.add_child(UIKit.label(note, "StatLabel", 20, UIKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER))

	col.add_child(UIKit.gap(10))
	var buttons := UIKit.hbox(18)
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	var again := UIKit.button("PLAY AGAIN" if won else "TRY AGAIN", "ConfirmButton", 240, 22)
	again.pressed.connect(Game.restart_run)
	buttons.add_child(again)
	var menu := UIKit.button("MAIN MENU", "SecondaryButton", 240, 22)
	menu.pressed.connect(Game.quit_to_menu)
	buttons.add_child(menu)
	col.add_child(buttons)

	title.pivot_offset = Vector2(380, 50)
	title.scale = Vector2(0.7, 0.7)
	title.create_tween().tween_property(title, "scale", Vector2.ONE, 0.4) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
