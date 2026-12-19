extends "res://tests/suite.gd"
## The crawl: floors, moving the army, fighting, cages, stairs, the screen.
##   python tools/test.py crawl  (or crawl:floors,moves,...)

const Sim = preload("res://scripts/sim.gd")
const Dungeon = preload("res://scripts/dungeon.gd")


func _initialize() -> void:
	start(110.0)
	_go.call_deferred()


func _go() -> void:
	await process_frame
	await run_sections("crawl", ["floors", "moves", "fights", "plays", "screen"])


func _floors() -> void:
	var ok := true
	for i in 30:
		var luck := RandomNumberGenerator.new()
		luck.seed = i
		var d := Dungeon.new(luck, 1 + i % 4)
		var far := d.steps_from(d.start)
		ok = ok and far.has(d.stairs) and d.rooms.size() >= 4
		for f in d.foes:
			ok = ok and far.has(f[1])
		for c in d.cages:
			ok = ok and far.has(c.at)
	check(ok, "30 floors: stairs, foes and cages all reachable")


## A sim with no foes, on a floor made to measure.
func empty(rows: Array) -> Sim:
	var s := Sim.new(1)
	s.foes.clear()
	s.cages.clear()
	s.floor_.map = []
	for r in rows:
		s.floor_.map.append(Array((r as String).split("", false)))
	s.floor_.stairs = Vector2i(99, 99)
	return s


func _moves() -> void:
	var s := empty([
		"#######",
		"#.....#",
		"#.###.#",
		"#.###.#",
		"#.....#",
		"#######",
	])
	s.trail = [Vector2i(1, 4)]
	s.dir = 0
	s._form()
	check(s.ranks.size() == 3 and s.ranks[0][0].kind == "sword" and s.ranks[2][2].kind == "bow", "9 soldiers: 3 ranks, swords first, bows last")
	s.forward()
	s.forward()
	check(s.at(0) == Vector2i(1, 2) and s.at(1) == Vector2i(1, 3) and s.at(2) == Vector2i(1, 4), "they follow the front rank, a cell each")
	var t: int = s.turns
	s.turn(1)
	check(s.turns == t and s.dir == 1, "turning takes no turn")
	check(not s.forward() and s.turns == t, "a wall: no step")
	s.turn(-1)
	s.forward()
	s.turn(1)
	s.forward()
	check(s.at(0) == Vector2i(2, 1) and s.at(1) == Vector2i(1, 1) and s.at(2) == Vector2i(1, 2), "round the corner, in single file")
	s.back()
	check(s.at(0) == Vector2i(1, 1) and s.at(2) == Vector2i(1, 3) and s.dir == 1, "backing up the way they came, still facing on")
	s.turn(-1)
	s.turn(-1)
	s.turn(-1)  # (facing back down the column)
	s.forward()
	check(s.ranks[0][0].kind == "sword" and s.at(0) == Vector2i(1, 3) and s.dir == 2, "into their own column: they turn round, swords to the front", str(s.trail.slice(0, 3)))


func _fights() -> void:
	var s := empty([
		"#########",
		"#.......#",
		"#.......#",
		"#.......#",
		"#.......#",
		"#.......#",
		"#########",
	])
	s.trail = [Vector2i(4, 3), Vector2i(4, 4), Vector2i(4, 5)]
	s._form()
	var f := Sim.Foe.new()
	f.kind = "s"
	f.def = Sim.FOES.s
	f.pos = Vector2i(4, 2)
	f.hp = 200.0
	f.max_hp = 200.0
	f.awake = true
	s.foes = [f]
	s.wait()
	var by := {}
	for e in s.events:
		if e.what == "hit":
			by[e.kind] = by.get(e.kind, 0) + 1
	check(by.get("sword", 0) == 3 and by.get("spear", 0) == 2 and by.get("bow", 0) == 2, "a foe ahead: the front rank, the spears behind it and the bows all hit", str(by))
	check(s.events.any(func(e): return e.what == "hurt"), "and it hits back")
	f.hp = 1.0
	s.wait()
	check(s.foes.is_empty() and s.slain == 1, "slain")
	s.cages = [{"at": Vector2i(4, 2), "kind": "spear", "count": 2}]
	s.forward()
	check(s.men.size() == 11 and s.cages.is_empty(), "a cage opened: two more spears")
	var d: int = s.depth
	s.floor_.stairs = Vector2i(4, 1)
	s.forward()
	check(s.depth == d + 1 and s.trail.size() == 1, "down the stairs: the next floor")


func _plays() -> void:
	var stuck := []
	var deepest := 0
	for i in 12:
		var s := Sim.new(i + 1)
		var luck := RandomNumberGenerator.new()
		luck.seed = i
		var moves := 0
		while not s.over and moves < 1500:
			moves += 1
			# (mostly toward the stairs, sometimes anything)
			var far: Dictionary = s.floor_.steps_from(s.floor_.stairs)
			var best := -1
			for k in 4:
				var q: Vector2i = s.trail[0] + Sim.DIRS[k]
				if far.has(q) and (best < 0 or far[q] < far[s.trail[0] + Sim.DIRS[best]]):
					best = k
			if luck.randf() < 0.2 or best < 0:
				[func(): s.turn(1), func(): s.forward(), func(): s.back(), func(): s.strafe(1), func(): s.wait()][luck.randi() % 5].call()
			else:
				s.dir = best
				s.forward()
			s.events.clear()
			if s.men.size() != s.ranks.reduce(func(a, r): return a + r.size(), 0):
				stuck.append([i, "ranks"])
				break
		deepest = maxi(deepest, s.depth)
	check(stuck.is_empty(), "12 crawls, the ranks always whole", str(stuck))
	check(deepest >= 2, "and some get down the stairs", str(deepest))


func _screen() -> void:
	var g = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	await frames(3)
	check(g.mode == "menu", "starts at the menu")
	g.set_out()
	await frames(2)
	var t: int = g.sim.turns
	var touch := func(p: Vector2) -> void:
		var e := InputEventScreenTouch.new()
		e.position = p
		e.pressed = true
		g._unhandled_input(e)
	await frames(1)
	touch.call(g.pad_rect("wait").get_center())
	check(g.sim.turns == t + 1, "WAIT pressed: a turn")
	touch.call(g.pad_rect("right").get_center())
	check(g.sim.dir == 1, "the turn button turns them")
	for i in 30:
		g.act(["forward", "left", "forward", "strafe_right", "back"][i % 5])
		await frames(1)
	check(g.view.bodies.size() >= g.sim.men.size(), "everyone's drawn")
	g.sim.over = true
	g._see()
	check(g.mode == "end", "the end page")
	g.back()
	await frames(2)
	check(g.mode == "menu", "back to the menu")
