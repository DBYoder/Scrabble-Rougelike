## A row of glyphs used as a counter: `on` of `total` drawn solid, the rest faint
## (plays left, reshuffles, Drafts, the ink countdown, the stage of a chapter).
class_name Pips
extends Control

var kind: String = "dot"
var color: Color = UIKit.TEXT
var pip: float = 16.0      ## size of one glyph
var gap: float = 3.0
var _on: int = 0
var _total: int = 0


static func make(p_kind: String, p_pip: float, p_color: Color, tip: String = "") -> Pips:
	var p := Pips.new()
	p.kind = p_kind
	p.pip = p_pip
	p.color = p_color
	p.tooltip_text = tip
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_PASS   # an empty tooltip falls through to the parent
	return p


func set_values(on: int, total: int, p_color: Color = color) -> void:
	_on = on
	_total = maxi(total, on)
	color = p_color
	custom_minimum_size = Vector2(maxf(0.0, _total * (pip + gap) - gap), pip)
	queue_redraw()


func _draw() -> void:
	for i in _total:
		var r := Rect2(Vector2(i * (pip + gap), (size.y - pip) / 2.0), Vector2(pip, pip))
		Glyph.draw_shape(self, kind, r, color, i < _on)
