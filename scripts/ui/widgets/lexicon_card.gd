## A Lexicon (joker) card: name, tier stripe and description, with the flavour text as a
## hover tooltip. `flash()` pulses the card when its effect fires during scoring.
class_name LexiconCard
extends PanelContainer

var lexicon_id: String = ""
var _style: StyleBoxFlat


func setup(id: String, show_desc: bool = true, desc_size: int = 15) -> LexiconCard:
	lexicon_id = id
	var lex := GameData.lexicon(id)
	var tier := int(lex.get("tier", 1))
	_style = UIKit.box(UIKit.CARD, 10, 0, Color.TRANSPARENT, 10)
	_style.border_width_left = 6
	_style.border_color = UIKit.tier_color(tier)
	_style.content_margin_left = 14
	add_theme_stylebox_override("panel", _style)
	mouse_filter = Control.MOUSE_FILTER_PASS
	tooltip_text = "%s\n\n%s\n\n\"%s\"" % [lex.get("name", id), lex.get("desc", ""), lex.get("flavor", "")]

	var col := UIKit.vbox(4)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(col)
	var name_label := UIKit.label(str(lex.get("name", id)), "StatLabel", 18)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(name_label)
	if show_desc:
		var desc := UIKit.wrap_label(str(lex.get("desc", "")), "SubLabel", desc_size)
		desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(desc)
	pivot_offset = size / 2.0
	resized.connect(func() -> void: pivot_offset = size / 2.0)
	return self


func flash() -> void:
	var tw := create_tween()
	tw.tween_property(_style, "bg_color", UIKit.GOLD.darkened(0.25), 0.08)
	tw.parallel().tween_property(self, "scale", Vector2(1.06, 1.06), 0.08)
	tw.tween_property(_style, "bg_color", UIKit.CARD, 0.35)
	tw.parallel().tween_property(self, "scale", Vector2.ONE, 0.35)
