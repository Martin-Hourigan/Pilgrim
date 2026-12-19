extends RefCounted
## One floor: rooms joined by corridors one cell wide, on a grid.
## '#' rock, '.' floor. The army starts in the first room; the stairs down are
## in the room furthest from it.

const W := 40
const H := 40

var map: Array = []  # rows of single-character strings
var rooms: Array = []  # Rect2i
var start := Vector2i.ZERO
var stairs := Vector2i.ZERO
var foes: Array = []  # [letter, cell]
var cages: Array = []  # {at, kind, count}
var depth := 1


func _init(luck: RandomNumberGenerator, depth_ := 1) -> void:
	depth = depth_
	for y in H:
		var row := []
		row.resize(W)
		row.fill("#")
		map.append(row)
	for i in 80:
		if rooms.size() >= 9:
			break
		var r := Rect2i(luck.randi_range(1, W - 10), luck.randi_range(1, H - 10), luck.randi_range(4, 8), luck.randi_range(4, 7))
		if rooms.any(func(o: Rect2i): return o.grow(2).intersects(r)):
			continue
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				map[y][x] = "."
		if not rooms.is_empty():  # (a corridor to the nearest room already there)
			var near: Rect2i = rooms[0]
			for o in rooms:
				if _mid(o).distance_squared_to(_mid(r)) < _mid(near).distance_squared_to(_mid(r)):
					near = o
			_dig(luck, _mid(near), _mid(r))
		rooms.append(r)
	# a second way round, so not everything's a dead end
	for k in 2:
		_dig(luck, _mid(rooms[luck.randi() % rooms.size()]), _mid(rooms[luck.randi() % rooms.size()]))
	start = _mid(rooms[0])
	var far := steps_from(start)
	var best: Rect2i = rooms[1]
	for r in rooms:
		if far.get(_mid(r), 0) > far.get(_mid(best), 0):
			best = r
	stairs = _mid(best)
	var taken := {start: true, stairs: true}
	var with_cage := []
	for i in range(1, rooms.size()):
		if rooms[i] != best and with_cage.size() < (2 if depth == 1 else 1) and luck.randf() < 0.5:
			with_cage.append(i)
	for i in range(1, rooms.size()):
		var r: Rect2i = rooms[i]
		if i in with_cage:
			var at := Vector2i(luck.randi_range(r.position.x, r.end.x - 1), luck.randi_range(r.position.y, r.end.y - 1))
			if not taken.has(at):
				taken[at] = true
				cages.append({"at": at, "kind": ["sword", "spear", "bow"][luck.randi() % 3], "count": luck.randi_range(1, 3)})
		var n := luck.randi_range(1, 2 + depth)
		for k in n:
			var at := Vector2i(luck.randi_range(r.position.x, r.end.x - 1), luck.randi_range(r.position.y, r.end.y - 1))
			if taken.has(at):
				continue
			taken[at] = true
			foes.append([_pick_foe(luck), at])


func _pick_foe(luck: RandomNumberGenerator) -> String:
	var bag := "rrrsa"
	if depth >= 2:
		bag += "ssab"
	if depth >= 3:
		bag += "bbas"
	return bag[luck.randi() % bag.length()]


static func _mid(r: Rect2i) -> Vector2i:
	return r.position + r.size / 2


func _dig(luck: RandomNumberGenerator, a: Vector2i, b: Vector2i) -> void:
	var p := a
	var across_first := luck.randf() < 0.5
	for leg in 2:
		if (leg == 0) == across_first:
			while p.x != b.x:
				p.x += signi(b.x - p.x)
				map[p.y][p.x] = "."
		else:
			while p.y != b.y:
				p.y += signi(b.y - p.y)
				map[p.y][p.x] = "."


func wall(p: Vector2i) -> bool:
	return p.x < 0 or p.y < 0 or p.y >= map.size() or p.x >= (map[p.y] as Array).size() or map[p.y][p.x] == "#"


## Steps from a cell to every floor cell it can reach.
func steps_from(a: Vector2i) -> Dictionary:
	var out := {a: 0}
	var todo := [a]
	while not todo.is_empty():
		var p: Vector2i = todo.pop_front()
		for d in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
			var q: Vector2i = p + d
			if not wall(q) and not out.has(q):
				out[q] = out[p] + 1
				todo.append(q)
	return out
