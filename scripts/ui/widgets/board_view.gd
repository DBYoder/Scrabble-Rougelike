## The crossword grid, custom drawn. Only the open area is shown, so cells get smaller as
## the board grows. Bonus squares use the cell artwork; placed tiles are amber
## (committed), blue (this play) or rose (this play, not a valid word).
##
## Ink: blots are dark; sealed blots carry a wax seal. Cells the ink will take after the
## next play show a faint stain. Tiles touching ink show a dark smear (smudged, ×½) or a
## red wax dot (sealed, ×2) on the side that touches it, as the round would score now.
##
## Hand tiles can be dropped here, and tiles placed this play can be dragged to another
## cell or back to the hand.
##
## Tutorial: the squares the current step wants filled show their letter as a ghost.
class_name BoardView
extends Control

const NO_CELL := Vector2i(-1, -1)
const GAP := 4.0

var _invalid: Dictionary = {}           ## turn cells that belong to a non-word
var _ink: Dictionary = {}               ## Game.ink_preview()
var _telegraph: Dictionary = {}         ## cell -> true: ink arrives at its next spread
var _flash_cells: Array[Vector2i] = []
var _flash_alpha: float = 0.0
var _pulse_cells: Array[Vector2i] = []
var _pulse_alpha: float = 0.0
var _spread_cells: Dictionary = {}      ## cells inked by the last spread, still fading in
var _spread_t: float = 1.0
var _ghost: Dictionary = {}             ## tutorial: square -> letter still to place


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	Game.board_changed.connect(_on_board_changed)
	Game.hand_changed.connect(queue_redraw)
	Game.ink_spread.connect(_on_ink_spread)
	resized.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	_on_board_changed()


func _process(_delta: float) -> void:
	if get_viewport().gui_is_dragging() or not _ghost.is_empty():
		queue_redraw()


func _on_board_changed() -> void:
	_invalid.clear()
	for w: Word in Game.board.get_all_words():
		if not WordList.is_valid(w.text):
			for c: Vector2i in w.cells:
				if Game.board.is_turn_cell(c):
					_invalid[c] = true
	_ink = Game.ink_preview()
	_ghost = Game.tutorial.ghost() if Game.tutorial != null else {}
	_telegraph.clear()
	for c: Vector2i in _ink["telegraph"]:
		_telegraph[c] = true
	queue_redraw()


# ── Geometry ──────────────────────────────────────────────────────────────────
func cell_size() -> float:
	return floorf(minf(size.x, size.y) / Game.board.open_span())


## Top-left corner of the open area.
func board_origin() -> Vector2:
	var cs := cell_size()
	return ((size - Vector2(cs, cs) * Game.board.open_span()) / 2.0).floor()


func cell_at(pos: Vector2) -> Vector2i:
	var cs := cell_size()
	if cs <= 0.0:
		return NO_CELL
	var local := (pos - board_origin()) / cs
	var p := Vector2i(floori(local.x), floori(local.y)) + Game.board.open_origin()
	return p if Game.board.is_unlocked(p) else NO_CELL


func cell_rect(p: Vector2i) -> Rect2:
	var cs := cell_size()
	var q := p - Game.board.open_origin()
	return Rect2(board_origin() + Vector2(q) * cs + Vector2(GAP, GAP) * 0.5, Vector2(cs - GAP, cs - GAP))


# ── Ink state helpers ─────────────────────────────────────────────────────────
func _blot_at(p: Vector2i) -> Dictionary:
	var cell_blot: Dictionary = _ink.get("cell_blot", {})
	if not cell_blot.has(p):
		return {}
	return (_ink["blots"] as Array)[cell_blot[p]]


func _is_sealed(blot: Dictionary) -> bool:
	return not blot.is_empty() and bool(blot["sealed"]) \
		and Game.run.boss_modifier() != GameData.Boss.INDELIBLE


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
	if cs < 4.0 or _ink.is_empty():
		return
	var ci := get_canvas_item()
	var radius := maxi(3, int(cs * 0.14))
	var span := board.open_span()
	var origin := board.open_origin()

	# Backing plate
	var plate := Rect2(board_origin() - Vector2(10, 10), Vector2(cs, cs) * span + Vector2(20, 20))
	UIKit.box(UIKit.PANEL, 16).draw(ci, plate)

	var held := _held_tile()
	var mouse := get_local_mouse_position()
	var hover := cell_at(mouse) if Rect2(Vector2.ZERO, size).has_point(mouse) else NO_CELL
	var ink_cells: Array[Vector2i] = []

	for y in range(origin.y, origin.y + span):
		for x in range(origin.x, origin.x + span):
			var p := Vector2i(x, y)
			var r := cell_rect(p)
			if board.is_ink(p):
				ink_cells.append(p)
				continue
			var tile := board.get_tile(p)
			if tile != null:
				var color := UIKit.TILE_COMMITTED
				if board.is_turn_cell(p):
					color = UIKit.TILE_INVALID if _invalid.has(p) else UIKit.TILE_TURN
				draw_tile(self, r, tile, color, radius)
				_draw_ink_marks(p, r)
				if p == hover and board.is_turn_cell(p) and held == null and Game.can_interact():
					var ring := UIKit.box(Color.TRANSPARENT, radius, 2, Color.WHITE)
					ring.draw_center = false
					ring.draw(ci, r)
				continue
			_draw_cell(p, r, radius)
			if _telegraph.has(p):
				_draw_stain(p, r, radius)
			if _ghost.has(p):
				_draw_ghost(r, str(_ghost[p]), radius)
			if held != null:
				if Game.can_place(p, held):
					if p == hover:
						UIKit.box(Color(UIKit.TILE_TURN, 0.8), radius, 2, Color.WHITE).draw(ci, r)
					else:
						var hint := UIKit.box(Color(UIKit.TILE_TURN, 0.18), radius, 2, Color(UIKit.TILE_TURN, 0.7))
						hint.draw(ci, r)
				elif p == hover:
					UIKit.box(Color(UIKit.TILE_INVALID, 0.45), radius).draw(ci, r)

	# Ink goes on top so its drops can spill a little over neighbouring cells.
	for p: Vector2i in ink_cells:
		_draw_ink_cell(p, cell_rect(p), radius)
	_draw_seals(cs)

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


## A cell of ink: a dark, slightly glossy square that joins up with neighbouring ink,
## with a few drops spilling over its edges.
func _draw_ink_cell(p: Vector2i, r: Rect2, radius: int) -> void:
	var color := UIKit.INK_SEALED if _is_sealed(_blot_at(p)) else UIKit.INK
	var t := 1.0
	if _spread_cells.has(p):
		t = _spread_t
		color.a = t
	var w := r.size.x
	var body := r.grow(1.0 - w * 0.3 * (1.0 - t))
	UIKit.box(color, radius + 3).draw(get_canvas_item(), body)
	if t < 1.0:
		return
	for d: Vector2i in Board.DIRS:
		var n := p + d
		if not Game.board.is_ink(n) or _spread_cells.has(n):
			continue
		# Fill the gap between two ink cells so a blot reads as one shape.
		var bridge: Rect2
		if d.x != 0:
			var x0 := r.end.x - w * 0.2 if d.x > 0 else r.position.x - GAP
			bridge = Rect2(x0, r.position.y + w * 0.12, w * 0.2 + GAP, w * 0.76)
		else:
			var y0 := r.end.y - w * 0.2 if d.y > 0 else r.position.y - GAP
			bridge = Rect2(r.position.x + w * 0.12, y0, w * 0.76, w * 0.2 + GAP)
		draw_rect(bridge, color)
	var h := hash(p)
	var c := r.get_center()
	for k in 3:
		var ang := float((h >> (k * 5)) & 31) / 32.0 * TAU
		var drop := c + Vector2(cos(ang), sin(ang)) * w * (0.44 + 0.02 * ((h >> (k * 2 + 20)) & 3))
		draw_circle(drop, w * (0.07 + 0.025 * ((h >> (k * 3 + 15)) & 3)), color)
	# Wet sheen
	draw_circle(c + Vector2(-0.17, -0.19) * w, w * 0.1, Color(1, 1, 1, 0.07))
	draw_circle(c + Vector2(-0.05, -0.27) * w, w * 0.04, Color(1, 1, 1, 0.08))


## Where the ink will spread next: a stain with a dashed rim. Fainter while the spread
## is more than one play away.
func _draw_stain(p: Vector2i, r: Rect2, radius: int) -> void:
	var k := 1.0 if bool(_ink.get("imminent", true)) else 0.5
	UIKit.box(Color(UIKit.INK, 0.42 * k), radius).draw(get_canvas_item(), r)
	var rim := Color(UIKit.INK, 0.9 * k)
	var a := r.grow(-2.0)
	var dash := maxf(3.0, r.size.x * 0.12)
	draw_dashed_line(a.position, Vector2(a.end.x, a.position.y), rim, 2.0, dash)
	draw_dashed_line(Vector2(a.end.x, a.position.y), a.end, rim, 2.0, dash)
	draw_dashed_line(a.end, Vector2(a.position.x, a.end.y), rim, 2.0, dash)
	draw_dashed_line(Vector2(a.position.x, a.end.y), a.position, rim, 2.0, dash)
	var h := hash(p)
	var drop := r.get_center() + Vector2(float(h & 7) - 3.5, float((h >> 3) & 7) - 3.5) * r.size.x * 0.03
	draw_circle(drop, r.size.x * 0.12, Color(UIKit.INK, 0.75 * k))


## Tutorial: the letter to place here, faint, in a pulsing gold dashed frame.
func _draw_ghost(r: Rect2, letter: String, radius: int) -> void:
	var pulse := 0.65 + 0.35 * sin(Time.get_ticks_msec() / 260.0)
	UIKit.box(Color(UIKit.GOLD, 0.16 * pulse), radius).draw(get_canvas_item(), r)
	var rim := Color(UIKit.GOLD, 0.95 * pulse)
	var a := r.grow(-1.5)
	var dash := maxf(4.0, r.size.x * 0.14)
	draw_dashed_line(a.position, Vector2(a.end.x, a.position.y), rim, 2.5, dash)
	draw_dashed_line(Vector2(a.end.x, a.position.y), a.end, rim, 2.5, dash)
	draw_dashed_line(a.end, Vector2(a.position.x, a.end.y), rim, 2.5, dash)
	draw_dashed_line(Vector2(a.position.x, a.end.y), a.position, rim, 2.5, dash)
	var f := UIKit.display_font()
	var fs := int(r.size.y * 0.56)
	var baseline := r.position.y + (r.size.y + f.get_ascent(fs) - f.get_descent(fs)) / 2.0 - r.size.y * 0.05
	draw_string(f, Vector2(r.position.x, baseline), letter.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs,
		Color(UIKit.TILE_TEXT, 0.38))


## Marks on a tile's sides that touch ink: a dark smear (open blot) or wax dot (sealed).
func _draw_ink_marks(p: Vector2i, r: Rect2) -> void:
	for d: Vector2i in Board.DIRS:
		var blot := _blot_at(p + d)
		if blot.is_empty():
			continue
		var edge := r.get_center() + Vector2(d) * r.size.x * 0.5
		if _is_sealed(blot):
			draw_circle(edge - Vector2(d) * r.size.x * 0.1, r.size.x * 0.09, UIKit.WAX)
		else:
			draw_circle(edge, r.size.x * 0.17, Color(UIKit.INK, 0.9))
			draw_circle(edge - Vector2(d) * r.size.x * 0.16, r.size.x * 0.06, Color(UIKit.INK, 0.8))


## A wax seal on each sealed blot (on its first real ink cell).
func _draw_seals(cs: float) -> void:
	for blot: Dictionary in _ink.get("blots", []):
		if not _is_sealed(blot):
			continue
		for c: Vector2i in blot["cells"]:
			if not Game.board.is_ink(c) or _spread_cells.has(c):
				continue
			var center := cell_rect(c).get_center()
			draw_circle(center, cs * 0.26, UIKit.WAX)
			draw_arc(center, cs * 0.19, 0, TAU, 24, UIKit.WAX.lightened(0.35), maxf(1.5, cs * 0.04), true)
			draw_star(self, center, cs * 0.12, UIKit.WAX.lightened(0.5))
			break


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


# ── Tooltip ───────────────────────────────────────────────────────────────────
func _get_tooltip(at_position: Vector2) -> String:
	var c := cell_at(at_position)
	if c == NO_CELL:
		return ""
	if Game.board.is_ink(c):
		var blot := _blot_at(c)
		if Game.run.boss_modifier() == GameData.Boss.INDELIBLE:
			return "Indelible ink: it can't be sealed. Words touching it score ×%s." % \
				Scorer.fmt_factor(GameData.INK_SMUDGE_MULT)
		if _is_sealed(blot):
			return "Sealed blot: it can't spread any further.\nWords touching it score ×%s." % \
				Scorer.fmt_factor(GameData.INK_BLOTTER_MULT if Game.run.has_lexicon("blotter") else GameData.INK_SEAL_MULT)
		var exits: int = (blot.get("exits", []) as Array).size()
		return "Open blot: it creeps toward the centre %s (%d way%s in).\n" % [
			Game.ink_cadence_text(), exits, "" if exits == 1 else "s"] + \
			"Block every way in with tiles to seal it. Until then, words touching it score ×%s." % \
			Scorer.fmt_factor(GameData.INK_SMUDGE_MULT)
	if _telegraph.has(c) and not Game.board.is_occupied(c):
		var when := "after your next play" if Game.spreads_after_next_play() else \
			"after %d more plays" % Game.ink_countdown
		return "The ink spreads here %s.\nPut a tile here to block it." % when
	return ""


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


## New ink grows in after a play, a moment after the tiles land.
func _on_ink_spread(cells: Array[Vector2i]) -> void:
	_spread_cells.clear()
	for c: Vector2i in cells:
		_spread_cells[c] = true
	_spread_t = 0.0
	var tw := create_tween()
	tw.tween_interval(0.25)
	tw.tween_callback(func() -> void: GameAudio.play_place(0.55, 0.6))
	tw.tween_method(_set_spread, 0.0, 1.0, 0.45).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		_spread_cells.clear()
		queue_redraw())


func _set_spread(v: float) -> void:
	_spread_t = v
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
		if Game.selected_tile != null and Game.can_place(c, Game.selected_tile):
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
	return Game.can_place(c, d["tile"])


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
