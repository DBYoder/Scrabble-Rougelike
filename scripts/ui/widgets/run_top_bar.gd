## Run HUD strip shown above the game, shop and upgrade screens:
## chapter / stage, the Exam rule, the Glossary letter, Drafts, gold and the pause menu.
class_name RunTopBar
extends PanelContainer

var _chapter: Label
var _badge: PanelContainer
var _badge_label: Label
var _featured: Label
var _mode: Label
var _lives: Label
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
	_badge = UIKit.panel("Badge")
	_badge_label = UIKit.label("", "StatLabel", 16)
	_badge.add_child(_badge_label)
	_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_badge)
	_mode = UIKit.label("", "MutedLabel", 16)
	row.add_child(_mode)

	row.add_child(UIKit.spacer(false))

	_featured = UIKit.label("", "StatLabel", 18, UIKit.GOLD)
	_featured.tooltip_text = "The Glossary: this letter scores double chips this round."
	_featured.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(_featured)
	_lives = UIKit.label("", "StatLabel", 22, UIKit.LIVES)
	_lives.tooltip_text = "Drafts: miss a target and you lose one. Lose them all and the run ends."
	_lives.mouse_filter = Control.MOUSE_FILTER_PASS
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
	_chapter.text = run.chapter_label()
	var boss := run.boss_modifier()
	_badge.visible = run.is_boss()
	_badge_label.text = "EXAM: %s" % GameData.boss_name(boss) if boss != GameData.Boss.NONE else "EXAM"
	_badge.tooltip_text = GameData.boss_desc(boss)
	var mode_text := str(run.mode.get("name", ""))
	if run.edition > 0:
		mode_text += "  ·  %s Edition" % GameData.EDITION_NAMES[run.edition]
	_mode.text = mode_text
	_featured.visible = run.has_lexicon("glossary")
	_featured.text = "Glossary: %s" % run.featured_letter.to_upper()
	_lives.text = "Drafts %d/%d" % [run.lives, run.max_lives]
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
	col.add_child(UIKit.label(Game.run.chapter_label(), "SubLabel", 0, Color.TRANSPARENT,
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
	var abandon := UIKit.button("ABANDON RUN", "DangerButton")
	abandon.pressed.connect(func() -> void:
		if abandon.text == "ABANDON RUN":
			abandon.text = "CLICK AGAIN TO ABANDON"
			return
		UIKit.close_modal(_pause_overlay)
		Game.quit_to_menu())
	col.add_child(abandon)
	col.add_child(UIKit.label("Abandoning ends the run without rewards.", "MutedLabel", 0,
		Color.TRANSPARENT, HORIZONTAL_ALIGNMENT_CENTER))
	_pause_overlay = UIKit.open_modal(self, col)
