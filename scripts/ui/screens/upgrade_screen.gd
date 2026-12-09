## Free Lexicon pick after the shop (and the starter pick at the start of a run).
class_name UpgradeScreen
extends Control

var _options_row: HBoxContainer
var _full_note: Label
var _owned_row: HBoxContainer
var _owned_box: VBoxContainer


func _ready() -> void:
	var root := UIKit.vbox(0)
	UIKit.full_rect(root)
	add_child(root)
	root.add_child(RunTopBar.new())

	var margin := MarginContainer.new()
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 60)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 36)
	root.add_child(margin)
	var col := UIKit.vbox(18)
	margin.add_child(col)

	var starter := Game.run.is_starter_pick
	col.add_child(UIKit.label("CHOOSE YOUR FIRST LEXICON" if starter else "CHOOSE A LEXICON", "TitleLabel", 54,
		Color.TRANSPARENT, HORIZONTAL_ALIGNMENT_CENTER))
	col.add_child(UIKit.label("Lexicons stay with you for the whole run and change how words score.",
		"SubLabel", 20, Color.TRANSPARENT, HORIZONTAL_ALIGNMENT_CENTER))
	_full_note = UIKit.label("Your Lexicon slots are full. Sell one below to make room, or skip.", "StatLabel", 18,
		UIKit.FAIL, HORIZONTAL_ALIGNMENT_CENTER)
	col.add_child(_full_note)

	_options_row = UIKit.hbox(24)
	_options_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_options_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_options_row)

	_owned_box = UIKit.vbox(8)
	_owned_box.add_child(UIKit.label("YOUR LEXICONS", "StatLabel", 18, UIKit.TEXT_2))
	_owned_row = UIKit.hbox(14)
	_owned_box.add_child(_owned_row)
	col.add_child(_owned_box)

	var bottom := UIKit.hbox(16)
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	if not starter:
		var skip := UIKit.button("SKIP", "SecondaryButton", 200, 20)
		skip.pressed.connect(Game.skip_upgrade)
		bottom.add_child(skip)
	col.add_child(bottom)

	Game.hud_changed.connect(refresh, CONNECT_DEFERRED)
	refresh()


func refresh() -> void:
	if Game.state != GameData.State.UPGRADE:
		return
	var run := Game.run
	var full := not run.can_add_lexicon()
	_full_note.visible = full

	UIKit.clear(_options_row)
	for id: String in Game.upgrade_options:
		_options_row.add_child(_option_card(id, full))

	_owned_box.visible = full
	UIKit.clear(_owned_row)
	if full:
		for id: String in run.lexicons:
			_owned_row.add_child(_owned_card(id))


func _option_card(id: String, full: bool) -> Control:
	var lex := GameData.lexicon(id)
	var tier := int(lex.get("tier", 1))
	var card := UIKit.panel()
	card.add_theme_stylebox_override("panel", UIKit.box(UIKit.CARD, 14, 3, UIKit.tier_color(tier), 20))
	card.custom_minimum_size = Vector2(330, 380)
	card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var col := UIKit.vbox(12)
	card.add_child(col)
	col.add_child(UIKit.label("TIER %d" % tier, "MutedLabel", 14, UIKit.tier_color(tier)))
	col.add_child(UIKit.wrap_label(str(lex.get("name", id)), "HeaderLabel", 32))
	col.add_child(UIKit.wrap_label(str(lex.get("desc", "")), "", 20, UIKit.TEXT))
	col.add_child(UIKit.wrap_label("\"%s\"" % lex.get("flavor", ""), "MutedLabel", 16, UIKit.FLAVOR))
	col.add_child(UIKit.spacer())
	var take := UIKit.button("TAKE", "ConfirmButton", 0, 22)
	if full:
		take.text = "SLOTS FULL"
		take.disabled = true
	take.pressed.connect(Game.choose_upgrade.bind(id))
	col.add_child(take)

	card.pivot_offset = card.custom_minimum_size / 2.0
	card.mouse_entered.connect(func() -> void:
		card.create_tween().tween_property(card, "scale", Vector2(1.03, 1.03), 0.1))
	card.mouse_exited.connect(func() -> void:
		card.create_tween().tween_property(card, "scale", Vector2.ONE, 0.1))
	return card


func _owned_card(id: String) -> Control:
	var wrap := UIKit.vbox(6)
	var card := LexiconCard.new()
	card.setup(id, false)
	card.custom_minimum_size.x = 210
	wrap.add_child(card)
	var sell := UIKit.button("SELL  +$%d" % RunState.sell_value(id), "DangerButton", 0, 16)
	sell.pressed.connect(func() -> void:
		if sell.text.begins_with("SELL"):
			sell.text = "CONFIRM SELL"
			return
		Game.sell_lexicon(id))
	wrap.add_child(sell)
	return wrap
