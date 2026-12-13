# LevelGenerator.gd
# Builds a random shop floor as ASCII rows (same legend as ShopMap.LAYOUTS).
# The same seed and settings always give the same shop.
#
# Order: till -> queue -> shelves -> player start -> entrances for people cutting in.
# Shelves always keep two free tiles between each other and the walls, so there are no dead ends,
# and every map is checked before it is used (see is_valid).
@tool
extends RefCounted

const MIN_SIZE := Vector2i(26, 18)
const TRIES := 80

# Shelf sizes per style. "snap" lines the shelves up into aisles.
const STYLES := {
	"aisles": {"w": [4, 7], "h": [2, 2], "snap": Vector2i(1, 4)},      # long horizontal aisles
	"columns": {"w": [2, 2], "h": [3, 6], "snap": Vector2i(4, 1)},     # vertical aisles
	"islands": {"w": [2, 3], "h": [2, 3], "snap": Vector2i(1, 1)},     # small stands all over
	"mixed": {"w": [2, 6], "h": [1, 5], "snap": Vector2i(1, 1)},       # chaos
	"arena": {"w": [2, 2], "h": [2, 2], "snap": Vector2i(1, 1)},       # boss: a bit of cover, lots of space
}


# Returns the rows, or an empty array if nothing valid came out (the caller then uses a hand-made map).
static func generate(map_seed: int, size: Vector2i, style: String, density: float, queue_slots: int, entrances: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = map_seed
	size = size.max(MIN_SIZE)
	if not STYLES.has(style):
		style = STYLES.keys()[rng.randi_range(0, 3)]
	for i in TRIES:
		var rows := _try_generate(rng, size, style, density, queue_slots, entrances)
		if not rows.is_empty() and is_valid(rows):
			return rows
	return []


static func _try_generate(rng: RandomNumberGenerator, size: Vector2i, style: String, density: float, queue_slots: int, entrances: int) -> Array:
	var w := size.x
	var h := size.y
	var grid := []
	for y in h:
		var row := []
		for x in w:
			row.append("#" if x == 0 or y == 0 or x == w - 1 or y == h - 1 else ".")
		grid.append(row)

	# till: fridges along the top, with the counter and the cashier somewhere between them
	var arena := style == "arena"
	var till := w / 2 if arena else rng.randi_range(5, w - 6)
	for x in range(1, w - 1):
		var at_till := absi(x - till) <= 3
		grid[1][x] = "." if at_till else "F"
		grid[2][x] = "C" if at_till else "F"
	grid[1][till] = "X"

	var queue := _make_queue(rng, till, w, h, queue_slots)
	if queue.is_empty():
		return []
	for c in queue:
		grid[c.y][c.x] = "Q"

	# fridges along the side walls
	for x in [1, w - 2]:
		if rng.randf() < 0.6:
			var from := rng.randi_range(5, h / 2)
			for y in range(from, mini(from + rng.randi_range(4, 8), h - 4)):
				grid[y][x] = "F"

	# shelves
	var keep_free: Array[Rect2i] = [Rect2i(till - 3, 3, 7, 3)] # room in front of the till
	if arena:
		keep_free.append(Rect2i(till - 3, 5, 7, 5)) # the cashier lands here
	var info: Dictionary = STYLES[style]
	var snap: Vector2i = info.snap
	var offset := Vector2i(rng.randi_range(0, snap.x - 1), rng.randi_range(0, snap.y - 1))
	var target := roundi((w - 2) * (h - 4) * density)
	var placed := 0
	for i in 500:
		if placed >= target:
			break
		var s := Vector2i(rng.randi_range(info.w[0], info.w[1]), rng.randi_range(info.h[0], info.h[1]))
		if style == "mixed" and s.x > 3 and s.y > 3:
			s.y = 2 # no huge blocks
		var p := Vector2i(rng.randi_range(4, w - 4 - s.x), rng.randi_range(5, h - 3 - s.y))
		p = p - Vector2i(posmod(p.x - offset.x, snap.x), posmod(p.y - offset.y, snap.y))
		if p.x < 4 or p.y < 5:
			continue
		var rect := Rect2i(p, s)
		if not _can_place(grid, rect, keep_free):
			continue
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				grid[y][x] = "S"
		placed += s.x * s.y
	if placed < target * 0.6:
		return []

	# the player starts as far from the queue as possible, in the lower half
	var start := Vector2i(w / 2, h - 3) if arena else _far_cell(rng, grid, queue, 12, h / 2)
	if start == Vector2i.ZERO or grid[start.y][start.x] != ".":
		return []
	grid[start.y][start.x] = "P"

	# entrances: away from the player and from each other
	var avoid: Array[Vector2i] = [start]
	for i in entrances:
		var e := _far_cell(rng, grid, avoid, 6, 6)
		if e == Vector2i.ZERO:
			return []
		grid[e.y][e.x] = "E"
		avoid.append(e)

	var rows := []
	for row in grid:
		rows.append("".join(row))
	return rows


# A snake that only ever goes down and sideways, so it never touches itself.
static func _make_queue(rng: RandomNumberGenerator, till: int, w: int, h: int, length: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var pos := Vector2i(till, 3)
	cells.append(pos)
	var first := true
	while cells.size() < length:
		for i in rng.randi_range(3, 5) if first else rng.randi_range(2, 4):
			pos.y += 1
			cells.append(pos)
		first = false
		if cells.size() >= length:
			break
		var room_left := pos.x - 3
		var room_right := w - 4 - pos.x
		var dir := -1 if rng.randf() * (room_left + room_right) < room_left else 1
		var room := room_left if dir < 0 else room_right
		if room < 3:
			dir = -dir
			room = room_right if dir > 0 else room_left
		for i in mini(room, rng.randi_range(3, 9)):
			pos.x += dir
			cells.append(pos)
	cells.resize(length)
	for c in cells:
		if c.y > h - 5:
			return []
	return cells


# Two free tiles to the next shelf, one to the queue.
static func _can_place(grid: Array, rect: Rect2i, keep_free: Array[Rect2i]) -> bool:
	for k in keep_free:
		if k.intersects(rect):
			return false
	var near := rect.grow(1)
	var wide := rect.grow(2)
	for y in range(wide.position.y, wide.end.y):
		for x in range(wide.position.x, wide.end.x):
			var ch: String = grid[y][x]
			if ch == "S" or (ch == "Q" and near.has_point(Vector2i(x, y))):
				return false
	return true


# Looks at a few random floor cells and takes the one farthest from `others` (ZERO if all are too close).
static func _far_cell(rng: RandomNumberGenerator, grid: Array, others: Array[Vector2i], samples: int, min_row: int) -> Vector2i:
	var best := Vector2i.ZERO
	var best_dist := 6.0
	for i in samples * 4:
		var c := Vector2i(rng.randi_range(2, grid[0].size() - 3), rng.randi_range(min_row, grid.size() - 3))
		if grid[c.y][c.x] != ".":
			continue
		var dist := INF
		for o in others:
			dist = minf(dist, Vector2(c - o).length())
		if dist > best_dist:
			best_dist = dist
			best = c
	return best


# Everything in the store must be reachable on foot from the player start.
static func is_valid(rows: Array) -> bool:
	var start := Vector2i(-1, -1)
	var walkable := {}
	for y in range(3, rows.size()):
		for x in rows[y].length():
			var ch: String = rows[y][x]
			if ch in [".", "Q", "E", "P"]:
				walkable[Vector2i(x, y)] = true
			if ch == "P":
				start = Vector2i(x, y)
	if start.x < 0:
		return false
	var todo: Array[Vector2i] = [start]
	var seen := {start: true}
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var n: Vector2i = c + d
			if walkable.has(n) and not seen.has(n):
				seen[n] = true
				todo.append(n)
	return seen.size() == walkable.size()
