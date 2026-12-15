## In-round screen: the score card, ink gauge and this round's words on the left, the
## board and hand in the middle, Lexicons and the Exam rule on the right. Numbers and
## icons carry the information; the sentences behind them are in tooltips.
## Keys: Enter = play word (or confirm reshuffle), Esc = recall tiles / cancel reshuffle.
class_name GameScreen
extends Control

const LEFT_WIDTH := 300
const RIGHT_WIDTH := 280

var _board: BoardView
var _hand: HandView
var _score_card: PanelContainer
var _list_panel: PanelContainer
var _top_bar: RunTopBar
var _score_title: Label
var _score_label: Label
var _target_label: Label
var _progress: ProgressBar
var _plays_pips: Pips
var _swap_pips: Pips
var _ink_card: PanelContainer
var _ink_when: Label
var _ink_pips: Pips
var _seal_box: HBoxContainer
var _seal_count: Label
var _seal_pill_slot: HBoxContainer
var _seal_pill_text: String = ""
var _open_count: Label
var _round_rows: VBoxContainer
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
var _lex_cards: Dictionary = {}         ## Lexicon id -> LexiconCard
var _shown_lexicons: Array[String] = []
var _exam_card: PanelContainer
var _exam_name: Label
var _exam_desc: Label


func _ready() -> void:
	var root := UIKit.vbox(0)
	UIKit.full_rect(root)
	add_child(root)
	_top_bar = RunTopBar.new()
	root.add_child(_top_bar)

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
	if Game.tutorial != null:
		TutorialCoach.attach(self)


func refresh() -> void:
	_update()


# ── Layout ────────────────────────────────────────────────────────────────────
func _build_left() -> Control:
	var col := UIKit.vbox(12)
	col.custom_minimum_size.x = LEFT_WIDTH

	# Score: the projected total against the target, then plays and reshuffles as pips.
	var score_card := UIKit.panel("Card")
	_score_card = score_card
	var sc := UIKit.vbox(6)
	score_card.add_child(sc)
	var title_row := UIKit.hbox(8)
	_score_title = UIKit.label("ROUND SCORE", "MutedLabel", 15, UIKit.TEXT_2)
	_score_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(_score_title)
	_target_label = UIKit.label("", "MutedLabel", 15, UIKit.TEXT_2)
	title_row.add_child(_target_label)
	sc.add_child(title_row)
	_score_label = UIKit.label("0", "TitleLabel", 58, UIKit.GOLD)
	sc.add_child(_score_label)
	_progress = ProgressBar.new()
	_progress.show_percentage = false
	_progress.custom_minimum_size.y = 12
	_progress.max_value = 1.0
	_progress.step = 0.0
	sc.add_child(_progress)
	sc.add_child(UIKit.gap(2))
	var res := UIKit.hbox(8)
	res.add_child(_small_caps("PLAYS"))
	_plays_pips = Pips.make("tile", 21, UIKit.TILE_FACE)
	res.add_child(_plays_pips)
	res.add_child(UIKit.spacer(false))
	res.add_child(_small_caps("SWAPS"))
	_swap_pips = Pips.make("dot", 17, UIKit.BTN_NEUTRAL.lightened(0.4))
	res.add_child(_swap_pips)
	sc.add_child(res)
	col.add_child(score_card)

	# Ink: a countdown of drops to the next spread, then sealed and open blots with what
	# touching them does to a word. The rules are in the tooltip.
	_ink_card = UIKit.panel("DarkCard")
	var ic := UIKit.vbox(10)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ink_card.add_child(ic)
	var head := UIKit.hbox(8)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(_small_caps("INK", 15))
	head.add_child(UIKit.spacer(false))
	_ink_when = UIKit.label("NEXT PLAY", "StatLabel", 14, UIKit.ORANGE)
	_ink_when.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_ink_when)
	_ink_pips = Pips.make("drop", 20, UIKit.INK_GLYPH)
	head.add_child(_ink_pips)
	ic.add_child(head)
	var counts := UIKit.hbox(8)
	counts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_seal_box = UIKit.hbox(7)
	_seal_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_seal_box.add_child(Glyph.make("seal", 22, UIKit.WAX))
	_seal_count = UIKit.label("0", "StatLabel", 22)
	_seal_box.add_child(_seal_count)
	_seal_pill_slot = UIKit.hbox(0)
	_seal_pill_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_seal_box.add_child(_seal_pill_slot)
	counts.add_child(_seal_box)
	counts.add_child(UIKit.spacer(false))
	var open_box := UIKit.hbox(7)
	open_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	open_box.add_child(Glyph.make("drop", 22, UIKit.INK_GLYPH))
	_open_count = UIKit.label("0", "StatLabel", 22)
	open_box.add_child(_open_count)
	open_box.add_child(UIKit.pill("×½", "smudge", 15))
	counts.add_child(open_box)
	ic.add_child(counts)
	col.add_child(_ink_card)

	# This round's words, one line each: word, ink marks, chips × mult, score.
	var list_panel := UIKit.panel("Sidebar")
	_list_panel = list_panel
	list_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var pc := UIKit.vbox(8)
	list_panel.add_child(pc)
	pc.add_child(_small_caps("THIS ROUND", 15))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_round_rows = UIKit.vbox(5)
	_round_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_round_rows)
	pc.add_child(scroll)
	col.add_child(list_panel)
	return col


func _small_caps(text: String, font_size: int = 13) -> Label:
	var l := UIKit.label(text, "MutedLabel", font_size, UIKit.TEXT_2)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l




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
	_score_title.text = "PROJECTED" if result.total > 0 else "ROUND SCORE"
	_score_label.text = UIKit.format_number(projected)
	_score_label.add_theme_color_override("font_color", UIKit.PASS if projected >= target else UIKit.GOLD)
	_target_label.text = "TARGET  %s" % UIKit.format_number(target)
	_progress.value = clampf(float(projected) / maxf(1.0, float(target)), 0.0, 1.0)
	_plays_pips.set_values(hand.plays_remaining, GameData.MAX_WORD_PLAYS)
	_plays_pips.tooltip_text = "Plays left this round: %d of %d" % [hand.plays_remaining, GameData.MAX_WORD_PLAYS]
	_swap_pips.set_values(hand.redraws_remaining, GameData.BASE_REDRAWS + run.bonus_redraws)
	_swap_pips.tooltip_text = "Reshuffles left this round: %d" % hand.redraws_remaining
	_fill_round_rows(outcome)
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

	# The hint line speaks only when there's something to say: a game message, the
	# step you're in the middle of, or (in a run's first round) how the controls work.
	# The tutorial's coach does the explaining, so the hint line only carries messages.
	var first_round := run.ante == 1 and run.blind == 0 and Game.tutorial == null
	_hint.remove_theme_color_override("font_color")
	if _note != "":
		_hint.text = _note
		_hint.add_theme_color_override("font_color", UIKit.FAIL if _note_is_error else UIKit.PASS)
	elif Game.tutorial != null:
		_hint.text = ""
	elif Game.redraw_mode:
		var cost := Game.redraw_cost()
		_hint.text = "Pick tiles to swap, then press SWAP (costs %d)." % cost
	elif Game.selected_tile != null:
		_hint.text = "Click a square to place %s." % Game.selected_tile.display()
	elif first_round and not Game.board.has_any_tile():
		_hint.text = "Drag tiles onto the board. The first word covers the star."
	elif first_round and has_turn:
		_hint.text = "Right-click a blue tile to take it back. Hover anything for details."
	else:
		_hint.text = ""

	_refresh_lexicons(result)
	var boss := run.boss_modifier()
	_exam_card.visible = boss != GameData.Boss.NONE
	_exam_name.text = GameData.boss_name(boss)
	_exam_desc.text = GameData.boss_desc(boss)


func _update_ink(ink: Dictionary) -> void:
	var run := Game.run
	var due := Game.spreads_after_next_play()
	var total := maxi(run.ink_interval(), Game.ink_countdown)
	_ink_pips.set_values(Game.ink_countdown, total, UIKit.ORANGE if due else UIKit.INK_GLYPH)
	_ink_when.visible = due
	var summary := Game.ink_summary(ink)
	_seal_count.text = str(summary["sealed"])
	_open_count.text = str(summary["open"])
	var indelible := run.boss_modifier() == GameData.Boss.INDELIBLE
	_seal_box.visible = not indelible
	var seal := "×" + Scorer.fmt_factor(GameData.INK_BLOTTER_MULT if run.has_lexicon("blotter") else GameData.INK_SEAL_MULT)
	if seal != _seal_pill_text:
		_seal_pill_text = seal
		UIKit.clear(_seal_pill_slot)
		_seal_pill_slot.add_child(UIKit.pill(seal, "seal", 15))

	var speed := run.ink_speed()
	var when := "after your next play" if due else "after %d more plays" % Game.ink_countdown
	var lines := PackedStringArray()
	lines.append("The ink spreads %s." % when)
	lines.append("Each blot creeps %d square%s toward the center %s. Tiles block it." % [
		speed, "" if speed == 1 else "s", Game.ink_cadence_text()])
	if indelible:
		lines.append("Indelible: ink can't be sealed. Words touching it score ×½.")
	else:
		lines.append("Wall a blot in to seal it. Words touching a sealed blot score %s Mult." % seal)
		lines.append("Words touching an open blot are smudged: ×½ Mult.")
	lines.append("\nSealed: %d    Open: %d" % [summary["sealed"], summary["open"]])
	_ink_card.tooltip_text = "\n".join(lines)


## Lexicon cards, lit while their effect is part of the score preview.
func _refresh_lexicons(result: Scorer.Result) -> void:
	var run := Game.run
	_lex_header.text = "LEXICONS  %d / %d" % [run.lexicons.size(), run.max_lexicons]
	if run.lexicons != _shown_lexicons:
		_shown_lexicons = run.lexicons.duplicate()
		UIKit.clear(_lex_list)
		_lex_cards.clear()
		if run.lexicons.is_empty():
			_lex_list.add_child(UIKit.wrap_label("None yet. Buy them in the Shop.", "MutedLabel", 15))
		for id: String in run.lexicons:
			var card := LexiconCard.new()
			card.setup(id)
			_lex_list.add_child(card)
			_lex_cards[id] = card
	var active := {}
	for ws: Scorer.WordScore in result.words:
		for id: String in ws.effects:
			active[id] = true
	for id: String in _lex_cards:
		(_lex_cards[id] as LexiconCard).set_active(active.has(id))


# ── This round's words ────────────────────────────────────────────────────────
func _fill_round_rows(outcome: Dictionary) -> void:
	var result: Scorer.Result = outcome["result"]
	var invalid: Array = outcome["invalid"]
	var extended: Dictionary = outcome["extended"]
	UIKit.clear(_round_rows)
	for ws: Scorer.WordScore in result.words:
		_round_rows.add_child(_word_row(ws, extended.has(ws.word.key())))
	for w: Word in invalid:
		_round_rows.add_child(_invalid_row(w))
	if _round_rows.get_child_count() == 0:
		_round_rows.add_child(UIKit.wrap_label("Place tiles to preview the score.", "MutedLabel", 15))


func _word_row(ws: Scorer.WordScore, earlier: bool) -> Control:
	var row := UIKit.hbox(6)
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	var word := UIKit.label(ws.text.to_upper(), "StatLabel", 17, UIKit.MUTED if earlier else UIKit.PASS)
	row.add_child(word)
	for i in mini(ws.seals, 3):
		row.add_child(Glyph.make("seal", 15, UIKit.WAX))
	if ws.smudged:
		row.add_child(Glyph.make("drop", 16, UIKit.INK_GLYPH))
	row.add_child(UIKit.spacer(false))
	var chips := UIKit.label(str(ws.chips), "StatLabel", 14, UIKit.CHIPS)
	chips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(chips)
	var times := UIKit.label("×", "MutedLabel", 13)
	times.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(times)
	var mult := UIKit.label(UIKit.fmt_mult(ws.mult), "StatLabel", 14, UIKit.MULT)
	mult.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(mult)
	var score := UIKit.label(UIKit.format_number(ws.score), "StatLabel", 18, UIKit.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	score.custom_minimum_size.x = 56
	row.add_child(score)

	var tip := PackedStringArray()
	tip.append("%s: %d chips × %s Mult = %s" % [ws.text.to_upper(), ws.chips, UIKit.fmt_mult(ws.mult),
		UIKit.format_number(ws.score)])
	if earlier:
		tip.append("From an earlier play. It still scores now that it's been extended.")
	if not ws.bonuses.is_empty():
		tip.append("")
		tip.append_array(PackedStringArray(ws.bonuses))
	row.tooltip_text = "\n".join(tip)
	return row


func _invalid_row(w: Word) -> Control:
	var row := UIKit.hbox(6)
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	row.add_child(UIKit.label(w.text.to_upper(), "StatLabel", 17, UIKit.FAIL))
	row.add_child(UIKit.spacer(false))
	row.add_child(UIKit.label("—", "StatLabel", 16, UIKit.FAIL))
	var reason := "Not in the dictionary."
	if WordList.is_valid(w.text):
		var boss := Game.run.boss_modifier()
		if boss == GameData.Boss.NO_SHORT_WORDS:
			reason = "Too short for this Exam."
		elif boss == GameData.Boss.RARE_TILES_LOCKED:
			reason = "Rare letters don't count in this Exam."
		else:
			reason = "Doesn't count."
	row.tooltip_text = "%s: %s" % [w.text.to_upper(), reason]
	return row


## Game messages ("Played CAT", "Not in the dictionary: ...") replace the hint for a moment.
func _on_message(text: String, is_error: bool) -> void:
	_note = text
	_note_is_error = is_error
	_note_timer.start(3.0 if is_error else 2.2)
	_update()


# ── Tutorial anchors ──────────────────────────────────────────────────────────
## Where a part of this screen is, in global coordinates, for the tutorial's spotlight.
func tutorial_anchor(anchor: String) -> Rect2:
	match anchor:
		"score":
			return _score_card.get_global_rect()
		"ink":
			return _ink_card.get_global_rect()
		"rows":
			# The list's heading and its rows, not the empty panel below them.
			var r := _list_panel.get_global_rect()
			var bottom := r.position.y + 60.0
			for row in _round_rows.get_children():
				bottom = maxf(bottom, (row as Control).get_global_rect().end.y + 12.0)
			return Rect2(r.position, Vector2(r.size.x, minf(bottom - r.position.y, r.size.y)))
		"hand":
			return _hand.tiles_rect()
		"play":
			return _play_btn.get_global_rect()
		"end":
			return _end_btn.get_global_rect()
		"lexicons":
			var r := _lex_header.get_global_rect()
			for card: LexiconCard in _lex_cards.values():
				r = r.merge(card.get_global_rect())
			return r
		"board":
			return _board.get_global_rect()
		"top_bar":
			return _top_bar.get_global_rect()
	return Rect2()


func tutorial_cell_rect(p: Vector2i) -> Rect2:
	return _board.get_global_transform() * _board.cell_rect(p)


# ── Keys ──────────────────────────────────────────────────────────────────────
func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if not Game.can_interact() or UIKit.is_modal_open(self):
		return
	if Game.tutorial != null and Game.tutorial.blocks_input():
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
