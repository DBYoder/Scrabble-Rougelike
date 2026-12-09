## The 13×13 crossword board: tile placement rules, bonus squares and word detection.
## The open play area starts as a square of `radius` cells around the centre and grows
## as Exams are cleared. Coordinates: x = column (left→right), y = row (top→bottom).
class_name Board
extends RefCounted

const SIZE := 13
const CENTER := Vector2i(6, 6)
const MIN_WORD_LENGTH := 2
const DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

var radius: int = 4            ## half-width of the open area (4 → 9×9, 5 → 11×11, 6 → 13×13)
var rare_locked: bool = false  ## Exam modifier: Q/Z/X/J can't be placed
var turn_cells: Array[Vector2i] = []

var _tiles: Array = []         ## Tile or null, indexed y * SIZE + x
var _mods: PackedInt32Array = PackedInt32Array()


func _init() -> void:
	reset(4)


func reset(p_radius: int, p_rare_locked: bool = false) -> void:
	radius = clampi(p_radius, 1, CENTER.x)
	rare_locked = p_rare_locked
	_tiles.clear()
	_tiles.resize(SIZE * SIZE)
	_mods = PackedInt32Array()
	_mods.resize(SIZE * SIZE)
	turn_cells.clear()
	_setup_modifiers()


func _setup_modifiers() -> void:
	# Inner 9×9 area (open from the start)
	_set_mods(GameData.Cell.TRIPLE_WORD, [Vector2i(2, 2), Vector2i(2, 10), Vector2i(10, 2), Vector2i(10, 10)])
	_set_mods(GameData.Cell.DOUBLE_WORD, [Vector2i(6, 6), Vector2i(4, 4), Vector2i(4, 8), Vector2i(8, 4), Vector2i(8, 8)])
	_set_mods(GameData.Cell.TRIPLE_LETTER, [Vector2i(2, 6), Vector2i(6, 2), Vector2i(10, 6), Vector2i(6, 10)])
	_set_mods(GameData.Cell.DOUBLE_LETTER, [
		Vector2i(3, 5), Vector2i(3, 7), Vector2i(5, 3), Vector2i(7, 3),
		Vector2i(5, 9), Vector2i(7, 9), Vector2i(9, 5), Vector2i(9, 7)])
	# 11×11 ring (opens after the first Exam)
	_set_mods(GameData.Cell.TRIPLE_LETTER, [Vector2i(1, 6), Vector2i(6, 1), Vector2i(11, 6), Vector2i(6, 11)])
	_set_mods(GameData.Cell.DOUBLE_LETTER, [
		Vector2i(1, 4), Vector2i(1, 8), Vector2i(4, 1), Vector2i(8, 1),
		Vector2i(4, 11), Vector2i(8, 11), Vector2i(11, 4), Vector2i(11, 8)])
	# 13×13 outer ring (opens after the second Exam)
	_set_mods(GameData.Cell.TRIPLE_WORD, [Vector2i(0, 0), Vector2i(0, 12), Vector2i(12, 0), Vector2i(12, 12)])
	_set_mods(GameData.Cell.TRIPLE_LETTER, [Vector2i(0, 6), Vector2i(6, 0), Vector2i(12, 6), Vector2i(6, 12)])
	_set_mods(GameData.Cell.DOUBLE_LETTER, [
		Vector2i(0, 3), Vector2i(0, 9), Vector2i(3, 0), Vector2i(9, 0),
		Vector2i(3, 12), Vector2i(9, 12), Vector2i(12, 3), Vector2i(12, 9)])


func _set_mods(mod: int, cells: Array) -> void:
	for c: Vector2i in cells:
		_mods[_idx(c)] = mod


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


## Can `tile` be dropped on `p` right now? Enforces the open area, the Exam rare-letter lock
## and the Scrabble rule that one play's tiles share a single row or column.
func can_place(p: Vector2i, tile: Tile) -> bool:
	if not is_unlocked(p) or is_occupied(p):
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


# ── Play validation ───────────────────────────────────────────────────────────
## Returns "" if this turn's tiles form a legal Scrabble placement, otherwise a reason:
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
			return "The first word must cover the centre star."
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
