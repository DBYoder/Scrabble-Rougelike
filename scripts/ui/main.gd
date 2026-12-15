## Root of the UI. Applies the theme, swaps screens when the game state changes and
## hosts the modal layer (Exam preview, chapter-cleared) and toast messages.
extends Control

var _host: Control
var _modal_layer: Control
var _toast: PanelContainer
var _toast_label: Label
var _toast_tween: Tween
var _screen: Control
var _screen_kind: String = ""
var _boss_overlay: Control
var _progress_overlay: Control
var _tutorial_overlay: Control


func _ready() -> void:
	theme = UIKit.build_theme()
	UIKit.full_rect(self)

	var bg := ColorRect.new()
	bg.color = UIKit.BG
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(bg)
	add_child(bg)

	_host = Control.new()
	_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(_host)
	add_child(_host)

	_modal_layer = Control.new()
	_modal_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_modal_layer.add_to_group("modal_host")
	UIKit.full_rect(_modal_layer)
	add_child(_modal_layer)

	_build_toast()

	Game.state_changed.connect(_on_state_changed)
	Game.message.connect(show_toast)
	Game.life_lost.connect(_on_life_lost)
	Game.boss_preview_requested.connect(_show_boss_preview)
	Game.progression_requested.connect(_show_progression)
	Game.tutorial_finished.connect(_show_tutorial_done)
	_on_state_changed(Game.state)


# ── Screens ───────────────────────────────────────────────────────────────────
func _kind_for(state: int) -> String:
	if state == GameData.State.MAIN_MENU:
		return "menu"
	if state == GameData.State.DRAWING or state == GameData.State.PLACEMENT:
		return "game"
	if state == GameData.State.SCORING:
		return "scoring"
	if state == GameData.State.SHOP:
		return "shop"
	if state == GameData.State.UPGRADE:
		return "upgrade"
	return "end"


func _on_state_changed(state: int) -> void:
	var kind := _kind_for(state)
	if kind == _screen_kind and _screen != null:
		if _screen.has_method("refresh"):
			_screen.call("refresh")
		return
	_screen_kind = kind
	if _screen != null:
		_screen.queue_free()
		_screen = null
	# Any dialog left over from the previous screen no longer applies. (The Exam preview
	# is opened just after the state change, so it is never caught here.)
	for c in _modal_layer.get_children():
		UIKit.close_modal(c as Control)

	var screen: Control
	if kind == "menu":
		screen = MainMenu.new()
	elif kind == "game":
		screen = GameScreen.new()
	elif kind == "scoring":
		screen = ScoringScreen.new()
	elif kind == "shop":
		screen = ShopScreen.new()
	elif kind == "upgrade":
		screen = UpgradeScreen.new()
	else:
		screen = EndScreen.new()
	UIKit.full_rect(screen)
	_host.add_child(screen)
	_screen = screen
	screen.modulate.a = 0.0
	screen.create_tween().tween_property(screen, "modulate:a", 1.0, 0.22)


# ── Toasts ────────────────────────────────────────────────────────────────────
func _build_toast() -> void:
	var holder := CenterContainer.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Just under the top bar, clear of the buttons and the hand.
	holder.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	holder.offset_top = 76
	holder.offset_bottom = 136
	add_child(holder)
	_toast = UIKit.panel("DarkCard")
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_label = UIKit.label("", "StatLabel", 20, Color.TRANSPARENT, HORIZONTAL_ALIGNMENT_CENTER)
	_toast.add_child(_toast_label)
	_toast.modulate.a = 0.0
	holder.add_child(_toast)


func show_toast(text: String, is_error: bool = false) -> void:
	if _screen_kind == "game" and Game.state == GameData.State.PLACEMENT:
		return   # the game screen shows messages in its hint line, clear of the board
	_toast_label.text = text
	_toast_label.add_theme_color_override("font_color", UIKit.FAIL if is_error else UIKit.PASS)
	if _toast_tween != null:
		_toast_tween.kill()
	_toast.modulate.a = 1.0
	_toast_tween = _toast.create_tween()
	_toast_tween.tween_interval(2.4 if is_error else 1.6)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.5)


func _on_life_lost(remaining: int) -> void:
	if remaining > 0:
		show_toast("Target missed: a Draft is lost. %d remaining." % remaining, true)


# ── Exam preview ──────────────────────────────────────────────────────────────
func _show_boss_preview() -> void:
	var run := Game.run
	var boss := run.boss_modifier()
	var col := UIKit.vbox(14)
	col.custom_minimum_size.x = 560
	col.add_child(UIKit.label("EXAM", "TitleLabel", 72, UIKit.ORANGE, HORIZONTAL_ALIGNMENT_CENTER))
	col.add_child(UIKit.label(run.chapter_label(), "SubLabel", 0, Color.TRANSPARENT, HORIZONTAL_ALIGNMENT_CENTER))
	col.add_child(UIKit.gap(6))
	col.add_child(UIKit.label(GameData.boss_name(boss), "HeaderLabel", 30, UIKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	col.add_child(UIKit.wrap_label(GameData.boss_desc(boss), "", 22, UIKit.TEXT_2, HORIZONTAL_ALIGNMENT_CENTER))
	col.add_child(UIKit.gap(6))
	col.add_child(UIKit.label("Target: %s" % UIKit.format_number(run.current_target()), "StatLabel", 26,
		UIKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	var speed := run.ink_speed()
	col.add_child(UIKit.label("Ink: %d blots, spreading %d square%s %s" % [run.ink_blots(), speed,
		"" if speed == 1 else "s", "after every play" if run.ink_interval() == 1 else "every other play"],
		"SubLabel", 20, Color.TRANSPARENT, HORIZONTAL_ALIGNMENT_CENTER))
	col.add_child(UIKit.label("Clear it to grow the board and earn %d gold." % run.current_gold_reward(),
		"MutedLabel", 0, Color.TRANSPARENT, HORIZONTAL_ALIGNMENT_CENTER))
	col.add_child(UIKit.gap(8))
	var go := UIKit.button("FACE IT", "BossButton", 0, 24)
	go.pressed.connect(func() -> void:
		UIKit.close_modal(_boss_overlay)
		_boss_overlay = null
		Game.proceed_from_boss_preview())
	col.add_child(go)
	_boss_overlay = UIKit.open_modal(self, col)


# ── Tutorial finished ─────────────────────────────────────────────────────────
## What a real run adds on top of the practice round, one line each, then the way in.
func _show_tutorial_done() -> void:
	var col := UIKit.vbox(16)
	col.custom_minimum_size.x = 620
	col.add_child(UIKit.label("YOU'RE READY", "TitleLabel", 60, UIKit.PASS, HORIZONTAL_ALIGNMENT_CENTER))
	col.add_child(UIKit.label("A real run adds a few things:", "SubLabel", 21, Color.TRANSPARENT,
		HORIZONTAL_ALIGNMENT_CENTER))
	col.add_child(UIKit.gap(4))

	var stages := Pips.make("dot", 15, UIKit.GOLD)
	stages.set_values(3, 3)
	var drafts := Pips.make("page", 22, UIKit.LIVES)
	drafts.set_values(3, 3)
	var gold := UIKit.label("$", "StatLabel", 28, UIKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	var rows := [
		[stages, "6 Chapters of 3 rounds. The third round of each is an Exam with a twist."],
		[gold, "Passing a round earns gold. Spend it on Lexicons in the Bookshop."],
		[drafts, "Miss a target and you lose a Draft. Lose all three and the run ends."],
	]
	for row: Array in rows:
		var h := UIKit.hbox(18)
		var icon_slot := CenterContainer.new()
		icon_slot.custom_minimum_size = Vector2(84, 0)
		icon_slot.add_child(row[0])
		h.add_child(icon_slot)
		var l := UIKit.wrap_label(str(row[1]), "", 20, UIKit.TEXT)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		col.add_child(h)

	col.add_child(UIKit.gap(8))
	var buttons := UIKit.hbox(16)
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	var start := UIKit.button("START A RUN", "ConfirmButton", 240, 22)
	start.pressed.connect(func() -> void:
		UIKit.close_modal(_tutorial_overlay)
		_tutorial_overlay = null
		Game.start_run("standard"))
	buttons.add_child(start)
	var menu := UIKit.button("MAIN MENU", "SecondaryButton", 200, 22)
	menu.pressed.connect(func() -> void:
		UIKit.close_modal(_tutorial_overlay)
		_tutorial_overlay = null
		Game.quit_to_menu())
	buttons.add_child(menu)
	col.add_child(buttons)
	_tutorial_overlay = UIKit.open_modal(self, col)


# ── Chapter cleared ───────────────────────────────────────────────────────────
func _show_progression(rewards: Dictionary) -> void:
	var col := UIKit.vbox(14)
	col.custom_minimum_size.x = 560
	col.add_child(UIKit.label("CHAPTER CLEARED!", "TitleLabel", 56, UIKit.PASS, HORIZONTAL_ALIGNMENT_CENTER))
	col.add_child(UIKit.label("Chapter %d begins." % Game.run.ante, "SubLabel", 22, Color.TRANSPARENT,
		HORIZONTAL_ALIGNMENT_CENTER))
	col.add_child(UIKit.gap(8))
	if bool(rewards.get("board_expanded", false)):
		col.add_child(UIKit.label("The board grows from %d×%d to %d×%d" % [
			rewards["prev_size"], rewards["prev_size"], rewards["new_size"], rewards["new_size"]],
			"StatLabel", 24, UIKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	col.add_child(UIKit.label("Hand size: %d tiles" % int(rewards.get("hand_size", Game.run.hand_size)),
		"StatLabel", 22, UIKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	col.add_child(UIKit.gap(10))
	var go := UIKit.button("ONWARD", "ConfirmButton", 0, 24)
	go.pressed.connect(func() -> void:
		UIKit.close_modal(_progress_overlay)
		_progress_overlay = null
		Game.proceed_from_progression())
	col.add_child(go)
	_progress_overlay = UIKit.open_modal(self, col)
