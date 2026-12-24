extends "res://tests/suite.gd"
## The arena: sliding, striking, marks and dodging, waves, the screen.
##   python tools/test.py arena  (or arena:slides,strikes,...)

const Arena = preload("res://scripts/arena.gd")


func _initialize() -> void:
	start(60.0)
	_go.call_deferred()


func _go() -> void:
	await process_frame
	await run_sections("arena", ["slides", "strikes", "marks", "waves", "screen"])


## An arena with just these soldiers ({cell: kind}) and foes, no wave coming.
func made(men: Dictionary, foes_: Dictionary) -> Arena:
	var a := Arena.new(1)
	a.army.clear()
	for p in men:
		a.army[p] = a.unit(men[p])
	for p in foes_:
		a.foes[p] = a.foe(foes_[p])
	a.lull = 999.0
	return a


func _slides() -> void:
	var a := Arena.new(1)
	check(a.army.size() == 9 and Arena.COLS * Arena.ROWS == 20, "starts with 9 soldiers in 20 cells")
	var s = a.army[Vector2i(3, 1)]
	check(a.slide(Vector2i(3, 1), Vector2i(1, 0)) and a.army[Vector2i(4, 1)] == s and not a.army.has(Vector2i(3, 1)), "a soldier slides into the gap beside it")
	var s1 = a.army[Vector2i(1, 1)]
	var s2 = a.army[Vector2i(2, 1)]
	check(a.slide(Vector2i(1, 1), Vector2i(1, 0)) and a.army[Vector2i(2, 1)] == s1 and a.army[Vector2i(3, 1)] == s2, "the line between slides along with it")
	check(not a.slide(Vector2i(3, 0), Vector2i(1, 0)), "no gap that way: nothing moves")
	check(not a.slide(Vector2i(0, 0), Vector2i(0, -1)), "not off the edge")
	check(not a.slide(Vector2i(0, 3), Vector2i(1, 0)), "not from an empty cell")
	check(a.army.size() == 9, "still 9")


func _strikes() -> void:
	var a := made({Vector2i(0, 0): "sword", Vector2i(1, 1): "sword", Vector2i(2, 1): "spear", Vector2i(3, 2): "bow"},
		{Vector2i(0, 0): "s", Vector2i(1, 0): "s", Vector2i(2, 0): "s", Vector2i(3, 2): "s"})
	check(a.target(Vector2i(0, 0)) == Vector2i(0, 0), "a sword at the front reaches the foe at theirs")
	check(a.target(Vector2i(1, 1)) == null, "a sword a row back doesn't")
	check(a.target(Vector2i(2, 1)) == Vector2i(2, 0), "a spear a row back does")
	check(a.target(Vector2i(3, 2)) == Vector2i(3, 2), "a bow reaches up its column")
	var d := made({Vector2i(1, 0): "sword", Vector2i(3, 0): "spear"}, {Vector2i(2, 0): "r", Vector2i(4, 0): "r"})
	check(d.target(Vector2i(1, 0)) == Vector2i(2, 0), "a sword reaches the foe in front and to the side")
	check(d.target(Vector2i(3, 0)) == null, "a spear doesn't")
	for f in a.foes.values():
		f.t = 999.0
	var hp: float = a.foes[Vector2i(0, 0)].hp
	for i in 40:
		a.step(0.05)
	check(a.foes.has(Vector2i(0, 0)) == false or a.foes[Vector2i(0, 0)].hp < hp, "soldiers strike on their own")
	check(a.foes.has(Vector2i(1, 0)) and a.foes[Vector2i(1, 0)].hp == a.foes[Vector2i(1, 0)].max_hp, "nobody in reach: untouched")


func _marks() -> void:
	var a := made({Vector2i(1, 0): "spear", Vector2i(2, 0): "spear", Vector2i(3, 1): "spear"}, {Vector2i(1, 2): "r"})
	a.army[Vector2i(1, 0)].cd = 999.0
	var f = a.foes.values()[0]
	f.t = 0.01
	a.step(0.02)
	f = a.foes.values()[0]
	check(f.marks == [Vector2i(1, 0)], "a rat marks the front cell in its column", str(f.marks))
	var dodger = a.army[Vector2i(2, 0)]
	var stayer = a.army[Vector2i(1, 0)]
	for i in 30:
		a.step(0.05)
	check(stayer.hp < stayer.max_hp, "the one left in the mark is hit")
	check(dodger.hp == dodger.max_hp, "the one beside it isn't")
	check(not a.foes.has(Vector2i(1, 2)) and a.foes.size() == 1, "after its blow the rat moved")
	# a skeleton's column, dodged
	var b := made({Vector2i(0, 0): "spear", Vector2i(0, 1): "spear", Vector2i(1, 2): "bow"}, {Vector2i(0, 2): "s"})
	var g = b.foes.values()[0]
	g.t = 0.01
	b.step(0.02)
	check(b.foes.values()[0].marks.size() == Arena.ROWS, "a skeleton marks its whole column")
	var one = b.army[Vector2i(0, 0)]
	b.slide(Vector2i(0, 0), Vector2i(1, 0))
	b.slide(Vector2i(0, 1), Vector2i(1, 0))
	for i in 40:
		b.step(0.05)
	check(one.hp == one.max_hp and b.army.size() == 3, "slid out of it in time: unhurt")


func _waves() -> void:
	var a := Arena.new(4)
	for i in 30:
		a.step(0.05)
	check(a.wave == 1 and a.foes.size() >= 2, "the first wave comes", str(a.foes.size()))
	var seen := 0
	for i in 4000:
		a.step(0.05)
		a.events.clear()
		seen = maxi(seen, a.wave)
		if a.over:
			break
	check(seen >= 2, "standing still, waves still come", str(seen))
	check(a.over, "and in the end, standing still, the army falls")


func _screen() -> void:
	var g = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	g.keep = false
	await frames(3)
	g.fight()
	await frames(3)
	check(g.mode == "arena" and g.aview.visible, "the arena")
	var from := Vector2i(2, 1)
	var s = g.arena.army[from]
	var at: Vector2 = g.aview.cam.unproject_position(g.aview.army_w(from))
	check(g.aview.cell_at(at) == from, "the cell under a finger")
	var t := InputEventScreenTouch.new()
	t.position = at
	t.pressed = true
	g._unhandled_input(t)
	var d := InputEventScreenDrag.new()
	d.position = at + Vector2(g.aview.cell_px() * 0.8, 0)
	g._unhandled_input(d)
	check(g.arena.army.get(Vector2i(3, 1)) == s, "dragged right: it slides right")
	for i in 60:
		await process_frame
	check(g.aview.bodies.size() >= g.arena.army.size(), "everyone's drawn")
	g.arena.over = true
	g.arena.army.clear()
	await frames(2)
	check(g.mode == "end", "the end page")
	g.back()
	await frames(2)
	check(g.mode == "menu" and g.view.visible, "back to the menu")
