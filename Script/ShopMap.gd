# ShopMap.gd
# Builds the shop floor from an ASCII layout at runtime.
#
# Legend:
#   #  wall               S  shelf (blocks you and cans)
#   F  fridge (same)      C  checkout counter (blocks walking, cans fly over it)
#   .  floor              Q  queue slot (floor with a marking); the line is ordered from the cashier outward
#   P  player start       X  cashier position (behind the counter)
#   E  spawn point for people cutting into the line (reinforcements)
#
# In the editor the map is shown as a preview: pick which layout with `preview_layout_id`.
# The preview is not saved into the scene; the game builds the map from the level's LevelData.
#
# To use a real tileset: set `atlas_texture` in the Inspector and fix `tile_coords`
# (which atlas cell each tile kind uses) and `tile_px`.
@tool
class_name ShopMap
extends TileMapLayer

const LAYOUTS := {
	1: [
		"##############################",
		"#...X........................#",
		"#CCCCCCCFFFFFFFFFFFFFFFFFFFFF#",
		"#....Q.......................#",
		"#....Q.....SSSSSS..SSSSSS....#",
		"#....Q.....SSSSSS..SSSSSS....#",
		"#....Q.......................#",
		"#....Q.....SSSSSS..SSSSSS....#",
		"#....Q.....SSSSSS..SSSSSS....#",
		"#....Q.......................#",
		"#....Q.....SSSSSS..SSSSSS..E.#",
		"#....Q.....SSSSSS..SSSSSS....#",
		"#....Q.......................#",
		"#....QQQQ....................#",
		"#.........SSSSS..SSSSSS......#",
		"#..E......SSSSS..SSSSSS......#",
		"#............................#",
		"#.........................P..#",
		"#............................#",
		"##############################",
	],
	2: [
		"##############################",
		"#.............X..............#",
		"#FFFFFFFFFFCCCCCCCFFFFFFFFFFF#",
		"#.............Q..............#",
		"#.............Q..............#",
		"#..SSSSSS.....Q.....SSSSSS...#",
		"#..SSSSSS.....Q.....SSSSSS...#",
		"#.............Q..............#",
		"#.......QQQQQQQ..............#",
		"#.......Q....................#",
		"#..SSSSSQ.....SSSSSS..SSSSSS.#",
		"#..SSSSSQ.....SSSSSS..SSSSSS.#",
		"#.......Q....................#",
		"#.......QQQQQQQQQ............#",
		"#...............Q............#",
		"#..E....SSSSS...Q....SSSSS.E.#",
		"#...............Q............#",
		"#............................#",
		"#.........................P..#",
		"##############################",
	],
	3: [
		"##############################",
		"#FFFFFFFFFFFF..X..FFFFFFFFFFF#",
		"#FFFFFFFFFFFCCCCCCCFFFFFFFFFF#",
		"#..............Q.............#",
		"#..............Q.............#",
		"#..............Q.............#",
		"#............................#",
		"#...SS.....SS......SS.....SS.#",
		"#...SS.....SS......SS.....SS.#",
		"#............................#",
		"#............................#",
		"#..E......................E..#",
		"#............................#",
		"#...SS.....SS......SS.....SS.#",
		"#...SS.....SS......SS.....SS.#",
		"#............................#",
		"#............................#",
		"#..............P.............#",
		"#..E.......................E.#",
		"##############################",
	],
}

const SOLID_ENV := ["wall", "shelf", "fridge"] # physics layer 5: blocks everything
const SOLID_COUNTER := ["counter"]             # physics layer 6: blocks walking only

@export_range(1, 3) var preview_layout_id: int = 1:
	set(value):
		preview_layout_id = value
		if Engine.is_editor_hint() and is_inside_tree():
			_editor_preview()
@export var atlas_texture: Texture2D
@export var tile_px: int = 32
@export var tile_coords := {
	"floor": Vector2i(0, 0),
	"queue": Vector2i(1, 0),
	"wall": Vector2i(2, 0),
	"shelf": Vector2i(3, 0),
	"fridge": Vector2i(4, 0),
	"counter": Vector2i(5, 0),
}

var queue_slots: Array[Vector2] = []   # global positions, index 0 = at the till
var spawn_points: Array[Vector2] = []
var player_start := Vector2.ZERO
var cashier_pos := Vector2.ZERO
var map_rect := Rect2()
var _astar := AStarGrid2D.new() # so angry shoppers can run around the shelves


var _markers: Node2D


func _ready() -> void:
	if Engine.is_editor_hint():
		_editor_preview()


func _notification(what: int) -> void:
	if not Engine.is_editor_hint():
		return
	if what == NOTIFICATION_EDITOR_PRE_SAVE:
		clear()
		tile_set = null
	elif what == NOTIFICATION_EDITOR_POST_SAVE:
		_editor_preview()


# Editor only: draw the layout plus markers for the player, the queue order, the cashier and spawn points.
func _editor_preview() -> void:
	build(preview_layout_id)
	if _markers == null or not is_instance_valid(_markers):
		_markers = Node2D.new()
		_markers.z_index = 10
		add_child(_markers) # no owner, so it is never saved into the scene
		_markers.draw.connect(_draw_markers)
	_markers.queue_redraw()


func _draw_markers() -> void:
	var font := ThemeDB.fallback_font
	_markers.draw_circle(player_start, 10.0, Color(0.2, 0.9, 0.2, 0.9))
	_markers.draw_string(font, player_start + Vector2(-6, 5), "P", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.BLACK)
	_markers.draw_circle(cashier_pos, 10.0, Color(1, 0.4, 0.7, 0.9))
	_markers.draw_string(font, cashier_pos + Vector2(-6, 5), "X", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.BLACK)
	for pt in spawn_points:
		_markers.draw_circle(pt, 9.0, Color(1, 0.6, 0.1, 0.9))
		_markers.draw_string(font, pt + Vector2(-5, 5), "E", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.BLACK)
	for i in queue_slots.size():
		_markers.draw_string(font, queue_slots[i] + Vector2(-8, 5), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.6, 0.1, 0.1))


func build(layout_id: int) -> void:
	if not LAYOUTS.has(layout_id):
		push_error("ShopMap: no layout %d, using 1" % layout_id)
		layout_id = 1
	var rows: Array = LAYOUTS[layout_id]
	tile_set = _make_tileset()
	clear()
	queue_slots.clear()
	spawn_points.clear()

	var q_cells: Array[Vector2i] = []
	var cashier_cell := Vector2i.ZERO
	var width := 0
	_astar.region = Rect2i(0, 0, rows[0].length(), rows.size())
	_astar.cell_size = Vector2(tile_px, tile_px)
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_astar.update()
	for y in rows.size():
		var row: String = rows[y]
		width = maxi(width, row.length())
		for x in row.length():
			var cell := Vector2i(x, y)
			var ch := row[x]
			var kind := _kind_for(ch)
			set_cell(cell, 0, tile_coords[kind])
			_astar.set_point_solid(cell, kind in SOLID_ENV or kind in SOLID_COUNTER)
			match ch:
				"Q": q_cells.append(cell)
				"P": player_start = to_global(map_to_local(cell))
				"X":
					cashier_cell = cell
					cashier_pos = to_global(map_to_local(cell))
				"E": spawn_points.append(to_global(map_to_local(cell)))

	for cell in _order_queue(q_cells, cashier_cell):
		queue_slots.append(to_global(map_to_local(cell)))
	map_rect = Rect2(global_position, Vector2(width, rows.size()) * tile_px)


# Direction to walk from one global position to another, going around shelves.
func walk_direction(from: Vector2, to: Vector2) -> Vector2:
	var a := local_to_map(to_local(from))
	var b := local_to_map(to_local(to))
	if a != b and _astar.is_in_boundsv(a) and _astar.is_in_boundsv(b):
		var path := _astar.get_id_path(a, b)
		if path.size() > 2:
			return from.direction_to(to_global(map_to_local(path[1])))
	return from.direction_to(to)


func _kind_for(ch: String) -> String:
	match ch:
		"#": return "wall"
		"S": return "shelf"
		"F": return "fridge"
		"C": return "counter"
		"Q": return "queue"
		_: return "floor"


# The queue is a chain of Q cells. Start from the one nearest the cashier and walk the chain.
func _order_queue(cells: Array[Vector2i], cashier_cell: Vector2i) -> Array[Vector2i]:
	var ordered: Array[Vector2i] = []
	if cells.is_empty():
		return ordered
	var remaining := cells.duplicate()
	var current: Vector2i = remaining[0]
	for c in remaining:
		if Vector2(c - cashier_cell).length() < Vector2(current - cashier_cell).length():
			current = c
	while true:
		ordered.append(current)
		remaining.erase(current)
		var next_found := false
		for dir in [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]:
			if remaining.has(current + dir):
				current = current + dir
				next_found = true
				break
		if not next_found:
			break
	return ordered


func _make_tileset() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(tile_px, tile_px)
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(0, 1 << 4) # layer 5 Static_Env
	ts.set_physics_layer_collision_mask(0, 0)
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(1, 1 << 5) # layer 6 Counter
	ts.set_physics_layer_collision_mask(1, 0)

	var src := TileSetAtlasSource.new()
	src.texture = atlas_texture if atlas_texture else _make_placeholder_texture()
	src.texture_region_size = Vector2i(tile_px, tile_px)
	ts.add_source(src, 0)

	var h := tile_px / 2.0
	var square := PackedVector2Array([Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)])
	for kind in tile_coords:
		var coords: Vector2i = tile_coords[kind]
		if not src.has_tile(coords):
			src.create_tile(coords)
		var td := src.get_tile_data(coords, 0)
		var layer := -1
		if kind in SOLID_ENV:
			layer = 0
		elif kind in SOLID_COUNTER:
			layer = 1
		if layer >= 0:
			td.add_collision_polygon(layer)
			td.set_collision_polygon_points(layer, 0, square)
	return ts


# Simple generated tiles so the game runs before the real tileset arrives.
func _make_placeholder_texture() -> Texture2D:
	var t := tile_px
	var img := Image.create(t * 6, t, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234

	# 0 floor: light tiles with grout lines
	_rect(img, Rect2i(0, 0, t, t), Color(0.86, 0.85, 0.80))
	_rect(img, Rect2i(0, 0, t, 1), Color(0.74, 0.73, 0.68))
	_rect(img, Rect2i(0, 0, 1, t), Color(0.74, 0.73, 0.68))
	# 1 queue: floor + yellow stand-here marking
	_rect(img, Rect2i(t, 0, t, t), Color(0.86, 0.85, 0.80))
	_rect(img, Rect2i(t, 0, t, 1), Color(0.74, 0.73, 0.68))
	_rect(img, Rect2i(t, 0, 1, t), Color(0.74, 0.73, 0.68))
	_rect(img, Rect2i(t + 6, t / 2 - 2, t - 12, 4), Color(0.95, 0.78, 0.15))
	# 2 wall
	_rect(img, Rect2i(t * 2, 0, t, t), Color(0.24, 0.26, 0.31))
	_rect(img, Rect2i(t * 2, 0, t, 3), Color(0.36, 0.38, 0.44))
	# 3 shelf: wood frame with products
	_rect(img, Rect2i(t * 3, 0, t, t), Color(0.45, 0.30, 0.18))
	for row in 3:
		for col in 3:
			var c := Color.from_hsv(rng.randf(), 0.65, 0.9)
			_rect(img, Rect2i(t * 3 + 3 + col * 9, 3 + row * 9, 8, 7), c)
	# 4 fridge: white-blue with glass
	_rect(img, Rect2i(t * 4, 0, t, t), Color(0.88, 0.92, 0.96))
	_rect(img, Rect2i(t * 4 + 3, 3, t - 6, t - 8), Color(0.55, 0.75, 0.90))
	for i in 4:
		_rect(img, Rect2i(t * 4 + 5 + i * 6, 8, 4, 10), Color(0.75, 0.55, 0.15)) # beer bottles
	# 5 counter: grey top with red stripe
	_rect(img, Rect2i(t * 5, 0, t, t), Color(0.62, 0.63, 0.66))
	_rect(img, Rect2i(t * 5, t - 7, t, 5), Color(0.80, 0.12, 0.12))
	_rect(img, Rect2i(t * 5 + 4, 4, t - 8, 10), Color(0.20, 0.20, 0.22)) # conveyor belt
	return ImageTexture.create_from_image(img)


func _rect(img: Image, r: Rect2i, c: Color) -> void:
	img.fill_rect(r, c)
