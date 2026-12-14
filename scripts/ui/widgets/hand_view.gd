## The player's hand: a centred row of TileViews. Accepts tiles dragged back from the
## board, and reorders when a hand tile is dropped onto another position. Tiles shrink
## when a big hand would not fit at full size.
class_name HandView
extends Control

const SEPARATION := 10

var _row: HBoxContainer
var _views: Array[TileView] = []
var _shown_ids: PackedInt64Array = PackedInt64Array()
var _shown_size: Vector2 = Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size.y = TileView.HAND_SIZE.y + 24
	var center := CenterContainer.new()
	UIKit.full_rect(center)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_row = UIKit.hbox(SEPARATION)
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(_row)
	# Deferred so a TileView is never freed while its own input or drop handler runs.
	Game.hand_changed.connect(refresh, CONNECT_DEFERRED)
	Game.hud_changed.connect(_refresh_states, CONNECT_DEFERRED)
	resized.connect(refresh, CONNECT_DEFERRED)
	refresh()


func _process(_delta: float) -> void:
	if Game.tutorial == null:
		return
	for tv: TileView in _views:   # the tutorial's hint outline pulses
		if is_instance_valid(tv) and tv.hinted:
			tv.queue_redraw()


## The row of tiles on screen (global coordinates), for the tutorial spotlight.
func tiles_rect() -> Rect2:
	return _row.get_global_rect()


## Full-size tiles unless the hand is too wide for the space, then scaled down to fit.
func _tile_size() -> Vector2:
	# Size for a full hand, so tiles don't change size as they are played.
	var n := maxi(1, maxi(Game.run.hand_size, Game.hand.tiles.size()))
	var avail := size.x - 16.0
	if avail <= 0.0:
		return TileView.HAND_SIZE
	var w := minf(TileView.HAND_SIZE.x, (avail - SEPARATION * (n - 1)) / n)
	w = maxf(w, 40.0)
	return (TileView.HAND_SIZE * (w / TileView.HAND_SIZE.x)).floor()


## Rebuilds the row if the tiles changed; otherwise just updates highlight states.
func refresh() -> void:
	var ids := PackedInt64Array()
	for t: Tile in Game.hand.tiles:
		ids.append(t.id)
	var tile_size := _tile_size()
	if ids == _shown_ids and tile_size == _shown_size:
		_refresh_states()
		return
	_shown_size = tile_size
	var previous := {}
	for id in _shown_ids:
		previous[id] = true
	_shown_ids = ids
	UIKit.clear(_row)
	_views.clear()
	var delay := 0.0
	for t: Tile in Game.hand.tiles:
		var tv := TileView.new()
		tv.setup(t, Game.display_chips(t.letter), tile_size)
		tv.drop_target = self
		tv.clicked.connect(_on_tile_clicked)
		_row.add_child(tv)
		_views.append(tv)
		if not previous.has(t.id):
			_pop_in(tv, delay)
			delay += 0.04
	_refresh_states()


func _refresh_states() -> void:
	var needed: Array[String] = []
	if Game.tutorial != null:
		needed = Game.tutorial.letters_needed(Game.board)
	for tv: TileView in _views:
		if not is_instance_valid(tv):
			continue
		var t := tv.tile
		tv.hinted = needed.has(t.letter)
		if tv.hinted:
			needed.erase(t.letter)
		tv.chips = Game.display_chips(t.letter)
		tv.selected = Game.selected_tile == t
		tv.marked = Game.redraw_selection.has(t)
		tv.featured = Game.run.has_lexicon("glossary") and t.letter == Game.run.featured_letter
		tv.locked = Game.board.rare_locked and GameData.is_rare(t.letter)
		tv.queue_redraw()


func _pop_in(tv: TileView, delay: float) -> void:
	tv.scale = Vector2(0.5, 0.5)
	tv.modulate.a = 0.0
	var tw := tv.create_tween().set_parallel(true)
	tw.tween_property(tv, "scale", Vector2.ONE, 0.22).set_delay(delay) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(tv, "modulate:a", 1.0, 0.15).set_delay(delay)


func _on_tile_clicked(tile: Tile) -> void:
	Game.select_tile(tile)


# ── Drops ─────────────────────────────────────────────────────────────────────
## Index in the hand where a drop at global x would land.
func _index_at(global_x: float, dragged: Tile) -> int:
	var index := 0
	for tv: TileView in _views:
		if tv.tile == dragged:
			continue
		if global_x > tv.global_position.x + tv.size.x / 2.0:
			index += 1
	return index


func _accepts(data: Variant) -> bool:
	if not (data is Dictionary) or not (data as Dictionary).has("tile"):
		return false
	var d := data as Dictionary
	if d["type"] == "board_tile":
		return Game.lifted_tile == d["tile"]
	return d["type"] == "hand_tile" and Game.hand.has(d["tile"])


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return _accepts(data)


func _drop_data(at_position: Vector2, data: Variant) -> void:
	_handle_drop(get_global_transform() * at_position, data)


func can_drop_on_tile(_tv: TileView, _at_position: Vector2, data: Variant) -> bool:
	return _accepts(data)


func drop_on_tile(tv: TileView, at_position: Vector2, data: Variant) -> void:
	_handle_drop(tv.get_global_transform() * at_position, data)


func _handle_drop(global_pos: Vector2, data: Variant) -> void:
	var d := data as Dictionary
	var tile: Tile = d["tile"]
	var index := _index_at(global_pos.x, tile)
	if d["type"] == "board_tile":
		Game.return_lifted_to_hand(tile)
		Game.reorder_hand(tile, index)
	else:
		Game.reorder_hand(tile, index)
