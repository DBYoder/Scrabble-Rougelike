## A run of 2+ letters found on the board.
class_name Word
extends RefCounted

var text: String               ## lowercase
var cells: Array[Vector2i] = []
var horizontal: bool


func _init(p_text: String, p_cells: Array[Vector2i], p_horizontal: bool) -> void:
	text = p_text
	cells = p_cells
	horizontal = p_horizontal


## Unique identity of this word on the board (same text at the same place).
func key() -> String:
	var start: Vector2i = cells[0] if not cells.is_empty() else Vector2i.ZERO
	return "%s@%d,%d%s" % [text, start.x, start.y, "h" if horizontal else "v"]


func shares_cell_with(other: Word) -> bool:
	for c: Vector2i in cells:
		if other.cells.has(c):
			return true
	return false
