## One letter tile: the tile artwork plus its chip value. Used in the hand, as a drag
## preview and on the scoring screen. Hand tiles are drag sources and forward drops to
## their HandView so the hand can be reordered.
class_name TileView
extends Control

signal clicked(tile: Tile)

const HAND_SIZE := Vector2(84, 116)

var tile: Tile
var chips: int = 0
var selected: bool = false     ## picked for click-to-place
var marked: bool = false       ## picked for a reshuffle
var featured: bool = false     ## The Glossary's featured letter
var locked: bool = false       ## Exam: rare tiles locked
var hinted: bool = false       ## tutorial: a tile the current step asks for
var interactive: bool = true
var show_chips: bool = true
var drop_target: Object = null ## HandView: receives forwarded drops

var _hovered: bool = false
var _dragging: bool = false


func setup(p_tile: Tile, p_chips: int, p_size: Vector2 = HAND_SIZE) -> TileView:
	tile = p_tile
	chips = p_chips
	custom_minimum_size = p_size
	size = p_size
	pivot_offset = p_size / 2.0
	return self


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP if interactive else Control.MOUSE_FILTER_IGNORE
	if interactive:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_entered.connect(func() -> void:
			_hovered = true
			queue_redraw())
		mouse_exited.connect(func() -> void:
			_hovered = false
			queue_redraw())
	resized.connect(func() -> void: pivot_offset = size / 2.0)


func _draw() -> void:
	if tile == null:
		return
	var lift := 0.0
	if interactive and (selected or marked):
		lift = -12.0
	elif interactive and _hovered and not _dragging:
		lift = -5.0
	var rect := Rect2(Vector2(0, lift), size)

	# Drop shadow
	var shadow := UIKit.box(Color(0, 0, 0, 0.35), int(size.x * 0.1))
	shadow.draw(get_canvas_item(), Rect2(rect.position + Vector2(0, 4), rect.size))

	var tint := Color.WHITE
	if locked:
		tint = Color(0.45, 0.42, 0.45)
	var tex := UIKit.letter_texture(tile.letter)
	if tex != null:
		draw_texture_rect(tex, rect, false, tint)
	else:
		UIKit.box(UIKit.TILE_FACE * tint, int(size.x * 0.1)).draw(get_canvas_item(), rect)
		var f := UIKit.display_font()
		var fs := int(size.y * 0.45)
		draw_string(f, Vector2(rect.position.x, rect.position.y + size.y * 0.55), tile.display(),
			HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, UIKit.TILE_TEXT)

	# Chip value in the blank space at the bottom of the artwork
	if show_chips:
		var cf := UIKit.bold_font()
		var cfs := maxi(10, int(size.y * 0.15))
		var chip_color := UIKit.TILE_CHIPS if not locked else UIKit.TILE_CHIPS.darkened(0.4)
		draw_string(cf, Vector2(rect.position.x, rect.position.y + size.y * 0.88), str(chips),
			HORIZONTAL_ALIGNMENT_CENTER, size.x, cfs, chip_color)

	# Featured-letter badge (The Glossary)
	if featured:
		var r := size.x * 0.11
		var c := rect.position + Vector2(size.x - r * 1.6, r * 1.6)
		draw_circle(c, r, UIKit.GOLD)
		draw_arc(c, r, 0, TAU, 24, UIKit.TILE_CHIPS, 1.5, true)

	# Selection outlines
	if marked:
		var ov := UIKit.box(Color(UIKit.FAIL, 0.35), int(size.x * 0.1), 3, UIKit.FAIL)
		ov.draw(get_canvas_item(), rect)
	elif selected:
		var sel := UIKit.box(Color(UIKit.GOLD, 0.12), int(size.x * 0.1), 3, UIKit.GOLD)
		sel.draw(get_canvas_item(), rect)
	elif hinted:
		var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() / 260.0)
		var hint := UIKit.box(Color.TRANSPARENT, int(size.x * 0.1), 3, Color(UIKit.GOLD, pulse))
		hint.draw_center = false
		hint.draw(get_canvas_item(), rect.grow(2.0))


func refresh() -> void:
	queue_redraw()


# ── Input ─────────────────────────────────────────────────────────────────────
func _gui_input(event: InputEvent) -> void:
	if not interactive:
		return
	var mb := event as InputEventMouseButton
	if mb == null:
		return
	if mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed and not _dragging:
		accept_event()
		clicked.emit(tile)


func _get_drag_data(_at_position: Vector2) -> Variant:
	if not interactive or tile == null or not Game.can_interact() or Game.redraw_mode:
		return null
	_dragging = true
	modulate.a = 0.3
	set_drag_preview(TileView.make_preview(tile, chips, size))
	return {"type": "hand_tile", "tile": tile}


func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	if drop_target != null and drop_target.has_method("can_drop_on_tile"):
		return drop_target.can_drop_on_tile(self, at_position, data)
	return false


func _drop_data(at_position: Vector2, data: Variant) -> void:
	if drop_target != null and drop_target.has_method("drop_on_tile"):
		drop_target.drop_on_tile(self, at_position, data)


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and _dragging:
		_dragging = false
		modulate.a = 1.0
		queue_redraw()


## A centred, non-interactive copy of a tile to follow the cursor while dragging.
static func make_preview(p_tile: Tile, p_chips: int, p_size: Vector2 = HAND_SIZE) -> Control:
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tv := TileView.new()
	tv.interactive = false
	tv.setup(p_tile, p_chips, p_size)
	tv.position = -p_size / 2.0
	tv.rotation_degrees = -4.0
	holder.add_child(tv)
	return holder
