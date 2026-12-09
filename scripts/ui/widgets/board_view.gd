## The 13×13 crossword grid, custom drawn. Cells outside the open area are dark;
## bonus squares use the cell artwork; placed tiles are amber (committed), blue (this
## play) or rose (this play, not a valid word). Hand tiles can be dropped here, and
## tiles placed this play can be dragged to another cell or back to the hand.
class_name BoardView
extends Control

const NO_CELL := Vector2i(-1, -1)
const GAP := 4.0

var _invalid: Dictionary = {}           ## turn cells that belong to a non-word
var _flash_cells: Array[Vector2i] = []
var _flash_alpha: float = 0.0
var _pulse_cells: Array[Vector2i] = []
var _pulse_alpha: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	Game.board_changed.connect(_on_board_changed)
	Game.hand_changed.connect(queue_redraw)
	resized.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	_on_board_changed()


func _process(_delta: float) -> void:
	if get_viewport().gui_is_dragging():
		queue_redraw()


func _on_board_changed() -> void:
	_invalid.clear()
	for w: Word in Game.board.get_all_words():
		if not WordList.is_valid(w.text):
			for c: Vector2i in w.cells:
				if Game.board.is_turn_cell(c):
					_invalid[c] = true
	queue_redraw()


# ── Geometry ──────────────────────────────────────────────────────────────────
func cell_size() -> float:
	return floorf(minf(size.x, size.y) / Board.SIZE)


func board_origin() -> Vector2:
	var cs := cell_size()
	return ((size - Vector2(cs, cs) * Board.SIZE) / 2.0).floor()


func cell_at(pos: Vector2) -> Vector2i:
	var cs := cell_size()
	if cs <= 0.0:
		return NO_CELL
	var local := (pos - board_origin()) / cs
	var p := Vector2i(floori(local.x), floori(local.y))
	return p if Game.board.in_bounds(p) else NO_CELL


func cell_rect(p: Vector2i) -> Rect2:
	var cs := cell_size()
	return Rect2(board_origin() + Vector2(p) * cs + Vector2(GAP, GAP) * 0.5, Vector2(cs - GAP, cs - GAP))


# ── Drawing ───────────────────────────────────────────────────────────────────
func _held_tile() -> Tile:
	if not Game.can_interact() or Game.redraw_mode:
		return null
	if Game.lifted_tile != null:
		return Game.lifted_tile
	if get_viewport().gui_is_dragging():
		var d: Variant = get_viewport().gui_get_drag_data()
		if d is Dictionary and (d as Dictionary).has("tile"):
			return (d as Dictionary)["tile"]
	return Game.selected_tile


func _draw() -> void:
	var board := Game.board
	var cs := cell_size()
	if cs < 4.0:
		return
	var ci := get_canvas_item()
	var radius := maxi(3, int(cs * 0.14))

	# Backing plate
	var plate := Rect2(board_origin() - Vector2(10, 10), Vector2(cs, cs) * Board.SIZE + Vector2(20, 20))
	UIKit.box(UIKit.PANEL, 16).draw(ci, plate)

	var held := _held_tile()
	var mouse := get_local_mouse_position()
	var hover := cell_at(mouse) if Rect2(Vector2.ZERO, size).has_point(mouse) else NO_CELL

	for y in Board.SIZE:
		for x in Board.SIZE:
			var p := Vector2i(x, y)
			var r := cell_rect(p)
			if not board.is_unlocked(p):
				UIKit.box(UIKit.CELL_LOCKED, radius).draw(ci, r)
				continue
			var tile := board.get_tile(p)
			if tile != null:
				var color := UIKit.TILE_COMMITTED
				if board.is_turn_cell(p):
					color = UIKit.TILE_INVALID if _invalid.has(p) else UIKit.TILE_TURN
				draw_tile(self, r, tile, color, radius)
				if p == hover and board.is_turn_cell(p) and held == null and Game.can_interact():
					var ring := UIKit.box(Color.TRANSPARENT, radius, 2, Color.WHITE)
					ring.draw_center = false
					ring.draw(ci, r)
				continue
			_draw_cell(p, r, radius)
			if held != null:
				if board.can_place(p, held):
					if p == hover:
						UIKit.box(Color(UIKit.TILE_TURN, 0.8), radius, 2, Color.WHITE).draw(ci, r)
					else:
						var hint := UIKit.box(Color(UIKit.TILE_TURN, 0.18), radius, 2, Color(UIKit.TILE_TURN, 0.7))
						hint.draw(ci, r)
				elif p == hover:
					UIKit.box(Color(UIKit.TILE_INVALID, 0.45), radius).draw(ci, r)

	if _flash_alpha > 0.0:
		for p: Vector2i in _flash_cells:
			UIKit.box(Color(UIKit.HIGHLIGHT, 0.75 * _flash_alpha), radius).draw(ci, cell_rect(p))
	if _pulse_alpha > 0.0:
		for p: Vector2i in _pulse_cells:
			var pr := cell_rect(p).grow(2.0 * _pulse_alpha)
			var glow := UIKit.box(Color.TRANSPARENT, radius, 3, Color(UIKit.HIGHLIGHT, _pulse_alpha))
			glow.draw_center = false
			glow.draw(ci, pr)


func _draw_cell(p: Vector2i, r: Rect2, radius: int) -> void:
	var ci := get_canvas_item()
	if p == Board.CENTER:
		UIKit.box(UIKit.CELL_CENTER, radius).draw(ci, r)
		draw_star(self, r.get_center(), r.size.x * 0.32, UIKit.TILE_TEXT.lerp(UIKit.CELL_CENTER, 0.3))
		return
	var mod := Game.board.modifier_at(p)
	var kind := "empty"
	var fallback := UIKit.CELL_EMPTY
	var caption := ""
	if mod == GameData.Cell.TRIPLE_WORD:
		kind = "tw"
		fallback = UIKit.CELL_TW
		caption = "TW"
	elif mod == GameData.Cell.DOUBLE_WORD:
		kind = "dw"
		fallback = UIKit.CELL_DW
		caption = "DW"
	elif mod == GameData.Cell.TRIPLE_LETTER:
		kind = "tl"
		fallback = UIKit.CELL_TL
		caption = "TL"
	elif mod == GameData.Cell.DOUBLE_LETTER:
		kind = "dl"
		fallback = UIKit.CELL_DL
		caption = "DL"
	var tex := UIKit.cell_texture(kind)
	if tex != null:
		draw_texture_rect(tex, r, false)
	else:
		UIKit.box(fallback, radius).draw(ci, r)
		if caption != "":
			var f := UIKit.bold_font()
			var fs := int(r.size.y * 0.3)
			draw_string(f, Vector2(r.position.x, r.get_center().y + fs * 0.35), caption,
				HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, UIKit.TILE_TEXT)


## Draws a square letter tile (used by the board and the scoring screen's mini grid).
static func draw_tile(canvas: CanvasItem, r: Rect2, tile: Tile, color: Color, radius: int) -> void:
	var sb := UIKit.box(color, radius)
	sb.shadow_color = Color(0, 0, 0, 0.3)
	sb.shadow_size = 2
	sb.shadow_offset = Vector2(0, 2)
	sb.draw(canvas.get_canvas_item(), r)
	var f := UIKit.display_font()
	var fs := int(r.size.y * 0.56)
	var baseline := r.position.y + (r.size.y + f.get_ascent(fs) - f.get_descent(fs)) / 2.0 - r.size.y * 0.05
	canvas.draw_string(f, Vector2(r.position.x, baseline), tile.display(),
		HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, UIKit.TILE_TEXT)
	var cf := UIKit.bold_font()
	var cfs := maxi(9, int(r.size.y * 0.22))
	canvas.draw_string(cf, Vector2(r.position.x, r.end.y - r.size.y * 0.07), str(Game.display_chips(tile.letter)),
		HORIZONTAL_ALIGNMENT_RIGHT, r.size.x * 0.9, cfs, UIKit.TILE_CHIPS)


static func draw_star(canvas: CanvasItem, c: Vector2, outer: float, color: Color) -> void:
	var pts := PackedVector2Array()
	var inner := outer * 0.45
	for i in 10:
		var ang := -PI / 2.0 + i * PI / 5.0
		var rad := outer if i % 2 == 0 else inner
		pts.append(c + Vector2(cos(ang), sin(ang)) * rad)
	canvas.draw_colored_polygon(pts, color)


# ── Effects ───────────────────────────────────────────────────────────────────
## Highlights the ring of cells that opened when the board grew past `prev_radius`.
func flash_new_area(prev_radius: int) -> void:
	_flash_cells.clear()
	for y in Board.SIZE:
		for x in Board.SIZE:
			var p := Vector2i(x, y)
			var d := maxi(absi(x - Board.CENTER.x), absi(y - Board.CENTER.y))
			if d > prev_radius and Game.board.is_unlocked(p):
				_flash_cells.append(p)
	var tw := create_tween()
	for i in 3:
		tw.tween_method(_set_flash, 0.0, 1.0, 0.35)
		tw.tween_method(_set_flash, 1.0, 0.0, 0.45)


func _set_flash(v: float) -> void:
	_flash_alpha = v
	queue_redraw()


## Brief glow around the given cells (e.g. the tiles of a play that was just accepted).
func pulse_cells(cells: Array[Vector2i]) -> void:
	_pulse_cells = cells.duplicate()
	var tw := create_tween()
	tw.tween_method(_set_pulse, 1.0, 0.0, 0.7).set_ease(Tween.EASE_OUT)


func _set_pulse(v: float) -> void:
	_pulse_alpha = v
	queue_redraw()


# ── Input ─────────────────────────────────────────────────────────────────────
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		queue_redraw()
		return
	var mb := event as InputEventMouseButton
	if mb == null or mb.pressed:
		return
	var c := cell_at(mb.position)
	if c == NO_CELL or not Game.can_interact():
		return
	if mb.button_index == MOUSE_BUTTON_RIGHT:
		if Game.board.is_turn_cell(c):
			Game.recall_tile(c)
			accept_event()
	elif mb.button_index == MOUSE_BUTTON_LEFT:
		if Game.selected_tile != null and Game.board.can_place(c, Game.selected_tile):
			Game.place_from_hand(Game.selected_tile, c)
			accept_event()
		elif Game.board.is_turn_cell(c):
			Game.recall_tile(c)
			accept_event()


func _get_drag_data(at_position: Vector2) -> Variant:
	var c := cell_at(at_position)
	if c == NO_CELL or not Game.board.is_turn_cell(c):
		return null
	var tile := Game.lift_turn_tile(c)
	if tile == null:
		return null
	set_drag_preview(TileView.make_preview(tile, Game.display_chips(tile.letter), TileView.HAND_SIZE * 0.85))
	return {"type": "board_tile", "tile": tile}


func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	if not (data is Dictionary) or not (data as Dictionary).has("tile"):
		return false
	var d := data as Dictionary
	var c := cell_at(at_position)
	if c == NO_CELL:
		return false
	if d["type"] == "hand_tile" and (not Game.can_interact() or Game.redraw_mode):
		return false
	return Game.board.can_place(c, d["tile"])


func _drop_data(at_position: Vector2, data: Variant) -> void:
	var d := data as Dictionary
	var c := cell_at(at_position)
	var tile: Tile = d["tile"]
	if d["type"] == "board_tile":
		Game.drop_lifted(tile, c)
	else:
		Game.place_from_hand(tile, c)


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		if Game.lifted_tile != null:
			Game.cancel_lift()
		queue_redraw()
	elif what == NOTIFICATION_DRAG_BEGIN:
		queue_redraw()
