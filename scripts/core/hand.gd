## The player's hand plus the weighted tile bag it draws from.
## The bag is rebuilt every round from GameData.LETTERS weights (about 140 tiles).
class_name Hand
extends RefCounted

var tiles: Array[Tile] = []
var bag: Array[Tile] = []
var redraws_remaining: int = 0
var plays_remaining: int = 0


func init_round(hand_size: int, bonus_redraws: int) -> void:
	redraws_remaining = GameData.BASE_REDRAWS + bonus_redraws
	plays_remaining = GameData.MAX_WORD_PLAYS
	rebuild_bag()
	tiles.clear()
	draw_to(hand_size)


func rebuild_bag() -> void:
	bag.clear()
	for letter: String in GameData.LETTERS:
		var copies := maxi(1, roundi(GameData.letter_weight(letter) * GameData.BAG_COPIES))
		for i in copies:
			bag.append(Tile.new(letter))
	bag.shuffle()


## Draw until the hand holds `hand_size` tiles (or the bag runs dry).
func draw_to(hand_size: int) -> void:
	while tiles.size() < hand_size and not bag.is_empty():
		tiles.append(bag.pop_back())


## Discard `discard` and draw replacements. Returns false if not enough reshuffles remain.
func redraw(discard: Array[Tile], cost: int, hand_size: int) -> bool:
	if discard.is_empty() or redraws_remaining < cost:
		return false
	redraws_remaining -= cost
	for t: Tile in discard:
		tiles.erase(t)
	draw_to(hand_size)
	return true


func remove(tile: Tile) -> void:
	tiles.erase(tile)


func add(tile: Tile) -> void:
	if tile != null and not tiles.has(tile):
		tiles.append(tile)


func has(tile: Tile) -> bool:
	return tiles.has(tile)
