## Between-round shop: Lexicons and consumables for gold, plus selling owned Lexicons.
class_name ShopScreen
extends Control

const ITEM_WIDTH := 260

var _items_row: HFlowContainer
var _owned_row: HBoxContainer
var _owned_header: Label
var _gold_label: Label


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
		margin.add_theme_constant_override("margin_" + side, 30)
	root.add_child(margin)
	var col := UIKit.vbox(18)
	margin.add_child(col)

	var head := UIKit.hbox(20)
	head.add_child(UIKit.label("THE BOOKSHOP", "HeaderLabel", 44))
	head.add_child(UIKit.spacer(false))
	_gold_label = UIKit.label("", "TitleLabel", 44, UIKit.GOLD)
	head.add_child(_gold_label)
	col.add_child(head)
	col.add_child(UIKit.label("Spend gold on Lexicons (permanent scoring effects) and supplies. Hover a card for details.",
		"SubLabel", 18))

	# Wrapping row: with both shop upgrades from The Index there can be 7 items.
	var items_scroll := ScrollContainer.new()
	items_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	items_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(items_scroll)
	_items_row = HFlowContainer.new()
	_items_row.alignment = FlowContainer.ALIGNMENT_CENTER
	_items_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_items_row.add_theme_constant_override("h_separation", 18)
	_items_row.add_theme_constant_override("v_separation", 18)
	items_scroll.add_child(_items_row)

	_owned_header = UIKit.label("", "StatLabel", 20, UIKit.TEXT_2)
	col.add_child(_owned_header)
	var owned_scroll := ScrollContainer.new()
	owned_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	owned_scroll.custom_minimum_size.y = 120
	_owned_row = UIKit.hbox(14)
	owned_scroll.add_child(_owned_row)
	col.add_child(owned_scroll)

	var bottom := UIKit.hbox(16)
	bottom.alignment = BoxContainer.ALIGNMENT_END
	var next := UIKit.label(_next_text(), "MutedLabel", 17)
	next.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bottom.add_child(next)
	var leave := UIKit.button("LEAVE SHOP", "NeutralButton", 240, 22)
	leave.pressed.connect(Game.leave_shop)
	bottom.add_child(leave)
	col.add_child(bottom)

	# Deferred: buttons rebuild the very rows they live in.
	Game.hud_changed.connect(refresh, CONNECT_DEFERRED)
	refresh()


func _next_text() -> String:
	if bool(Game.run.mode["no_upgrades"]):
		return "Next: the following stage."
	return "Next: choose a free Lexicon."


func refresh() -> void:
	if Game.state != GameData.State.SHOP:
		return
	var run := Game.run
	_gold_label.text = "$%d" % run.gold

	UIKit.clear(_items_row)
	if Game.shop.items.is_empty():
		_items_row.add_child(UIKit.label("Sold out!", "HeaderLabel", 30, UIKit.MUTED))
	for item: Dictionary in Game.shop.items:
		_items_row.add_child(_item_card(item))

	UIKit.clear(_owned_row)
	_owned_header.text = "YOUR LEXICONS  %d / %d" % [run.lexicons.size(), run.max_lexicons]
	if run.lexicons.is_empty():
		_owned_row.add_child(UIKit.label("None yet.", "MutedLabel", 16))
	for id: String in run.lexicons:
		_owned_row.add_child(_owned_card(id))


func _item_card(item: Dictionary) -> Control:
	var card := UIKit.panel("Card")
	card.custom_minimum_size = Vector2(ITEM_WIDTH, 300)
	var col := UIKit.vbox(10)
	card.add_child(col)
	var is_lex := int(item["type"]) == GameData.ShopItem.LEXICON
	var tag_text := "ITEM"
	var tag_color := UIKit.ORANGE
	var flavor := ""
	if is_lex:
		var lex := GameData.lexicon(str(item["lexicon"]))
		var tier := int(lex.get("tier", 1))
		tag_text = "LEXICON  ·  TIER %d" % tier
		tag_color = UIKit.tier_color(tier)
		flavor = str(lex.get("flavor", ""))
		card.tooltip_text = "%s\n\n\"%s\"" % [lex.get("desc", ""), flavor]
	col.add_child(UIKit.label(tag_text, "MutedLabel", 14, tag_color))
	col.add_child(UIKit.wrap_label(str(item["name"]), "HeaderLabel", 26))
	col.add_child(UIKit.wrap_label(str(item["desc"]), "", 18, UIKit.TEXT))
	if flavor != "":
		var fl := UIKit.wrap_label("\"%s\"" % flavor, "MutedLabel", 15, UIKit.FLAVOR)
		col.add_child(fl)
	col.add_child(UIKit.spacer())

	var blocked := Game.shop.blocked_reason(item, Game.run)
	var buy := UIKit.button("BUY  $%d" % int(item["cost"]), "ConfirmButton", 0, 22)
	if blocked != "":
		buy.text = "%s  ($%d)" % [blocked, int(item["cost"])]
		buy.disabled = true
	buy.pressed.connect(func() -> void:
		if Game.buy(item):
			refresh.call_deferred())
	col.add_child(buy)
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
		Game.sell_lexicon(id)
		refresh.call_deferred())
	wrap.add_child(sell)
	return wrap
