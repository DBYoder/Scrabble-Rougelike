## The 17×17 crossword board: tile placement rules, bonus squares, ink and word detection.
## The open play area starts as a square of `radius` cells around the centre and grows
## as Exams are cleared. Coordinates: x = column (left→right), y = row (top→bottom).
##
## Ink: blots of ink sit on some cells. Tiles can't go on ink. When the ink spreads (Game
## decides when), every blot creeps toward the centre (see `ink_spread_plan`); tiles
## block it. A blot with no open cell left to creep into is sealed.
class_name Board
extends RefCounted

const SIZE := 17
const CENTER := Vector2i(8, 8)
const MIN_WORD_LENGTH := 2
const DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const NO_CELL := Vector2i(-1, -1)

## Bonus squares by offset from the centre, as [dx, dy, kind] with dx >= dy >= 0; each
## entry is mirrored into every octant. Ring 6 is the starting 13×13 board; rings 7 and
## 8 open as the board grows.
const MOD_LAYOUT := [
	[0, 0, GameData.Cell.DOUBLE_WORD],
	[2, 1, GameData.Cell.DOUBLE_LETTER],
	[3, 3, GameData.Cell.DOUBLE_WORD],
	[4, 0, GameData.Cell.TRIPLE_LETTER],
	[5, 2, GameData.Cell.DOUBLE_LETTER],
	[6, 0, GameData.Cell.DOUBLE_WORD],
	[6, 3, GameData.Cell.DOUBLE_LETTER],
	[6, 6, GameData.Cell.TRIPLE_WORD],
	[7, 2, GameData.Cell.TRIPLE_LETTER],
	[7, 5, GameData.Cell.DOUBLE_LETTER],
	[7, 7, GameData.Cell.DOUBLE_WORD],
	[8, 0, GameData.Cell.TRIPLE_WORD],
	[8, 4, GameData.Cell.DOUBLE_LETTER],
	[8, 8, GameData.Cell.TRIPLE_WORD],
]

var radius: int = 6            ## half-width of the open area (6 → 13×13, 7 → 15×15, 8 → 17×17)
var rare_locked: bool = false  ## Exam modifier: Q/Z/X/J can't be placed
var turn_cells: Array[Vector2i] = []

var _tiles: Array = []         ## Tile or null, indexed y * SIZE + x
var _mods: PackedInt32Array = PackedInt32Array()
var _ink: PackedByteArray = PackedByteArray()


func _init() -> void:
	reset(6)


func reset(p_radius: int, p_rare_locked: bool = false) -> void:
	radius = clampi(p_radius, 1, CENTER.x)
	rare_locked = p_rare_locked
	_tiles.clear()
	_tiles.resize(SIZE * SIZE)
	_mods = PackedInt32Array()
	_mods.resize(SIZE * SIZE)
	_ink = PackedByteArray()
	_ink.resize(SIZE * SIZE)
	turn_cells.clear()
	_setup_modifiers()


func _setup_modifiers() -> void:
	for entry: Array in MOD_LAYOUT:
		var a: int = entry[0]
		var b: int = entry[1]
		for off: Vector2i in [Vector2i(a, b), Vector2i(b, a)]:
			for sx: int in [1, -1]:
				for sy: int in [1, -1]:
					var p := CENTER + Vector2i(off.x * sx, off.y * sy)
					if in_bounds(p):
						_mods[_idx(p)] = entry[2]


# ── Queries ───────────────────────────────────────────────────────────────────
func _idx(p: Vector2i) -> int:
	return p.y * SIZE + p.x


func in_bounds(p: Vector2i) -> bool:
	return p.x >= 0 and p.x < SIZE and p.y >= 0 and p.y < SIZE


func get_tile(p: Vector2i) -> Tile:
	if not in_bounds(p):
		return null
	return _tiles[_idx(p)] as Tile


func is_occupied(p: Vector2i) -> bool:
	return get_tile(p) != null


func modifier_at(p: Vector2i) -> int:
	if not in_bounds(p):
		return GameData.Cell.NONE
	return _mods[_idx(p)]


func is_unlocked(p: Vector2i) -> bool:
	return in_bounds(p) and absi(p.x - CENTER.x) <= radius and absi(p.y - CENTER.y) <= radius


## True when the cell lies on the outer edge of the currently open area.
func is_open_edge(p: Vector2i) -> bool:
	return is_unlocked(p) and (absi(p.x - CENTER.x) == radius or absi(p.y - CENTER.y) == radius)


## Top-left cell of the open area.
func open_origin() -> Vector2i:
	return CENTER - Vector2i(radius, radius)


## Width (and height) of the open area in cells.
func open_span() -> int:
	return radius * 2 + 1


func is_turn_cell(p: Vector2i) -> bool:
	return turn_cells.has(p)


func has_turn_tiles() -> bool:
	return not turn_cells.is_empty()


func has_any_tile() -> bool:
	for t: Variant in _tiles:
		if t != null:
			return true
	return false


func has_committed_tiles() -> bool:
	for y in SIZE:
		for x in SIZE:
			var p := Vector2i(x, y)
			if is_occupied(p) and not turn_cells.has(p):
				return true
	return false


## Can `tile` be dropped on `p` right now? Enforces the open area, ink, the Exam
## rare-letter lock and the rule that one play's tiles share a single row or column.
func can_place(p: Vector2i, tile: Tile) -> bool:
	if not is_unlocked(p) or is_occupied(p) or is_ink(p):
		return false
	if rare_locked and tile != null and GameData.is_rare(tile.letter):
		return false
	if turn_cells.is_empty():
		return true
	if turn_cells.size() == 1:
		return p.x == turn_cells[0].x or p.y == turn_cells[0].y
	var horizontal := turn_cells[0].y == turn_cells[1].y
	return p.y == turn_cells[0].y if horizontal else p.x == turn_cells[0].x


# ── Mutation ──────────────────────────────────────────────────────────────────
func place(p: Vector2i, tile: Tile) -> bool:
	if tile == null or not can_place(p, tile):
		return false
	_tiles[_idx(p)] = tile
	turn_cells.append(p)
	return true


func remove_turn_tile(p: Vector2i) -> Tile:
	if not turn_cells.has(p):
		return null
	var tile := get_tile(p)
	_tiles[_idx(p)] = null
	turn_cells.erase(p)
	return tile


func rollback_turn() -> Array[Tile]:
	var returned: Array[Tile] = []
	for p: Vector2i in turn_cells:
		var tile := get_tile(p)
		if tile != null:
			returned.append(tile)
		_tiles[_idx(p)] = null
	turn_cells.clear()
	return returned


func commit_turn() -> void:
	turn_cells.clear()


# ── Ink ───────────────────────────────────────────────────────────────────────
func is_ink(p: Vector2i) -> bool:
	return in_bounds(p) and _ink[_idx(p)] != 0


func set_ink(p: Vector2i, on: bool = true) -> void:
	if in_bounds(p):
		_ink[_idx(p)] = 1 if on else 0


func add_ink(cells: Array[Vector2i]) -> void:
	for p: Vector2i in cells:
		set_ink(p)


func clear_ink() -> void:
	_ink.fill(0)


func ink_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y in SIZE:
		for x in SIZE:
			if _ink[y * SIZE + x] != 0:
				cells.append(Vector2i(x, y))
	return cells


## Manhattan distance from the centre. Ink only ever moves to a cell with a lower value.
static func centre_distance(p: Vector2i) -> int:
	return absi(p.x - CENTER.x) + absi(p.y - CENTER.y)


## Starts a round's ink: `count` single-cell blots in the outer part of the open area,
## off the bonus squares and spaced apart.
func seed_ink(count: int) -> void:
	var min_ring := floori(radius / 2.0) + 1
	var placed: Array[Vector2i] = []
	var tries := 0
	while placed.size() < count and tries < 500:
		tries += 1
		var p := CENTER + Vector2i(randi_range(-radius, radius), randi_range(-radius, radius))
		if maxi(absi(p.x - CENTER.x), absi(p.y - CENTER.y)) < min_ring:
			continue
		if modifier_at(p) != GameData.Cell.NONE or is_occupied(p) or is_ink(p):
			continue
		var spaced := true
		for q: Vector2i in placed:
			if absi(p.x - q.x) + absi(p.y - q.y) < 4:
				spaced = false
				break
		if spaced:
			placed.append(p)
			set_ink(p)


## Can ink move from `from` into `to`? Only onto an open, empty cell closer to the centre.
func _ink_can_enter(from: Vector2i, to: Vector2i, ink: Dictionary) -> bool:
	return is_unlocked(to) and not is_occupied(to) and not ink.has(to) \
		and centre_distance(to) < centre_distance(from)


## Ink spreads onto the open cell nearest the centre (ties: top-most, then left-most).
static func _ink_priority(p: Vector2i) -> int:
	var d := p - CENTER
	return (d.x * d.x + d.y * d.y) * SIZE * SIZE + p.y * SIZE + p.x


func _ink_set(extra: Array[Vector2i] = []) -> Dictionary:
	var ink := {}
	for p: Vector2i in ink_cells():
		ink[p] = true
	for p: Vector2i in extra:
		ink[p] = true
	return ink


## Connected blots of ink (plus any `extra` cells treated as ink, e.g. a projected spread).
## Each blot: {"cells": Array[Vector2i], "exits": Array[Vector2i], "sealed": bool}.
## Exits are the cells the blot could still creep into; a blot with none is sealed.
func blots(extra: Array[Vector2i] = []) -> Array[Dictionary]:
	var ink := _ink_set(extra)
	var seen := {}
	var result: Array[Dictionary] = []
	for y in SIZE:
		for x in SIZE:
			var start := Vector2i(x, y)
			if not ink.has(start) or seen.has(start):
				continue
			var cells: Array[Vector2i] = []
			var queue: Array[Vector2i] = [start]
			seen[start] = true
			while not queue.is_empty():
				var c: Vector2i = queue.pop_back()
				cells.append(c)
				for d: Vector2i in DIRS:
					var n := c + d
					if ink.has(n) and not seen.has(n):
						seen[n] = true
						queue.append(n)
			var exits := {}
			for c: Vector2i in cells:
				for d: Vector2i in DIRS:
					if _ink_can_enter(c, c + d, ink):
						exits[c + d] = true
			var exit_list: Array[Vector2i] = []
			exit_list.assign(exits.keys())
			result.append({"cells": cells, "exits": exit_list, "sealed": exit_list.is_empty()})
	return result


## The cells the next spread will ink, given the tiles on the board right now (tiles
## placed this play count as walls). Each blot creeps `speed` times; each step takes the
## blot's open exit nearest the centre, so ink runs inward and flows around tiles.
func ink_spread_plan(speed: int) -> Array[Vector2i]:
	var plan: Array[Vector2i] = []
	if speed <= 0:
		return plan
	var ink := _ink_set()
	for blot: Dictionary in blots():
		var cells: Array[Vector2i] = (blot["cells"] as Array[Vector2i]).duplicate()
		for step in speed:
			var best := NO_CELL
			var best_key := 0
			for c: Vector2i in cells:
				for d: Vector2i in DIRS:
					var n := c + d
					if not _ink_can_enter(c, n, ink):
						continue
					var key := _ink_priority(n)
					if best == NO_CELL or key < best_key:
						best = n
						best_key = key
			if best == NO_CELL:
				break
			ink[best] = true
			cells.append(best)
			plan.append(best)
	return plan


# ── Play validation ───────────────────────────────────────────────────────────
## Returns "" if this turn's tiles form a legal placement, otherwise a reason:
##   1. all tiles share one row or column,
##   2. no empty gaps between the first and last placed tile,
##   3. the first play covers the centre; later plays touch a committed tile.
func check_turn_shape() -> String:
	if turn_cells.is_empty():
		return "Place some tiles first."

	var first: Vector2i = turn_cells[0]
	var same_row := true
	var same_col := true
	for c: Vector2i in turn_cells:
		if c.y != first.y:
			same_row = false
		if c.x != first.x:
			same_col = false
	if not same_row and not same_col:
		return "Tiles must be in a single row or column."

	var horizontal := same_row
	var lo := SIZE
	var hi := -1
	for c: Vector2i in turn_cells:
		var v := c.x if horizontal else c.y
		lo = mini(lo, v)
		hi = maxi(hi, v)
	for v in range(lo, hi + 1):
		var p := Vector2i(v, first.y) if horizontal else Vector2i(first.x, v)
		if not is_occupied(p):
			return "Tiles must form one unbroken line."

	if not has_committed_tiles():
		if not turn_cells.has(CENTER):
			return "The first word must cover the center star."
		return ""

	for c: Vector2i in turn_cells:
		for d: Vector2i in DIRS:
			var n := c + d
			if is_occupied(n) and not turn_cells.has(n):
				return ""
	return "New tiles must connect to the words already on the board."


# ── Word detection ────────────────────────────────────────────────────────────
## Every horizontal and vertical run of 2+ letters, left→right then top→bottom.
func get_all_words() -> Array[Word]:
	var words: Array[Word] = []
	for horizontal: bool in [true, false]:
		for line in SIZE:
			var i := 0
			while i < SIZE:
				var p := Vector2i(i, line) if horizontal else Vector2i(line, i)
				if not is_occupied(p):
					i += 1
					continue
				var text := ""
				var cells: Array[Vector2i] = []
				while i < SIZE:
					var q := Vector2i(i, line) if horizontal else Vector2i(line, i)
					if not is_occupied(q):
						break
					text += get_tile(q).letter
					cells.append(q)
					i += 1
				if cells.size() >= MIN_WORD_LENGTH:
					words.append(Word.new(text, cells, horizontal))
	return words


## Words that include at least one tile placed this turn.
func words_touching_turn() -> Array[Word]:
	var result: Array[Word] = []
	for w: Word in get_all_words():
		for c: Vector2i in w.cells:
			if turn_cells.has(c):
				result.append(w)
				break
	return result
