## End-of-round tally. Each scored word animates in: its tiles pop in and add chips,
## bonuses apply, the mult lands and the word's score is added to the round total.
## Lexicon cards flash when their effect fires. Click or press Space to hurry it along.
class_name ScoringScreen
extends Control

const MINI_TILE := Vector2(44, 60)

var _result: Scorer.Result
var _rows: VBoxContainer
var _scroll: ScrollContainer
var _total_label: Label
var _score_line: Label
var _progress: ProgressBar
var _verdict: Label
var _detail: Label
var _continue: Button
var _lex_cards: Dictionary = {}
var _fast: bool = false
var _done: bool = false
var _running_total: int = 0
var _timer: Timer


func _ready() -> void:
	_result = Game.last_result
	if _result == null:
		_result = Scorer.Result.new()
	# Waits run on a child Timer so a pending animation simply stops if the screen is freed.
	_timer = Timer.new()
	_timer.one_shot = true
	add_child(_timer)

	var root := UIKit.vbox(0)
	UIKit.full_rect(root)
	add_child(root)
	root.add_child(RunTopBar.new())

	var margin := MarginContainer.new()
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	root.add_child(margin)
	var cols := UIKit.hbox(24)
	margin.add_child(cols)

	# Centre column: word rows + totals
	var center := UIKit.vbox(14)
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(center)
	var head := UIKit.hbox(14)
	head.add_child(UIKit.label("SCORING", "HeaderLabel", 40))
	var sub := UIKit.label("TARGET  %s" % UIKit.format_number(Game.run.current_target()), "SubLabel", 18)
	sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(sub)
	# The ink as it was scored: sealed blots and open ones.
	var ink := Game.last_ink_summary
	var ink_box := UIKit.hbox(6)
	ink_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ink_box.tooltip_text = "Ink this round: %d sealed, %d open." % [ink.get("sealed", 0), ink.get("open", 0)]
	ink_box.mouse_filter = Control.MOUSE_FILTER_STOP
	ink_box.add_child(UIKit.gap(6))
	ink_box.add_child(Glyph.make("seal", 20, UIKit.WAX))
	ink_box.add_child(UIKit.label(str(ink.get("sealed", 0)), "StatLabel", 20))
	ink_box.add_child(UIKit.gap(4))
	ink_box.add_child(Glyph.make("drop", 20, UIKit.INK_GLYPH))
	ink_box.add_child(UIKit.label(str(ink.get("open", 0)), "StatLabel", 20))
	head.add_child(ink_box)
	head.add_child(UIKit.spacer(false))
	head.add_child(UIKit.label("click to skip", "MutedLabel", 15))
	center.add_child(head)

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_rows = UIKit.vbox(10)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_rows)
	center.add_child(_scroll)

	var totals := UIKit.panel("Card")
	var tc := UIKit.vbox(10)
	totals.add_child(tc)
	var line := UIKit.hbox(16)
	line.add_child(UIKit.label("Round total", "SubLabel", 22))
	_total_label = UIKit.label("0", "TitleLabel", 44, UIKit.GOLD)
	_total_label.pivot_offset = Vector2(40, 30)
	line.add_child(_total_label)
	line.add_child(UIKit.spacer(false))
	_score_line = UIKit.label("", "StatLabel", 22)
	_score_line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(_score_line)
	tc.add_child(line)
	_progress = ProgressBar.new()
	_progress.show_percentage = false
	_progress.custom_minimum_size.y = 16
	_progress.max_value = 1.0
	_progress.step = 0.0
	tc.add_child(_progress)
	var verdict_row := UIKit.hbox(20)
	var vcol := UIKit.vbox(2)
	vcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_verdict = UIKit.label("", "TitleLabel", 52)
	vcol.add_child(_verdict)
	_detail = UIKit.label("", "SubLabel", 20)
	vcol.add_child(_detail)
	verdict_row.add_child(vcol)
	_continue = UIKit.button("CONTINUE", "ConfirmButton", 220, 22)
	_continue.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_continue.visible = false
	_continue.pressed.connect(_on_continue)
	verdict_row.add_child(_continue)
	tc.add_child(verdict_row)
	center.add_child(totals)

	# Right column: Lexicons that can flash
	var right := UIKit.vbox(10)
	right.custom_minimum_size.x = 280
	right.add_child(UIKit.label("LEXICONS", "StatLabel", 18, UIKit.TEXT_2))
	for id: String in Game.run.lexicons:
		var card := LexiconCard.new()
		card.setup(id)
		right.add_child(card)
		_lex_cards[id] = card
	if Game.run.lexicons.is_empty():
		right.add_child(UIKit.wrap_label("No Lexicons yet.", "MutedLabel", 15))
	cols.add_child(right)

	_update_score_line()
	if Game.tutorial != null:
		TutorialCoach.attach(self)
	_animate()


func _input(event: InputEvent) -> void:
	var skip := false
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		skip = true
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and (key.keycode == KEY_SPACE or key.keycode == KEY_ENTER):
		if _done and not UIKit.is_modal_open(self):
			_on_continue()
			get_viewport().set_input_as_handled()
			return
		skip = true
	if skip and not _done and not UIKit.is_modal_open(self):
		_fast = true


func _wait(seconds: float) -> void:
	if _fast or seconds <= 0.0:
		return
	_timer.start(seconds)
	await _timer.timeout


# ── Animation ─────────────────────────────────────────────────────────────────
func _animate() -> void:
	await _wait(0.3)
	if _result.words.is_empty():
		_rows.add_child(UIKit.label("No words were scored this round.", "SubLabel", 22))
	for ws: Scorer.WordScore in _result.words:
		if not is_inside_tree():
			return
		await _animate_word(ws)
	if not is_inside_tree():
		return
	_show_verdict()


func _animate_word(ws: Scorer.WordScore) -> void:
	var row := UIKit.panel("DarkCard")
	var rc := UIKit.vbox(6)
	row.add_child(rc)
	var top := UIKit.hbox(8)
	rc.add_child(top)

	var tiles: Array[TileView] = []
	for i in ws.text.length():
		var tv := TileView.new()
		tv.interactive = false
		var chips: int = ws.letter_chips[i] if i < ws.letter_chips.size() else 0
		tv.setup(Tile.new(ws.text[i]), chips, MINI_TILE)
		tv.modulate.a = 0.0
		top.add_child(tv)
		tiles.append(tv)
	top.add_child(UIKit.spacer(false))

	var chips_label := _number_label("0", UIKit.CHIPS)
	var times := UIKit.label("×", "StatLabel", 26, UIKit.MUTED)
	times.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var mult_label := _number_label("1.0", UIKit.MULT)
	var equals := UIKit.label("=", "StatLabel", 26, UIKit.MUTED)
	equals.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var score_label := _number_label("", UIKit.GOLD)
	score_label.custom_minimum_size.x = 120
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for c: Control in [chips_label, times, mult_label, equals, score_label]:
		top.add_child(c)

	# Bonuses as pills: blue adds chips, red adds or multiplies Mult, board colours for
	# bonus squares, wax and ink for the ink.
	var bonus_flow := HFlowContainer.new()
	bonus_flow.add_theme_constant_override("h_separation", 6)
	bonus_flow.add_theme_constant_override("v_separation", 4)
	bonus_flow.visible = false
	rc.add_child(bonus_flow)

	_rows.add_child(row)
	row.modulate.a = 0.0
	row.create_tween().tween_property(row, "modulate:a", 1.0, 0.12)
	_scroll_to_bottom.call_deferred()

	# Letters
	var running := 0
	for i in tiles.size():
		var tv := tiles[i]
		var tw := tv.create_tween().set_parallel(true)
		tv.scale = Vector2(0.4, 0.4)
		tw.tween_property(tv, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(tv, "modulate:a", 1.0, 0.1)
		if not _fast:
			GameAudio.play_place(1.0 + i * 0.07, 0.7)
		running += tv.chips
		chips_label.text = str(running)
		await _wait(0.1)
		if not is_inside_tree():
			return

	# Bonuses and Lexicon effects
	if not ws.parts.is_empty():
		for part: Dictionary in ws.parts:
			bonus_flow.add_child(UIKit.pill(UIKit.part_text(part), str(part["kind"]), 14,
				"%s %s" % [part["label"], part["value"]]))
		bonus_flow.visible = true
	for id: String in ws.effects:
		if _lex_cards.has(id):
			(_lex_cards[id] as LexiconCard).flash()
	if ws.chips != running:
		chips_label.text = str(ws.chips)
		_pop(chips_label)
		await _wait(0.25)
	mult_label.text = "%.1f" % ws.mult
	_pop(mult_label)
	await _wait(0.22)
	if not is_inside_tree():
		return
	score_label.text = UIKit.format_number(ws.score)
	_pop(score_label)
	if not _fast:
		GameAudio.play_place(0.75)
	_running_total += ws.score
	_total_label.text = UIKit.format_number(_running_total)
	_pop(_total_label)
	_update_score_line()
	await _wait(0.3)


func _number_label(text: String, color: Color) -> Label:
	var l := UIKit.label(text, "TitleLabel", 32, color, HORIZONTAL_ALIGNMENT_CENTER)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.custom_minimum_size.x = 64
	return l


func _pop(c: Control) -> void:
	c.pivot_offset = c.size / 2.0
	var tw := c.create_tween()
	tw.tween_property(c, "scale", Vector2(1.25, 1.25), 0.06)
	tw.tween_property(c, "scale", Vector2.ONE, 0.16)


func _scroll_to_bottom() -> void:
	if is_inside_tree():
		_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)


func _update_score_line() -> void:
	var target := Game.run.current_target()
	var shown := Game.score_before_round + _running_total
	_score_line.text = "Score %s / %s" % [UIKit.format_number(shown), UIKit.format_number(target)]
	_progress.value = clampf(float(shown) / maxf(1.0, float(target)), 0.0, 1.0)


func _show_verdict() -> void:
	_done = true
	# Fast-forward any rows that were skipped through.
	_running_total = _result.total
	_total_label.text = UIKit.format_number(_running_total)
	_update_score_line()

	var run := Game.run
	var passed := run.score >= run.current_target()
	if passed:
		_verdict.text = "PASSED!"
		_verdict.add_theme_color_override("font_color", UIKit.PASS)
		if Game.tutorial != null:
			_detail.text = "Practice round complete."
			_continue.text = "FINISH"
		elif run.is_boss() and not run.infinite and run.ante >= run.max_antes:
			_detail.text = "That was the final Exam."
			_continue.text = "FINISH RUN"
		elif bool(run.mode["no_shop"]):
			_detail.text = "On to the next stage."
			_continue.text = "CONTINUE"
		else:
			_detail.text = "+$%d gold" % run.current_gold_reward()
			_detail.add_theme_color_override("font_color", UIKit.GOLD)
			_continue.text = "TO THE SHOP"
	elif run.lives - 1 <= 0:
		_verdict.text = "OUT OF DRAFTS"
		_verdict.add_theme_color_override("font_color", UIKit.FAIL)
		_detail.text = "Short by %s. The run is over." % UIKit.format_number(run.current_target() - run.score)
		_continue.text = "SEE RESULTS"
		_continue.theme_type_variation = "DangerButton"
	else:
		_verdict.text = "RETRY!"
		_verdict.add_theme_color_override("font_color", UIKit.FAIL)
		_detail.text = "Short by %s. You lose a Draft (%d left) and replay this %s." % [
			UIKit.format_number(run.current_target() - run.score), run.lives - 1, run.stage_name()]
		_continue.text = "TRY AGAIN"
		_continue.theme_type_variation = "DangerButton"
	_verdict.pivot_offset = Vector2(0, 30)
	_verdict.scale = Vector2(0.6, 0.6)
	_verdict.create_tween().tween_property(_verdict, "scale", Vector2.ONE, 0.25) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_continue.visible = true
	GameAudio.play_place(1.3 if passed else 0.6)


func _on_continue() -> void:
	if not _done:
		return
	_done = false
	_continue.disabled = true
	Game.on_scoring_complete()
