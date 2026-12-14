## In-round screen: HUD, round score, ink status and live preview on the left, the board
## and hand in the middle, Lexicons and the Exam rule on the right.
## Keys: Enter = play word (or confirm reshuffle), Esc = recall tiles / cancel reshuffle.
class_name GameScreen
extends Control

const LEFT_WIDTH := 330
const RIGHT_WIDTH := 280

var _board: BoardView
var _hand: HandView
var _score_title: Label
var _score_label: Label
var _target_label: Label
var _progress: ProgressBar
var _plays_label: Label
var _reshuffle_label: Label
var _ink_speed_label: Label
var _ink_count_label: RichTextLabel
var _ink_rule_label: Label
var _preview: RichTextLabel
var _play_btn: Button
var _recall_btn: Button
var _reshuffle_btn: Button
var _confirm_btn: Button
var _end_btn: Button
var _hint: Label
var _note: String = ""                  ## latest Game.message, shown in the hint line for a moment
var _note_is_error: bool = false
var _note_timer: Timer
var _lex_header: Label
var _lex_list: VBoxContainer
var _shown_lexicons: Array[String] = []
var _exam_card: PanelContainer
var _exam_name: Label
var _exam_desc: Label


func _ready() -> void:
	var root := UIKit.vbox(0)
	UIKit.full_rect(root)
	add_child(root)
	root.add_child(RunTopBar.new())

	var margin := MarginContainer.new()
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	root.add_child(margin)
	var cols := UIKit.hbox(22)
	margin.add_child(cols)
	cols.add_child(_build_left())
	cols.add_child(_build_center())
	cols.add_child(_build_right())

	Game.board_changed.connect(_update)
	Game.hand_changed.connect(_update)
	Game.hud_changed.connect(_update)
	Game.play_committed.connect(_board.pulse_cells)
	Game.message.connect(_on_message)
	_note_timer = Timer.new()
	_note_timer.one_shot = true
	_note_timer.timeout.connect(func() -> void:
		_note = ""
		_update())
	add_child(_note_timer)
	_update()

	if Game.pending_flash_radius >= 0:
		_board.flash_new_area(Game.pending_flash_radius)
		Game.pending_flash_radius = -1


func refresh() -> void:
	_update()


# ── Layout ────────────────────────────────────────────────────────────────────
func _build_left() -> Control:
	var col := UIKit.vbox(14)
	col.custom_minimum_size.x = LEFT_WIDTH

	var score_card := UIKit.panel("Card")
	var sc := UIKit.vbox(4)
	score_card.add_child(sc)
	_score_title = UIKit.label("ROUND SCORE", "MutedLabel", 16, UIKit.TEXT_2)
	sc.add_child(_score_title)
	_score_label = UIKit.label("0", "TitleLabel", 58, UIKit.GOLD)
	sc.add_child(_score_label)
	_target_label = UIKit.label("", "SubLabel", 20)
	sc.add_child(_target_label)
	_progress = ProgressBar.new()
	_progress.show_percentage = false
	_progress.custom_minimum_size.y = 14
	_progress.max_value = 1.0
	_progress.step = 0.0
	sc.add_child(_progress)
	col.add_child(score_card)

	var stats := UIKit.panel("DarkCard")
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 6)
	stats.add_child(grid)
	var plays_title := UIKit.label("Plays left", "SubLabel")
	plays_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(plays_title)
	_plays_label = UIKit.label("", "StatLabel", 22)
	grid.add_child(_plays_label)
	grid.add_child(UIKit.label("Reshuffles", "SubLabel"))
	_reshuffle_label = UIKit.label("", "StatLabel", 22)
	grid.add_child(_reshuffle_label)
	col.add_child(stats)

	var ink_card := UIKit.panel("DarkCard")
	var ic := UIKit.vbox(4)
	ink_card.add_child(ic)
	ic.add_child(UIKit.label("INK", "MutedLabel", 16, UIKit.TEXT_2))
	_ink_speed_label = UIKit.wrap_label("", "StatLabel", 18)
	ic.add_child(_ink_speed_label)
	_ink_count_label = RichTextLabel.new()
	_ink_count_label.bbcode_enabled = true
	_ink_count_label.fit_content = true
	_ink_count_label.scroll_active = false
	_ink_count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ink_count_label.add_theme_font_size_override("normal_font_size", 18)
	ic.add_child(_ink_count_label)
	_ink_rule_label = UIKit.wrap_label("", "MutedLabel", 15)
	ic.add_child(_ink_rule_label)
	col.add_child(ink_card)

	var preview_panel := UIKit.panel("Sidebar")
	preview_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var pc := UIKit.vbox(8)
	preview_panel.add_child(pc)
	pc.add_child(UIKit.label("THIS ROUND", "StatLabel", 18, UIKit.TEXT_2))
	_preview = RichTextLabel.new()
	_preview.bbcode_enabled = true
	_preview.scroll_active = true
	_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview.mouse_filter = Control.MOUSE_FILTER_PASS
	pc.add_child(_preview)
	col.add_child(preview_panel)
	return col


func _build_center() -> Control:
	var col := UIKit.vbox(12)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	_board = BoardView.new()
	_board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_board.custom_minimum_size = Vector2(400, 400)
	col.add_child(_board)

	var buttons := UIKit.hbox(14)
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_play_btn = UIKit.button("PLAY WORD", "ConfirmButton", 190)
	_play_btn.tooltip_text = "Submit the tiles you placed (Enter)."
	_play_btn.pressed.connect(Game.submit_play)
	buttons.add_child(_play_btn)
	_recall_btn = UIKit.button("RECALL", "SecondaryButton", 130)
	_recall_btn.tooltip_text = "Return this play's tiles to your hand (Esc)."
	_recall_btn.pressed.connect(Game.recall_all)
	buttons.add_child(_recall_btn)
	_reshuffle_btn = UIKit.button("RESHUFFLE", "NeutralButton", 190)
	_reshuffle_btn.tooltip_text = "Swap tiles from your hand for new ones from the bag."
	_reshuffle_btn.pressed.connect(Game.toggle_redraw_mode)
	buttons.add_child(_reshuffle_btn)
	_confirm_btn = UIKit.button("SWAP", "ConfirmButton", 170)
	_confirm_btn.pressed.connect(Game.confirm_redraw)
	buttons.add_child(_confirm_btn)
	_end_btn = UIKit.button("END ROUND", "DangerButton", 170)
	_end_btn.tooltip_text = "Score every word on the board now."
	_end_btn.pressed.connect(Game.end_round)
	buttons.add_child(_end_btn)
	col.add_child(buttons)

	_hint = UIKit.label("", "MutedLabel", 16, Color.TRANSPARENT, HORIZONTAL_ALIGNMENT_CENTER)
	col.add_child(_hint)

	_hand = HandView.new()
	_hand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(_hand)
	return col


func _build_right() -> Control:
	var col := UIKit.vbox(12)
	col.custom_minimum_size.x = RIGHT_WIDTH
	_lex_header = UIKit.label("LEXICONS", "StatLabel", 18, UIKit.TEXT_2)
	col.add_child(_lex_header)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_lex_list = UIKit.vbox(10)
	_lex_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_lex_list)
	col.add_child(scroll)

	_exam_card = UIKit.panel()
	_exam_card.add_theme_stylebox_override("panel", UIKit.box(UIKit.PANEL, 12, 2, UIKit.ORANGE, 14))
	var ec := UIKit.vbox(6)
	_exam_card.add_child(ec)
	ec.add_child(UIKit.label("EXAM RULE", "MutedLabel", 15, UIKit.ORANGE))
	_exam_name = UIKit.wrap_label("", "StatLabel", 19)
	ec.add_child(_exam_name)
	_exam_desc = UIKit.wrap_label("", "SubLabel", 17)
	ec.add_child(_exam_desc)
	col.add_child(_exam_card)
	return col


# ── Refresh ───────────────────────────────────────────────────────────────────
func _update() -> void:
	var run := Game.run
	var hand := Game.hand
	var interact := Game.can_interact()

	var outcome := Game.evaluate_round()
	var result: Scorer.Result = outcome["result"]
	var target := run.current_target()
	var projected := run.score + result.total
	_score_title.text = "PROJECTED SCORE" if result.total > 0 else "ROUND SCORE"
	_score_label.text = UIKit.format_number(projected)
	_score_label.add_theme_color_override("font_color", UIKit.PASS if projected >= target else UIKit.GOLD)
	_target_label.text = "Target  %s" % UIKit.format_number(target)
	_progress.value = clampf(float(projected) / maxf(1.0, float(target)), 0.0, 1.0)
	_plays_label.text = "%d / %d" % [hand.plays_remaining, GameData.MAX_WORD_PLAYS]
	_reshuffle_label.text = str(hand.redraws_remaining)
	_preview.text = _preview_bbcode(outcome)
	_update_ink(outcome["ink"])

	var has_turn := Game.board.has_turn_tiles()
	_play_btn.disabled = not interact or Game.redraw_mode or not has_turn
	_recall_btn.disabled = not interact or Game.redraw_mode or not has_turn
	_end_btn.disabled = not interact or Game.redraw_mode
	_confirm_btn.visible = Game.redraw_mode
	_confirm_btn.disabled = Game.redraw_selection.is_empty()
	_confirm_btn.text = "SWAP %d" % Game.redraw_selection.size() if not Game.redraw_selection.is_empty() else "SWAP"
	if Game.redraw_mode:
		_reshuffle_btn.text = "CANCEL"
		_reshuffle_btn.disabled = not interact
	else:
		_reshuffle_btn.text = "RESHUFFLE (%d)" % hand.redraws_remaining
		_reshuffle_btn.disabled = not interact or hand.redraws_remaining < Game.redraw_cost()

	_hint.remove_theme_color_override("font_color")
	if _note != "":
		_hint.text = _note
		_hint.add_theme_color_override("font_color", UIKit.FAIL if _note_is_error else UIKit.PASS)
	elif Game.redraw_mode:
		var cost := Game.redraw_cost()
		_hint.text = "Click the tiles to swap out, then press SWAP. Costs %d reshuffle%s." % [cost, "" if cost == 1 else "s"]
	elif Game.selected_tile != null:
		_hint.text = "Click a highlighted square to place %s.  Click the tile again to deselect." % Game.selected_tile.display()
	elif not Game.board.has_any_tile():
		_hint.text = "Drag tiles onto the board (or click a tile, then a square). The first word must cover the centre star."
	else:
		_hint.text = "Drag or click to place.  Right-click a blue tile to recall it.  Drag tiles in your hand to reorder."

	_refresh_lexicons()
	var boss := run.boss_modifier()
	_exam_card.visible = boss != GameData.Boss.NONE
	_exam_name.text = GameData.boss_name(boss)
	_exam_desc.text = GameData.boss_desc(boss)


func _update_ink(ink: Dictionary) -> void:
	var due := Game.spreads_after_next_play()
	if due:
		_ink_speed_label.text = "Spreads after your next play"
	else:
		_ink_speed_label.text = "Spreads after %d more plays" % Game.ink_countdown
	_ink_speed_label.add_theme_color_override("font_color", UIKit.ORANGE if due else UIKit.TEXT)
	var summary := Game.ink_summary(ink)
	var indelible := Game.run.boss_modifier() == GameData.Boss.INDELIBLE
	if indelible:
		_ink_count_label.text = "[color=#%s]%d blot%s[/color]" % [UIKit.FAIL.to_html(false),
			summary["open"], "" if int(summary["open"]) == 1 else "s"]
		_ink_rule_label.text = "Indelible: ink can't be sealed. Words touching it score ×½."
		return
	_ink_count_label.text = "[color=#%s]Sealed %d[/color]   ·   [color=#%s]Open %d[/color]" % [
		UIKit.PASS.to_html(false), summary["sealed"], UIKit.FAIL.to_html(false), summary["open"]]
	var seal := Scorer.fmt_factor(GameData.INK_BLOTTER_MULT if Game.run.has_lexicon("blotter") else GameData.INK_SEAL_MULT)
	var speed := Game.run.ink_speed()
	_ink_rule_label.text = ("Each blot creeps %d square%s toward the centre %s; tiles block it. " % [
		speed, "" if speed == 1 else "s", Game.ink_cadence_text()]) + \
		"Wall a blot in to seal it. Words touching sealed ink score ×%s, open ink ×½." % seal


func _refresh_lexicons() -> void:
	var run := Game.run
	_lex_header.text = "LEXICONS  %d / %d" % [run.lexicons.size(), run.max_lexicons]
	if run.lexicons == _shown_lexicons:
		return
	_shown_lexicons = run.lexicons.duplicate()
	UIKit.clear(_lex_list)
	if run.lexicons.is_empty():
		_lex_list.add_child(UIKit.wrap_label("No Lexicons yet. Buy them in the Shop after each round.",
			"MutedLabel", 15))
	for id: String in run.lexicons:
		var card := LexiconCard.new()
		card.setup(id, true, 14)
		_lex_list.add_child(card)


func _preview_bbcode(outcome: Dictionary) -> String:
	var result: Scorer.Result = outcome["result"]
	var invalid: Array = outcome["invalid"]
	var extended: Dictionary = outcome["extended"]
	var pass_hex := UIKit.PASS.to_html(false)
	var fail_hex := UIKit.FAIL.to_html(false)
	var muted_hex := UIKit.MUTED.to_html(false)
	var gold_hex := UIKit.GOLD.to_html(false)
	var lines := PackedStringArray()
	for ws: Scorer.WordScore in result.words:
		var tag := ""
		if extended.has(ws.word.key()):
			tag = "  [color=#%s](earlier play)[/color]" % muted_hex
		lines.append("[b][color=#%s]%s[/color][/b]%s" % [pass_hex, ws.text.to_upper(), tag])
		lines.append("    %d × %.1f = [color=#%s][b]%s[/b][/color]" % [ws.chips, ws.mult, gold_hex,
			UIKit.format_number(ws.score)])
		for b: String in ws.bonuses:
			lines.append("    [color=#%s][font_size=15]%s[/font_size][/color]" % [muted_hex, b])
	for w: Word in invalid:
		var reason := "not in the dictionary"
		if WordList.is_valid(w.text):
			var boss := Game.run.boss_modifier()
			if boss == GameData.Boss.NO_SHORT_WORDS:
				reason = "too short for this Exam"
			elif boss == GameData.Boss.RARE_TILES_LOCKED:
				reason = "rare letters don't count"
			else:
				reason = "doesn't count"
		lines.append("[color=#%s]%s[/color]  [color=#%s]%s[/color]" % [fail_hex, w.text.to_upper(), muted_hex, reason])
	if lines.is_empty():
		return "[color=#%s]Place tiles to see how the round will score. Words are scored when the round ends, chips × mult.[/color]" % muted_hex
	# The total goes first: a bigger board means a longer word list, and the list scrolls.
	var total := "[b]Round total: [color=#%s]%s[/color][/b]\n" % [gold_hex, UIKit.format_number(result.total)]
	return total + "\n".join(lines)


## Game messages ("Played CAT", "Not in the dictionary: ...") replace the hint for a moment.
func _on_message(text: String, is_error: bool) -> void:
	_note = text
	_note_is_error = is_error
	_note_timer.start(3.0 if is_error else 2.2)
	_update()


# ── Keys ──────────────────────────────────────────────────────────────────────
func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if not Game.can_interact() or UIKit.is_modal_open(self):
		return
	if key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER:
		if Game.redraw_mode:
			Game.confirm_redraw()
		else:
			Game.submit_play()
		get_viewport().set_input_as_handled()
	elif key.keycode == KEY_ESCAPE:
		if Game.redraw_mode:
			Game.toggle_redraw_mode()
		elif Game.board.has_turn_tiles():
			Game.recall_all()
		elif Game.selected_tile != null:
			Game.select_tile(Game.selected_tile)
		get_viewport().set_input_as_handled()
