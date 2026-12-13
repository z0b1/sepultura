# ShopMap.gd
# Builds the shop floor from an ASCII layout at runtime: a random one (LevelGenerator.gd) or a hand-made one.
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

const LevelGenerator := preload("res://Script/LevelGenerator.gd")

# Hand-made maps. The levels use random ones (LevelGenerator.gd); these are for levels with
# random_map turned off, and the fallback if the generator finds nothing.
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
@export var preview_seed: int = 0:   # anything but 0 previews a random map instead
	set(value):
		preview_seed = value
		if Engine.is_editor_hint() and is_inside_tree():
			_editor_preview()
@export_enum("aisles", "columns", "islands", "mixed", "arena") var preview_style: String = "aisles":
	set(value):
		preview_style = value
		if Engine.is_editor_hint() and is_inside_tree():
			_editor_preview()
@export var floor_color := Color(0.86, 0.85, 0.80)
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

# MAXI signs: a big one above the till and small tags on every shelf block
const SIGN_TEXT := "MAXI"
const SIGN_FONT := preload("res://Assets/Fonts/Bungee.ttf")
const SIGN_RED := Color(0.86, 0.09, 0.12)
const SIGN_YELLOW := Color(1.0, 0.83, 0.1)
const EXTRA_WALL_ROWS := 2   # wall above the map so the HUD doesn't cover the till sign
var _sign_rect := Rect2()
var _shelf_tags: Array[Rect2] = []
var _signs: Node2D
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
	var rows := []
	if preview_seed != 0:
		rows = LevelGenerator.generate(preview_seed, Vector2i(32, 21), preview_style, 0.16, 16, 3)
	if rows.is_empty():
		build(preview_layout_id)
	else:
		build_rows(rows)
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
	build_rows(LAYOUTS[layout_id])


# The map for a level: a random one from `map_seed`, or the level's hand-made layout.
func build_level(data: LevelData, map_seed: int) -> void:
	floor_color = data.floor_color
	if data.random_map:
		var entrances := 4 if data.is_boss else clampi(1 + data.reinforcement_max / 4, 2, 4)
		# a few spare places in line for the people who cut in
		var slots := data.queue_length + (0 if data.is_boss else 5)
		var rows := LevelGenerator.generate(map_seed, data.map_size, data.map_style, data.shelf_density, slots, entrances)
		if not rows.is_empty():
			build_rows(rows)
			return
		push_warning("ShopMap: no random map for seed %d, using layout %d" % [map_seed, data.layout_id])
	build(data.layout_id)


func build_rows(rows: Array) -> void:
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

	# extra wall on top, so the camera can scroll a bit higher than the map
	for y in range(1, EXTRA_WALL_ROWS + 1):
		for x in width:
			set_cell(Vector2i(x, -y), 0, tile_coords["wall"])
	map_rect = Rect2(global_position + Vector2(0, -EXTRA_WALL_ROWS * tile_px), Vector2(width, rows.size() + EXTRA_WALL_ROWS) * tile_px)
	_build_signs(rows)


func _build_signs(rows: Array) -> void:
	_shelf_tags.clear()
	_sign_rect = Rect2()
	var counter_cells: Array[Vector2i] = []
	for y in rows.size():
		var row: String = rows[y]
		var x := 0
		while x < row.length():
			if row[x] == "C":
				counter_cells.append(Vector2i(x, y))
			# a shelf block starts where an S has no S above it; tag the middle of the run
			if row[x] == "S" and (y == 0 or x >= String(rows[y - 1]).length() or String(rows[y - 1])[x] != "S"):
				var start := x
				while x < row.length() and row[x] == "S" and (y == 0 or String(rows[y - 1])[x] != "S"):
					x += 1
				var run := x - start
				var w := minf(38.0, run * tile_px - 6.0)
				var cx := (start + run / 2.0) * tile_px
				_shelf_tags.append(Rect2(cx - w / 2.0, y * tile_px + 2.0, w, 11.0))
				continue
			x += 1
	if not counter_cells.is_empty():
		var min_x := counter_cells[0].x
		var max_x := counter_cells[0].x
		for c in counter_cells:
			min_x = mini(min_x, c.x)
			max_x = maxi(max_x, c.x)
		var cx := (min_x + max_x + 1) / 2.0 * tile_px
		var w := clampf((max_x - min_x + 1) * tile_px * 0.8, 96.0, 180.0)
		# on the top wall, above the till
		_sign_rect = Rect2(cx - w / 2.0, -tile_px + 4.0, w, tile_px * 1.1)

	if _signs == null or not is_instance_valid(_signs):
		_signs = Node2D.new()
		_signs.name = "MaxiSigns"
		add_child(_signs) # no owner: never saved, rebuilt every time
		_signs.draw.connect(_draw_signs)
	_signs.queue_redraw()


func _draw_signs() -> void:
	var font: Font = SIGN_FONT
	if _sign_rect.size.x > 0.0:
		var r := _sign_rect
		_signs.draw_rect(r.grow(3.0), Color(0.1, 0.1, 0.1))
		_signs.draw_rect(r, SIGN_RED)
		_signs.draw_rect(Rect2(r.position.x, r.end.y - 6.0, r.size.x, 6.0), SIGN_YELLOW)
		var size := 26
		var tw := font.get_string_size(SIGN_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var pos := Vector2(r.get_center().x - tw / 2.0, r.position.y + r.size.y * 0.5 + size * 0.3)
		_signs.draw_string_outline(font, pos, SIGN_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(0.45, 0, 0))
		_signs.draw_string(font, pos, SIGN_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color.WHITE)
	for r in _shelf_tags:
		_signs.draw_rect(r, SIGN_RED)
		_signs.draw_rect(Rect2(r.position.x, r.end.y - 2.0, r.size.x, 2.0), SIGN_YELLOW)
		var size := 9
		var tw := font.get_string_size(SIGN_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		_signs.draw_string(font, Vector2(r.get_center().x - tw / 2.0, r.position.y + 8.5), SIGN_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color.WHITE)


func is_floor(pos: Vector2) -> bool:
	var cell := local_to_map(to_local(pos))
	return _astar.is_in_boundsv(cell) and not _astar.is_point_solid(cell)


# A random walkable floor point (global), at least `min_row` rows from the top (below the counter).
func random_floor_point(min_row: int = 3) -> Vector2:
	var r := _astar.region
	for i in 40:
		var cell := Vector2i(randi_range(r.position.x + 1, r.end.x - 2), randi_range(maxi(min_row, r.position.y + 1), r.end.y - 2))
		if not _astar.is_point_solid(cell):
			return to_global(map_to_local(cell))
	return player_start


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
	_rect(img, Rect2i(0, 0, t, t), floor_color)
	_rect(img, Rect2i(0, 0, t, 1), floor_color.darkened(0.14))
	_rect(img, Rect2i(0, 0, 1, t), floor_color.darkened(0.14))
	# 1 queue: floor + yellow stand-here marking
	_rect(img, Rect2i(t, 0, t, t), floor_color)
	_rect(img, Rect2i(t, 0, t, 1), floor_color.darkened(0.14))
	_rect(img, Rect2i(t, 0, 1, t), floor_color.darkened(0.14))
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
