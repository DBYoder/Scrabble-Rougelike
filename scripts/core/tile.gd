## A single letter tile. Chip values live on the RunState (they can be upgraded per run),
## so a tile only needs to know which letter it is.
class_name Tile
extends RefCounted

static var _next_id: int = 1

var letter: String
var id: int


func _init(p_letter: String) -> void:
	letter = p_letter.to_lower()
	id = _next_id
	_next_id += 1


func display() -> String:
	return letter.to_upper()
