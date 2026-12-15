## Run HUD strip shown above the game, shop and upgrade screens: the chapter with its
## three stages as dots, the Exam rule, the Glossary letter as a tile, Drafts as pages,
## gold and the pause menu.
class_name RunTopBar
extends PanelContainer

var _chapter: Label
var _stage_pips: Pips
var _stage: Label
var _badge: PanelContainer
var _badge_label: Label
var _featured: HBoxContainer
var _featured_letter: Label
var _mode: Label
var _lives: Pips
var _gold: Label
var _last_gold: int = -1
var _pause_overlay: Control


func _ready() -> void:
	theme_type_variation = "TopBar"
	custom_minimum_size.y = 64
	var row := UIKit.hbox(22)
	add_child(row)

	_chapter = UIKit.label("", "StatLabel", 22)
	row.add_child(_chapter)
	_stage_pips = Pips.make("dot", 13, UIKit.GOLD, "Each chapter: Exercise, Test, then the Exam.")
	row.add_child(_stage_pips)
	_stage = UIKit.label("", "StatLabel", 22)
	row.add_child(_stage)
	_badge = UIKit.panel("Badge")
	_badge_label = UIKit.label("", "StatLabel", 16)
	_badge.add_child(_badge_label)
	_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_badge)
	_mode = UIKit.label("", "MutedLabel", 16)
	row.add_child(_mode)

	row.add_child(UIKit.spacer(false))

	# The Glossary's featured letter: a small gold-edged tile and its ×2.
	_featured = UIKit.hbox(6)
	_featured.tooltip_text = "The Glossary: this letter scores double chips this round."
	_featured.mouse_filter = Control.MOUSE_FILTER_PASS
	var tile := PanelContainer.new()
	var tile_box := UIKit.box(UIKit.TILE_FACE, 5, 2, UIKit.GOLD)
	tile_box.content_margin_left = 6
	tile_box.content_margin_right = 6
	tile.add_theme_stylebox_override("panel", tile_box)
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_featured_letter = UIKit.label("", "", 20, UIKit.TILE_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_featured_letter.add_theme_font_override("font", UIKit.display_font())
	_featured_letter.custom_minimum_size.x = 16
	tile.add_child(_featured_letter)
	_featured.add_child(tile)
	_featured.add_child(UIKit.pill("×2", "chips", 14))
	row.add_child(_featured)
	_lives = Pips.make("page", 22, UIKit.LIVES)
	row.add_child(_lives)
	_gold = UIKit.label("", "StatLabel", 24, UIKit.GOLD)
	_gold.tooltip_text = "Gold: earned by passing rounds, spent in the Shop."
	_gold.mouse_filter = Control.MOUSE_FILTER_PASS
	_gold.pivot_offset = Vector2(20, 14)
	row.add_child(_gold)
	var menu := UIKit.button("MENU", "FlatButton")
	menu.pressed.connect(open_pause_menu)
	row.add_child(menu)

	Game.hud_changed.connect(refresh)
	refresh()


func refresh() -> void:
	var run := Game.run
	_chapter.text = "Chapter %d" % run.ante if run.infinite else "Chapter %d / %d" % [run.ante, run.max_antes]
	_stage_pips.set_values(run.blind + 1, 3)
	_stage.text = run.stage_name()
	var practice := Game.tutorial != null
	if practice:
		_chapter.text = "Practice round"
	_stage_pips.visible = not practice
	_stage.visible = not practice
	var boss := run.boss_modifier()
	_badge.visible = run.is_boss()
	_badge_label.text = "EXAM: %s" % GameData.boss_name(boss) if boss != GameData.Boss.NONE else "EXAM"
	_badge.tooltip_text = GameData.boss_desc(boss)
	var mode_text := str(run.mode.get("name", ""))
	if run.edition > 0:
		mode_text += "  ·  %s Edition" % GameData.EDITION_NAMES[run.edition]
	_mode.text = "" if practice else mode_text
	_featured.visible = run.has_lexicon("glossary")
	_featured_letter.text = run.featured_letter.to_upper()
	_lives.set_values(run.lives, run.max_lives)
	_lives.tooltip_text = "Drafts: %d of %d left. Miss a target and you lose one; lose them all and the run ends." % [
		run.lives, run.max_lives]
	_gold.text = "$%d" % run.gold
	if _last_gold >= 0 and run.gold != _last_gold:
		var tw := _gold.create_tween()
		tw.tween_property(_gold, "scale", Vector2(1.25, 1.25), 0.08)
		tw.tween_property(_gold, "scale", Vector2.ONE, 0.2)
	_last_gold = run.gold


# ── Pause menu ────────────────────────────────────────────────────────────────
func open_pause_menu() -> void:
	if UIKit.is_modal_open(self):
		return
	var col := UIKit.vbox(18)
	col.custom_minimum_size.x = 520
	col.add_child(UIKit.label("PAUSED", "HeaderLabel", 0, Color.TRANSPARENT, HORIZONTAL_ALIGNMENT_CENTER))
	col.add_child(UIKit.label("Practice round" if Game.tutorial != null else Game.run.chapter_label(),
		"SubLabel", 0, Color.TRANSPARENT,
		HORIZONTAL_ALIGNMENT_CENTER))
	col.add_child(UIKit.gap(4))
	col.add_child(UIKit.audio_settings())
	var skip := UIKit.button("NEXT TRACK", "PanelButton")
	skip.pressed.connect(GameAudio.skip_track)
	col.add_child(skip)
	col.add_child(UIKit.gap(4))
	var resume := UIKit.button("RESUME", "ConfirmButton")
	resume.pressed.connect(func() -> void: UIKit.close_modal(_pause_overlay))
	col.add_child(resume)
	var practice := Game.tutorial != null
	var leave_text := "LEAVE TUTORIAL" if practice else "ABANDON RUN"
	var abandon := UIKit.button(leave_text, "DangerButton")
	abandon.pressed.connect(func() -> void:
		if abandon.text == leave_text and not practice:
			abandon.text = "CLICK AGAIN TO ABANDON"
			return
		UIKit.close_modal(_pause_overlay)
		Game.quit_to_menu())
	col.add_child(abandon)
	col.add_child(UIKit.label("You can replay it from the main menu." if practice
		else "Abandoning ends the run without rewards.", "MutedLabel", 0,
		Color.TRANSPARENT, HORIZONTAL_ALIGNMENT_CENTER))
	_pause_overlay = UIKit.open_modal(self, col)
