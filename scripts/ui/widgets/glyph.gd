## A small drawn icon: "drop" (ink), "seal" (wax seal), "tile", "page" (a Draft) or "dot".
## `draw_shape` is shared with Pips, which draws a row of them as a counter.
class_name Glyph
extends Control

var kind: String = "dot"
var color: Color = UIKit.TEXT
var filled: bool = true


## A glyph `px` pixels square. Hover text goes in `tip`.
static func make(p_kind: String, px: float, p_color: Color, tip: String = "") -> Glyph:
	var g := Glyph.new()
	g.kind = p_kind
	g.color = p_color
	g.custom_minimum_size = Vector2(px, px)
	g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	g.tooltip_text = tip
	g.mouse_filter = Control.MOUSE_FILTER_PASS   # an empty tooltip falls through to the parent
	return g


func _draw() -> void:
	draw_shape(self, kind, Rect2(Vector2.ZERO, size), color, filled)


## Draws `kind` centred in `r`. An unfilled shape is drawn faintly, as an empty slot.
static func draw_shape(ci: CanvasItem, p_kind: String, r: Rect2, p_color: Color, p_filled: bool = true) -> void:
	var col := p_color if p_filled else Color(p_color, p_color.a * 0.22)
	var c := r.get_center()
	var s := minf(r.size.x, r.size.y)
	match p_kind:
		"drop":
			var rad := s * 0.30
			var body := c + Vector2(0, s * 0.13)
			var tip := c + Vector2(0, -s * 0.44)
			var ang := 0.42   # where the sides leave the round body
			ci.draw_colored_polygon(PackedVector2Array([tip,
				body + Vector2(-cos(ang), -sin(ang)) * rad,
				body + Vector2(cos(ang), -sin(ang)) * rad]), col)
			ci.draw_circle(body, rad, col)
			if p_filled:
				ci.draw_circle(body + Vector2(-rad * 0.35, -rad * 0.3), rad * 0.22, Color(1, 1, 1, 0.22))
		"seal":
			ci.draw_circle(c, s * 0.46, col)
			ci.draw_arc(c, s * 0.33, 0, TAU, 20, col.lightened(0.35), maxf(1.2, s * 0.06), true)
			BoardView.draw_star(ci, c, s * 0.19, col.lightened(0.5))
		"tile", "page":
			var w := s * (0.70 if p_kind == "tile" else 0.66)
			var h := s * 0.88
			var tr := Rect2(c - Vector2(w, h) / 2.0, Vector2(w, h))
			if p_kind == "tile":
				UIKit.box(col, maxi(2, int(s * 0.14))).draw(ci.get_canvas_item(), tr)
			else:
				var f := w * 0.36   # folded corner
				ci.draw_colored_polygon(PackedVector2Array([tr.position, tr.position + Vector2(w - f, 0),
					tr.position + Vector2(w, f), tr.end, tr.position + Vector2(0, h)]), col)
				ci.draw_colored_polygon(PackedVector2Array([tr.position + Vector2(w - f, 0),
					tr.position + Vector2(w - f, f), tr.position + Vector2(w, f)]), col.lightened(0.4))
		_:
			ci.draw_circle(c, s * 0.34, col)
