## The tutorial's coach, laid over the game or scoring screen while Game.tutorial is set.
##
## It dims the screen except for what the current step is about (a spotlight with a
## pulsing gold outline) and shows a small bubble beside it: progress dots, a title, one
## or two sentences, and NEXT on steps that are just explanation. While an explanation
## is up the game underneath doesn't take clicks; on steps that ask for a move it does.
##
## The host screen says where things are: tutorial_anchor(name) and tutorial_cell_rect(p)
## return global rects (see GameScreen).
class_name TutorialCoach
extends Control

const BUBBLE_WIDTH := 430.0
const EDGE := 18.0          ## keep the bubble this far inside the screen
const GAP := 26.0           ## space between the bubble and what it points at
const MAX_HOLES := 12
const DIM_EXPLAIN := 0.66   ## shade around the spotlight on NEXT steps
const DIM_ACT := 0.34       ## lighter shade while the player is making a move

const SHADER := """
shader_type canvas_item;
uniform vec4 holes[12];
uniform int hole_count = 0;
uniform vec2 rect_size = vec2(1920.0, 1080.0);
uniform float dim = 0.6;
uniform vec4 tint : source_color = vec4(0.05, 0.03, 0.06, 1.0);

float sd_round_box(vec2 p, vec2 half_size, float r) {
	vec2 q = abs(p) - half_size + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 p = UV * rect_size;
	float a = dim;
	for (int i = 0; i < hole_count; i++) {
		vec4 h = holes[i];
		float d = sd_round_box(p - (h.xy + h.zw * 0.5), h.zw * 0.5, 10.0);
		a = min(a, dim * smoothstep(-1.0, 14.0, d));
	}
	COLOR = vec4(tint.rgb, a);
}
"""

var host: Control
var _shade: ColorRect
var _mat: ShaderMaterial
var _bubble: PanelContainer
var _pips: Pips
var _title: Label
var _text: Label
var _next: Button
var _skip: Button
var _targets: Array[Rect2] = []
var _shown_step: int = -1
var _shown_ready: bool = false
var _dim: float = 0.0
var _dim_tween: Tween


## Adds a coach to `screen` (which must provide tutorial_anchor / tutorial_cell_rect, or
## neither) and returns it.
static func attach(screen: Control) -> TutorialCoach:
	var coach := TutorialCoach.new()
	coach.host = screen
	UIKit.full_rect(coach)
	screen.add_child(coach)
	return coach


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = SHADER
	_mat.shader = shader
	_shade = ColorRect.new()
	_shade.material = _mat
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(_shade)
	add_child(_shade)
	_build_bubble()
	Game.tutorial_changed.connect(_on_tutorial_changed)
	_process(0.0)


func _build_bubble() -> void:
	_bubble = PanelContainer.new()
	_bubble.add_theme_stylebox_override("panel", UIKit.box(UIKit.PANEL, 14, 2, UIKit.GOLD, 18))
	_bubble.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_bubble)
	var col := UIKit.vbox(10)
	_bubble.add_child(col)

	var top := UIKit.hbox(8)
	_pips = Pips.make("dot", 11, UIKit.GOLD, "Tutorial progress")
	_pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_pips)
	top.add_child(UIKit.spacer(false))
	_skip = UIKit.button("SKIP TUTORIAL", "FlatButton", 0, 14)
	_skip.focus_mode = Control.FOCUS_NONE
	_skip.tooltip_text = "Leave the practice round. You can replay it from the main menu."
	_skip.pressed.connect(Game.skip_tutorial)
	top.add_child(_skip)
	col.add_child(top)

	_title = UIKit.label("", "HeaderLabel", 28, UIKit.GOLD)
	col.add_child(_title)
	_text = UIKit.wrap_label("", "", 20, UIKit.TEXT)
	_text.custom_minimum_size.x = BUBBLE_WIDTH - 40.0
	col.add_child(_text)

	var bottom := UIKit.hbox(8)
	bottom.add_child(UIKit.spacer(false))
	_next = UIKit.button("NEXT", "ConfirmButton", 150, 20)
	_next.focus_mode = Control.FOCUS_NONE
	_next.tooltip_text = "Enter"
	_next.pressed.connect(Game.tutorial_next)
	bottom.add_child(_next)
	col.add_child(bottom)


func _on_tutorial_changed() -> void:
	_shown_step = -1   # rebuild the bubble on the next frame


# ── Per frame: follow the layout and the player's progress ───────────────────
func _process(_delta: float) -> void:
	var t := Game.tutorial
	# Dialogs (the pause menu, the wrap-up) sit over the coach; hide it under them.
	if t == null or UIKit.is_modal_open(self):
		visible = false
		return
	visible = true
	var step := t.current()
	var ready := t.wait() == "play" and t.is_ready(Game.board)
	if t.step != _shown_step or ready != _shown_ready:
		_show_step(t, step, ready)
	_targets = _collect_targets(step, ready)
	_place_bubble(step)
	_update_shade()
	queue_redraw()


func _show_step(t: Tutorial, step: Dictionary, ready: bool) -> void:
	var new_step := t.step != _shown_step
	_shown_step = t.step
	_shown_ready = ready
	_pips.set_values(t.step + 1, t.count())
	_title.text = str(step.get("ready_title", step["title"])) if ready else str(step["title"])
	var text := str(step.get("ready_text", step["text"])) if ready else str(step["text"])
	_text.text = text.replace("{target}", str(Tutorial.TARGET))
	var explaining := t.blocks_input()
	_next.visible = explaining
	# On explanation steps the coach takes every click outside the bubble.
	mouse_filter = Control.MOUSE_FILTER_STOP if explaining else Control.MOUSE_FILTER_IGNORE
	var target_dim := 0.0
	if explaining:
		target_dim = DIM_EXPLAIN
	elif t.wait() == "play" or t.wait() == "end_round":
		target_dim = DIM_ACT
	if _dim_tween != null:
		_dim_tween.kill()
	_dim_tween = create_tween()
	_dim_tween.tween_property(self, "_dim", target_dim, 0.25)
	if new_step:
		_bubble.modulate.a = 0.0
		_bubble.create_tween().tween_property(_bubble, "modulate:a", 1.0, 0.2).set_delay(0.08)


## Rects (in this control's space) of everything the step spotlights. Neighbouring board
## squares merge into one hole.
func _collect_targets(step: Dictionary, ready: bool) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	var inv := get_global_transform().affine_inverse()
	var anchors: Array = step.get("anchors", []).duplicate()
	if ready:
		anchors.append_array(step.get("ready_anchors", []))
	if host != null and host.has_method("tutorial_anchor"):
		for a: String in anchors:
			var r: Rect2 = host.call("tutorial_anchor", a)
			if r.has_area():
				rects.append((inv * r).grow(8.0))
	var cells: Array[Rect2] = []
	if host != null and host.has_method("tutorial_cell_rect"):
		for c: Vector2i in step.get("cells", []):
			var r: Rect2 = host.call("tutorial_cell_rect", c)
			if r.has_area():
				cells.append((inv * r).grow(4.0))
	# Merge touching squares (they always line up in a row or column here).
	var merged := true
	while merged:
		merged = false
		for i in cells.size():
			for j in range(i + 1, cells.size()):
				if cells[i].grow(2.0).intersects(cells[j]):
					cells[i] = cells[i].merge(cells[j])
					cells.remove_at(j)
					merged = true
					break
			if merged:
				break
	rects.append_array(cells)
	return rects


func _place_bubble(step: Dictionary) -> void:
	var sz := _bubble.get_combined_minimum_size()
	sz.x = maxf(sz.x, BUBBLE_WIDTH)
	var area := Rect2(Vector2.ZERO, size).grow(-EDGE)
	var pos := (size - sz) / 2.0
	if step.has("at"):
		pos = size * (step["at"] as Vector2) - sz / 2.0
	elif not _targets.is_empty():
		var focus := _targets[0]
		for r: Rect2 in _targets:
			focus = focus.merge(r)
		var c := focus.get_center()
		var options := [
			Vector2(focus.end.x + GAP, c.y - sz.y / 2.0),             # right
			Vector2(focus.position.x - GAP - sz.x, c.y - sz.y / 2.0),  # left
			Vector2(c.x - sz.x / 2.0, focus.end.y + GAP),             # below
			Vector2(c.x - sz.x / 2.0, focus.position.y - GAP - sz.y),  # above
		]
		for o: Vector2 in options:
			var cand := Rect2(_clamp_into(o, sz, area), sz)
			if not _covers_target(cand):
				pos = cand.position
				break
	_bubble.position = _clamp_into(pos, sz, area).round()
	_bubble.size = sz


func _clamp_into(p: Vector2, sz: Vector2, area: Rect2) -> Vector2:
	return Vector2(clampf(p.x, area.position.x, maxf(area.position.x, area.end.x - sz.x)),
		clampf(p.y, area.position.y, maxf(area.position.y, area.end.y - sz.y)))


func _covers_target(r: Rect2) -> bool:
	for t: Rect2 in _targets:
		if r.intersects(t):
			return true
	return false


func _update_shade() -> void:
	var holes := PackedVector4Array()
	for r: Rect2 in _targets:
		if holes.size() >= MAX_HOLES:
			break
		holes.append(Vector4(r.position.x, r.position.y, r.size.x, r.size.y))
	while holes.size() < MAX_HOLES:
		holes.append(Vector4.ZERO)
	_mat.set_shader_parameter("holes", holes)
	_mat.set_shader_parameter("hole_count", mini(_targets.size(), MAX_HOLES))
	_mat.set_shader_parameter("rect_size", size)
	_mat.set_shader_parameter("dim", _dim)


func _draw() -> void:
	var pulse := 0.55 + 0.45 * sin(Time.get_ticks_msec() / 300.0)
	for r: Rect2 in _targets:
		var ring := UIKit.box(Color.TRANSPARENT, 12, 3, Color(UIKit.GOLD, pulse))
		ring.draw_center = false
		draw_style_box(ring, r)


# ── Input ─────────────────────────────────────────────────────────────────────
## While an explanation blocks the game, the top bar (and its MENU button) stays usable.
func _has_point(point: Vector2) -> bool:
	if host != null and host.has_method("tutorial_anchor"):
		var bar: Rect2 = host.call("tutorial_anchor", "top_bar")
		if bar.has_area() and (get_global_transform().affine_inverse() * bar).has_point(point):
			return false
	return Rect2(Vector2.ZERO, size).has_point(point)


## Enter moves explanation steps on; on other steps it reaches the game as usual.
func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or Game.tutorial == null:
		return
	if UIKit.is_modal_open(self):
		return
	if Game.tutorial.blocks_input():
		if key.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			Game.tutorial_next()
		get_viewport().set_input_as_handled()
