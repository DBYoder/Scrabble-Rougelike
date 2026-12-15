## A Lexicon card: a tier stripe, the name and the effect as a value pill (blue = chips,
## red = Mult) with a few words saying when it applies. The full rule and the flavour
## text are in the tooltip. `set_active()` lights the card while it adds to the current
## score preview; `flash()` pulses it when its effect fires during scoring.
class_name LexiconCard
extends PanelContainer

const ACTIVE_BG := Color(0.47, 0.37, 0.30)

var lexicon_id: String = ""
var _style: StyleBoxFlat
var _base_bg: Color = UIKit.CARD
var _name_label: Label


## `show_when` adds the condition line under the name (off for the small owned-Lexicon chips).
func setup(id: String, show_when: bool = true) -> LexiconCard:
	lexicon_id = id
	var lex := GameData.lexicon(id)
	var tier := int(lex.get("tier", 1))
	_style = UIKit.box(UIKit.CARD, 10, 0, Color.TRANSPARENT, 8)
	_style.border_width_left = 5
	_style.border_color = UIKit.tier_color(tier)
	_style.content_margin_left = 12
	_style.content_margin_right = 10
	add_theme_stylebox_override("panel", _style)
	mouse_filter = Control.MOUSE_FILTER_PASS
	tooltip_text = tooltip_for(id)

	var col := UIKit.vbox(2)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(col)
	var top := UIKit.hbox(8)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(top)
	_name_label = UIKit.label(str(lex.get("name", id)), "StatLabel", 17)
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_label.clip_text = true
	top.add_child(_name_label)
	top.add_child(tag_pill(id, 15))
	if show_when:
		var when := UIKit.label(str(tag(id)[2]), "MutedLabel", 14, UIKit.TEXT_2)
		when.mouse_filter = Control.MOUSE_FILTER_IGNORE
		when.clip_text = true
		col.add_child(when)
	pivot_offset = size / 2.0
	resized.connect(func() -> void: pivot_offset = size / 2.0)
	return self


## [value, kind, condition] for a Lexicon, e.g. ["+5", "chips", "per letter"].
static func tag(id: String) -> Array:
	var t: Array = GameData.lexicon(id).get("tag", ["", "util", ""])
	return t


## The Lexicon's value pill ("+5" in blue, "×2" in red...).
static func tag_pill(id: String, font_size: int = 15) -> PanelContainer:
	var t := tag(id)
	return UIKit.pill(str(t[0]), str(t[1]), font_size)


## The effect for a big card (shop, Lexicon picks): a large value pill over the condition.
static func effect_block(id: String, pill_size: int = 26, text_size: int = 19) -> VBoxContainer:
	var t := tag(id)
	var col := UIKit.vbox(8)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := UIKit.hbox(0)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(UIKit.pill(str(t[0]), str(t[1]), pill_size))
	col.add_child(row)
	var when := UIKit.wrap_label(str(t[2]), "", text_size, UIKit.TEXT)
	when.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(when)
	return col


static func tooltip_for(id: String) -> String:
	var lex := GameData.lexicon(id)
	return "%s  ·  Tier %d\n%s\n\n\"%s\"" % [lex.get("name", id), int(lex.get("tier", 1)),
		lex.get("desc", ""), lex.get("flavor", "")]


## Lights the card while its effect is part of the score preview.
func set_active(on: bool) -> void:
	_base_bg = ACTIVE_BG if on else UIKit.CARD
	_style.bg_color = _base_bg
	if on:
		_name_label.add_theme_color_override("font_color", UIKit.GOLD)
	else:
		_name_label.remove_theme_color_override("font_color")


func flash() -> void:
	var tw := create_tween()
	tw.tween_property(_style, "bg_color", UIKit.GOLD.darkened(0.25), 0.08)
	tw.parallel().tween_property(self, "scale", Vector2(1.06, 1.06), 0.08)
	tw.tween_property(_style, "bg_color", _base_bg, 0.35)
	tw.parallel().tween_property(self, "scale", Vector2.ONE, 0.35)
