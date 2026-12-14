## Title screen and its pages: New Run (modes), Scholars (unlockable modes + Editions),
## The Index (meta upgrades, challenges, Etymology), How to Play and Settings.
class_name MainMenu
extends Control

var _page_host: Control
var _page: Control
var _page_name: String = ""
var _welcome: Control


func _ready() -> void:
	_page_host = Control.new()
	_page_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(_page_host)
	add_child(_page_host)
	show_page("landing")
	if not Meta.tutorial_seen():
		_offer_tutorial.call_deferred()


func show_page(page_name: String) -> void:
	_page_name = page_name
	var page: Control
	if page_name == "modes":
		page = _build_modes()
	elif page_name == "scholars":
		page = _build_scholars()
	elif page_name == "index":
		page = _build_index()
	elif page_name == "howto":
		page = _build_howto()
	elif page_name == "settings":
		page = _build_settings()
	else:
		page = _build_landing()
	if _page != null:
		_page.queue_free()
	_page = page
	UIKit.full_rect(page)
	_page_host.add_child(page)
	page.modulate.a = 0.0
	page.create_tween().tween_property(page, "modulate:a", 1.0, 0.18)


## Rebuilds the current page after the button that triggered it has finished.
func _rebuild() -> void:
	show_page.call_deferred(_page_name)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and key.keycode == KEY_ESCAPE and _page_name != "landing":
		show_page("landing")
		get_viewport().set_input_as_handled()


# ── Shared frame ──────────────────────────────────────────────────────────────
## A titled page with a BACK button. Returns [page_root, content_container].
func _frame(title: String, subtitle: String = "", right_text: String = "") -> Array:
	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 70)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 44)
	var col := UIKit.vbox(16)
	margin.add_child(col)
	var head := UIKit.hbox(20)
	head.add_child(UIKit.label(title, "TitleLabel", 54))
	head.add_child(UIKit.spacer(false))
	if right_text != "":
		var rt := UIKit.label(right_text, "StatLabel", 26, UIKit.LAVENDER)
		rt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(rt)
	var back := UIKit.button("BACK", "SecondaryButton", 150)
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(show_page.bind("landing"))
	head.add_child(back)
	col.add_child(head)
	if subtitle != "":
		col.add_child(UIKit.wrap_label(subtitle, "SubLabel", 20))
	var content := VBoxContainer.new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(content)
	return [margin, content]


# ── Landing ───────────────────────────────────────────────────────────────────
func _build_landing() -> Control:
	var root := Control.new()
	var cc := CenterContainer.new()
	UIKit.full_rect(cc)
	root.add_child(cc)
	var col := UIKit.vbox(14)
	col.custom_minimum_size.x = 600
	cc.add_child(col)

	var tiles := UIKit.hbox(14)
	tiles.alignment = BoxContainer.ALIGNMENT_CENTER
	var word := "WORDS"
	for i in word.length():
		var tr := TextureRect.new()
		tr.texture = UIKit.letter_texture(word[i])
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(72, 99)
		tr.pivot_offset = Vector2(36, 50)
		var base := (i - 2) * 3.0
		tr.rotation_degrees = base
		var tw := tr.create_tween().set_loops()
		tw.tween_property(tr, "rotation_degrees", base + 4.0, 1.6 + i * 0.2) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(tr, "rotation_degrees", base - 4.0, 1.6 + i * 0.2) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tiles.add_child(tr)
	col.add_child(tiles)
	col.add_child(UIKit.gap(4))
	col.add_child(UIKit.label("CROSSWORD ROGUELIKE", "TitleLabel", 76, UIKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	col.add_child(UIKit.label("Build words. Build power.", "SubLabel", 24, Color.TRANSPARENT,
		HORIZONTAL_ALIGNMENT_CENTER))
	col.add_child(UIKit.gap(16))

	var buttons := UIKit.vbox(12)
	buttons.custom_minimum_size.x = 380
	buttons.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var entries := [
		["NEW RUN", "ConfirmButton", "modes"],
		["TUTORIAL", "SecondaryButton", "tutorial"],
		["SCHOLARS", "SecondaryButton", "scholars"],
		["THE INDEX", "SecondaryButton", "index"],
		["HOW TO PLAY", "SecondaryButton", "howto"],
		["SETTINGS", "SecondaryButton", "settings"],
	]
	for e: Array in entries:
		var b := UIKit.button(str(e[0]), str(e[1]), 380, 24)
		if str(e[2]) == "tutorial":
			b.tooltip_text = "A short guided practice round: placing words, scoring and the ink."
			b.pressed.connect(Game.start_tutorial)
		else:
			b.pressed.connect(show_page.bind(str(e[2])))
		buttons.add_child(b)
	if not OS.has_feature("web"):
		var quit := UIKit.button("QUIT", "DangerButton", 380, 24)
		quit.pressed.connect(func() -> void: get_tree().quit())
		buttons.add_child(quit)
	col.add_child(buttons)
	col.add_child(UIKit.gap(10))
	col.add_child(UIKit.label("Runs %d   ·   Wins %d   ·   Words found %s   ·   Folios %d" % [
		Meta.runs(), Meta.wins(), UIKit.format_number(Meta.unique_words()), Meta.folios()],
		"MutedLabel", 17, Color.TRANSPARENT, HORIZONTAL_ALIGNMENT_CENTER))

	var credit := UIKit.label("Music: HoliznaCC0 (public domain)", "MutedLabel", 14)
	credit.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	credit.offset_left = 24
	credit.offset_top = -40
	credit.offset_bottom = -16
	root.add_child(credit)
	return root


# ── First launch ──────────────────────────────────────────────────────────────
## New players are offered the practice round once. Either answer counts as seen; the
## TUTORIAL button replays it.
func _offer_tutorial() -> void:
	if UIKit.is_modal_open(self):
		return
	var col := UIKit.vbox(16)
	col.custom_minimum_size.x = 560
	col.add_child(UIKit.label("WELCOME", "TitleLabel", 60, UIKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	col.add_child(UIKit.wrap_label("New here? A two-minute practice round shows you how words score and how to beat the ink.",
		"", 21, UIKit.TEXT_2, HORIZONTAL_ALIGNMENT_CENTER))
	col.add_child(UIKit.gap(6))
	var play := UIKit.button("PLAY THE TUTORIAL", "ConfirmButton", 0, 24)
	play.pressed.connect(func() -> void:
		UIKit.close_modal(_welcome)
		Game.start_tutorial())
	col.add_child(play)
	var skip := UIKit.button("SKIP", "SecondaryButton", 0, 20)
	skip.pressed.connect(func() -> void:
		Meta.set_tutorial_seen()
		UIKit.close_modal(_welcome))
	col.add_child(skip)
	col.add_child(UIKit.label("You can replay it any time from the main menu.", "MutedLabel", 15,
		Color.TRANSPARENT, HORIZONTAL_ALIGNMENT_CENTER))
	_welcome = UIKit.open_modal(self, col)


# ── Modes ─────────────────────────────────────────────────────────────────────
func _mode_details(mode: Dictionary) -> String:
	var chapters := "Endless chapters" if bool(mode["infinite"]) else "%d chapters" % int(mode["antes"])
	var board_size := int(mode["radius"]) * 2 + 1
	var parts := PackedStringArray([chapters, "%d Drafts" % int(mode["lives"]), "Hand %d" % int(mode["hand_size"]),
		"%d×%d board" % [board_size, board_size]])
	if int(mode["gold"]) > 0:
		parts.append("$%d to start" % int(mode["gold"]))
	if float(mode["score_multiplier"]) > 1.0:
		parts.append("easier targets")
	return "  ·  ".join(parts)


func _mode_card(mode: Dictionary, locked: bool) -> PanelContainer:
	var card := UIKit.panel()
	var sb := UIKit.box(UIKit.CARD, 14, 0, Color.TRANSPARENT, 22)
	sb.border_width_top = 8
	sb.border_color = mode["accent"]
	card.add_theme_stylebox_override("panel", sb)
	card.custom_minimum_size = Vector2(400, 400)
	var col := UIKit.vbox(12)
	card.add_child(col)
	col.add_child(UIKit.wrap_label(str(mode["name"]), "HeaderLabel", 34))
	if locked:
		col.add_child(UIKit.label("LOCKED", "StatLabel", 18, UIKit.FAIL))
		col.add_child(UIKit.wrap_label(str(mode["unlock_hint"]), "", 19, UIKit.TEXT_2))
		col.add_child(UIKit.spacer())
		card.modulate = Color(1, 1, 1, 0.6)
		return card
	col.add_child(UIKit.wrap_label(str(mode["desc"]), "", 19, UIKit.TEXT))
	col.add_child(UIKit.wrap_label(_mode_details(mode), "MutedLabel", 16, UIKit.TEXT_2))
	col.add_child(UIKit.spacer())
	return card


func _build_modes() -> Control:
	var parts := _frame("NEW RUN", "Pick a mode. Unlock Scholars for new challenges.")
	var content: VBoxContainer = parts[1]
	var row := UIKit.hbox(26)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(row)
	for mode: Dictionary in GameData.MODES:
		if str(mode["unlock_key"]) != "":
			continue
		var card := _mode_card(mode, false)
		card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var start := UIKit.button("START", "ConfirmButton", 0, 22)
		start.pressed.connect(Game.start_run.bind(str(mode["id"]), 0))
		(card.get_child(0) as VBoxContainer).add_child(start)
		row.add_child(card)
	return parts[0]


# ── Scholars ──────────────────────────────────────────────────────────────────
func _build_scholars() -> Control:
	var parts := _frame("SCHOLARS",
		"Scholars are alternate rule sets. Win with a Scholar to unlock its next Edition (harder targets, fewer Drafts).")
	var content: VBoxContainer = parts[1]
	var row := UIKit.hbox(22)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(row)
	for mode: Dictionary in GameData.MODES:
		var key := str(mode["unlock_key"])
		if key == "":
			continue
		var locked := not Meta.is_mode_unlocked(mode)
		var card := _mode_card(mode, locked)
		card.custom_minimum_size = Vector2(380, 470)
		card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if not locked:
			var col := card.get_child(0) as VBoxContainer
			var edition := Meta.selected_edition(key)
			var max_ed := Meta.max_edition(key)
			var ed_row := UIKit.hbox(8)
			ed_row.alignment = BoxContainer.ALIGNMENT_CENTER
			var prev := UIKit.button("<", "PanelButton", 48)
			prev.disabled = edition <= 0
			prev.pressed.connect(func() -> void:
				Meta.set_selected_edition(key, edition - 1)
				_rebuild())
			ed_row.add_child(prev)
			var ed_label := UIKit.label("%s Edition" % GameData.EDITION_NAMES[edition], "StatLabel", 19,
				UIKit.GOLD if edition > 0 else UIKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
			ed_label.custom_minimum_size.x = 200
			ed_row.add_child(ed_label)
			var next := UIKit.button(">", "PanelButton", 48)
			next.disabled = edition >= max_ed
			next.pressed.connect(func() -> void:
				Meta.set_selected_edition(key, edition + 1)
				_rebuild())
			ed_row.add_child(next)
			col.add_child(ed_row)
			col.add_child(UIKit.wrap_label(GameData.EDITION_DESCS[edition], "MutedLabel", 15, Color.TRANSPARENT,
				HORIZONTAL_ALIGNMENT_CENTER))
			var start := UIKit.button("START", "ConfirmButton", 0, 22)
			start.pressed.connect(Game.start_run.bind(str(mode["id"]), edition))
			col.add_child(start)
		row.add_child(card)
	return parts[0]


# ── The Index ─────────────────────────────────────────────────────────────────
func _build_index() -> Control:
	var parts := _frame("THE INDEX", "Permanent upgrades bought with Folios. Earn Folios at the end of every run.",
		"%d Folios" % Meta.folios())
	var content: VBoxContainer = parts[1]
	var cols := UIKit.hbox(30)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(cols)

	# Left: upgrades + challenges
	var left_scroll := ScrollContainer.new()
	left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_scroll.custom_minimum_size.x = 700
	left_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_child(left_scroll)
	var left := UIKit.vbox(10)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_scroll.add_child(left)
	left.add_child(UIKit.label("UPGRADES", "StatLabel", 20, UIKit.TEXT_2))
	for u: Dictionary in GameData.INDEX_UPGRADES:
		left.add_child(_upgrade_row(u))
	left.add_child(UIKit.gap(8))
	left.add_child(UIKit.label("CHALLENGES", "StatLabel", 20, UIKit.TEXT_2))
	for c: Dictionary in GameData.CHALLENGES:
		left.add_child(_challenge_row(c))

	# Right: Etymology (letter research)
	var right := UIKit.vbox(10)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(right)
	right.add_child(UIKit.label("ETYMOLOGY", "StatLabel", 20, UIKit.TEXT_2))
	right.add_child(UIKit.wrap_label("Research a letter to give it +1 chip in every future run (up to +%d)." %
		GameData.MAX_LETTER_RESEARCH, "SubLabel", 17))
	var grid := GridContainer.new()
	grid.columns = 7
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	right.add_child(grid)
	for i in GameData.ALPHABET.length():
		grid.add_child(_letter_cell(GameData.ALPHABET[i]))
	return parts[0]


func _upgrade_row(u: Dictionary) -> Control:
	var key := str(u["key"])
	var p := UIKit.panel("DarkCard")
	var row := UIKit.hbox(16)
	p.add_child(row)
	var text := UIKit.vbox(2)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_child(UIKit.label(str(u["name"]), "StatLabel", 20))
	text.add_child(UIKit.wrap_label(str(u["desc"]), "SubLabel", 17))
	row.add_child(text)
	var b := UIKit.button("BUY  %d F" % int(u["cost"]), "ConfirmButton", 150, 18)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if Meta.has_upgrade(key):
		b.text = "OWNED"
		b.disabled = true
	elif Meta.folios() < int(u["cost"]):
		b.disabled = true
	b.pressed.connect(func() -> void:
		if Meta.buy_upgrade(key):
			_rebuild())
	row.add_child(b)
	return p


func _challenge_row(c: Dictionary) -> Control:
	var key := str(c["key"])
	var done := Meta.is_challenge_complete(key)
	var p := UIKit.panel("DarkCard")
	var col := UIKit.vbox(6)
	p.add_child(col)
	var top := UIKit.hbox(12)
	var name_label := UIKit.label(str(c["name"]), "StatLabel", 20, UIKit.PASS if done else UIKit.TEXT)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name_label)
	top.add_child(UIKit.label("COMPLETE" if done else "+%d Folios" % int(c["reward"]), "StatLabel", 17,
		UIKit.PASS if done else UIKit.LAVENDER))
	col.add_child(top)
	col.add_child(UIKit.wrap_label(str(c["desc"]), "SubLabel", 17))
	var prog_row := UIKit.hbox(12)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.step = 0.0
	bar.value = 1.0 if done else Meta.challenge_progress(key)
	bar.custom_minimum_size.y = 10
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	prog_row.add_child(bar)
	prog_row.add_child(UIKit.label(Meta.challenge_label(key), "MutedLabel", 15))
	col.add_child(prog_row)
	return p


func _letter_cell(letter: String) -> Control:
	var level := Meta.research_level(letter)
	var base := GameData.letter_base_chips(letter)
	var p := UIKit.panel("DarkCard")
	p.add_theme_stylebox_override("panel", UIKit.box(UIKit.PANEL_LIGHT, 10, 0, Color.TRANSPARENT, 8))
	p.custom_minimum_size = Vector2(118, 0)
	var col := UIKit.vbox(4)
	p.add_child(col)
	var tex := TextureRect.new()
	tex.texture = UIKit.letter_texture(letter)
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex.custom_minimum_size = Vector2(40, 55)
	col.add_child(tex)
	var unit := "chip" if base + level == 1 else "chips"
	var chips_text := "%d %s" % [base, unit] if level == 0 else "%d+%d %s" % [base, level, unit]
	col.add_child(UIKit.label(chips_text, "MutedLabel", 14, UIKit.GOLD if level > 0 else Color.TRANSPARENT,
		HORIZONTAL_ALIGNMENT_CENTER))
	var b := UIKit.button("%d F" % Meta.research_cost(letter), "PanelButton", 0, 15)
	if level >= GameData.MAX_LETTER_RESEARCH:
		b.text = "MAX"
		b.disabled = true
	elif not Meta.can_research(letter):
		b.disabled = true
	b.tooltip_text = "Research %s: +1 chip in every future run." % letter.to_upper()
	b.pressed.connect(func() -> void:
		if Meta.research(letter):
			_rebuild())
	col.add_child(b)
	return p


# ── How to play ───────────────────────────────────────────────────────────────
const HOWTO := """[color=#ffe140]New here? [b]TUTORIAL[/b] on the main menu plays a two-minute guided round.[/color]

[font_size=22][b]The goal[/b][/font_size]
Each Chapter has three rounds: an [b]Exercise[/b], a [b]Test[/b] and an [b]Exam[/b]. Score at least the target in each round to move on. Clear every Chapter to win the run.

[font_size=22][b]Playing words[/b][/font_size]
• You hold 10 tiles, and one more after every Exam. The board starts at 13×13 and grows after the first two Exams.
• Drag tiles from your hand onto the board, or click a tile and then a square.
• One play's tiles must sit in a single row or column with no gaps. The first word must cover the centre star; later plays must connect to words already on the board.
• Press [b]PLAY WORD[/b] (or Enter) to lock the play in. Every new word must be in the dictionary. You get 5 plays per round.
• [b]RESHUFFLE[/b] swaps any tiles in your hand for new ones (3 per round).

[font_size=22][b]Ink[/b][/font_size]
Every round starts with blots of ink on the board, and more appear in later rounds.
• [b]Every other play, each blot creeps toward the centre[/b], always onto the open square nearest the middle. The squares it will take next show a stain, which darkens when the spread comes after your next play. The Ink panel counts down to the next spread.
• Tiles block ink, and you can't place tiles on it. Ink that covers a bonus square ruins it.
• A blot with nowhere left to go is [b]sealed[/b] (it gets a wax seal). Block every way in with your tiles to seal it.
• Words touching a [b]sealed[/b] blot score [b]×2[/b]. Words touching a blot that can still spread are [b]smudged: ×½[/b].
• The board and the score on the left always show the ink as it will be once you play the tiles you've placed, so you can try a placement before you commit.
• Playing a word between spreads is your chance to wall a blot in before it moves.

[font_size=22][b]Scoring[/b][/font_size]
When you press [b]END ROUND[/b] (or run out of plays), every word on the board is scored:
    [b]chips × mult[/b]
• Chips: each letter's chip value (shown on the tile), plus bonuses. [b]DL[/b] / [b]TL[/b] squares double / triple a letter.
• Mult: starts at 1. [b]DW[/b] / [b]TW[/b] squares double / triple the whole word. Then the ink: ×2 per sealed blot touched, ×½ if smudged.
• Lexicons add chips and mult in many ways. Stack them!
• [color=#94c2e0][b]Blue[/b][/color] numbers and tags are chips; [color=#ef6670][b]red[/b][/color] ones are Mult. A Lexicon lights up while it's adding to your score.

[font_size=22][b]Drafts, gold and the Shop[/b][/font_size]
• Miss a target and you lose a [b]Draft[/b] and replay the round. Lose all your Drafts and the run ends.
• Passing a round earns gold. Spend it in the Bookshop on [b]Lexicons[/b] (up to 5) and supplies, then take a free Lexicon.
• Each Exam has a twist, such as no short words, a flood of ink or ink that can't be sealed. Clear an Exam to grow your hand and the board.

[font_size=22][b]Between runs[/b][/font_size]
• Every run earns [b]Folios[/b]. Spend them in [b]The Index[/b] on permanent upgrades and Etymology (letter research).
• Win runs to discover new tiers of Lexicons, unlock [b]Scholars[/b] (new modes) and their harder Editions.

[font_size=22][b]Controls[/b][/font_size]
Enter: play word  ·  Esc: recall tiles / cancel reshuffle  ·  Right-click a blue tile: recall it  ·  Drag tiles in your hand to reorder them
Hover over anything for details: the pips (plays, reshuffles, Drafts), the ink gauge and the drops counting down to its next spread, each word in This Round, and every Lexicon.
"""


func _build_howto() -> Control:
	var parts := _frame("HOW TO PLAY")
	var content: VBoxContainer = parts[1]
	var panel := UIKit.panel("Sidebar")
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(panel)
	var rt := RichTextLabel.new()
	rt.bbcode_enabled = true
	rt.text = HOWTO
	rt.scroll_active = true
	rt.add_theme_font_size_override("normal_font_size", 19)
	rt.add_theme_font_size_override("bold_font_size", 19)
	rt.add_theme_constant_override("line_separation", 4)
	panel.add_child(rt)
	return parts[0]


# ── Settings ──────────────────────────────────────────────────────────────────
func _build_settings() -> Control:
	var parts := _frame("SETTINGS")
	var content: VBoxContainer = parts[1]
	var cc := CenterContainer.new()
	cc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(cc)
	var panel := UIKit.panel("Sidebar")
	cc.add_child(panel)
	var col := UIKit.vbox(18)
	col.custom_minimum_size.x = 620
	panel.add_child(col)
	col.add_child(UIKit.label("AUDIO & DISPLAY", "StatLabel", 20, UIKit.TEXT_2))
	col.add_child(UIKit.audio_settings())
	var skip := UIKit.button("NEXT TRACK", "PanelButton")
	skip.pressed.connect(GameAudio.skip_track)
	col.add_child(skip)
	col.add_child(UIKit.gap(10))
	col.add_child(UIKit.label("PROGRESS", "StatLabel", 20, UIKit.TEXT_2))
	col.add_child(UIKit.wrap_label("Resetting erases Folios, upgrades, unlocks, research and stats. Audio settings are kept.",
		"SubLabel", 17))
	var reset := UIKit.button("RESET PROGRESS", "DangerButton")
	reset.pressed.connect(func() -> void:
		if reset.text == "RESET PROGRESS":
			reset.text = "CLICK AGAIN TO ERASE EVERYTHING"
			return
		Meta.reset_progress()
		reset.text = "PROGRESS RESET"
		reset.disabled = true)
	col.add_child(reset)
	return parts[0]
