extends "res://tests/suite.gd"
## godot --headless --path . --script res://tests/walk.gd [-- level,walks,screen]

const Sim = preload("res://scripts/sim.gd")
const Level = preload("res://scripts/level.gd")


func _initialize() -> void:
	start(100.0)
	_go.call_deferred()


func _go() -> void:
	await process_frame
	await run_sections("walk", ["level", "walks", "screen"])


func run(weapon: String, way: String, takes: Array) -> RefCounted:
	var s = Sim.new(weapon)
	while s.over == "" and s.ticks < 20 * 300:
		if not s.pending.is_empty():
			s.choose(way if s.pending.kind == "fork" else ("take" if s.pending.id in takes else "keep"))
		s.step()
	return s


func _level() -> void:
	var ok := true
	for r in Level.MAP:
		ok = ok and (r as String).length() == (Level.MAP[0] as String).length()
	for c in "HSEF123LRMGB":
		ok = ok and Level.find(c).x >= 0
	check(ok, "the map's whole, with every stop on it")


## Every set of choices gets somewhere: a win or a death, never stuck.
func _walks() -> void:
	var ends := {}
	var stuck := []
	for w in Sim.WEAPONS:
		for way in ["left", "right"]:
			for takes in [[], ["spear"], ["greatsword", "daggers"]]:
				var s = run(w, way, takes)
				ends[s.over] = true
				var line := "%s %s %s" % [w, way, takes]
				if s.over == "":
					stuck.append(line)
				if "show" in OS.get_cmdline_user_args():
					print("   ", line, " -> ", s.over, " ", s.ticks / 20, "s hp ", int(s.hero.hp), " flasks ", s.flasks, " ", s.ended, " y ", s.hero.pos.y)
	check(stuck.is_empty(), "no walk gets stuck", str(stuck))
	check(ends.has("win") and ends.has("lose"), "some make it, some don't")
	var a = run("sword", "left", [])
	var b = run("sword", "left", [])
	check(a.ticks == b.ticks and a.hero.hp == b.hero.hp, "the same choices go the same way")


func _screen() -> void:
	if not ResourceLoader.exists("res://scripts/main.gd"):
		return
	var g = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	await frames(3)
	check(g.mode == "fire", "starts at the bonfire")
	g.set_out()
	Engine.time_scale = 20.0
	var asked := {}
	for i in 6000:
		await process_frame
		if not g.sim.pending.is_empty():
			asked[g.sim.pending.kind] = true
			g.answer("left" if g.sim.pending.kind == "fork" else "take")
		if g.mode == "end":
			break
	Engine.time_scale = 1.0
	check(asked.has("weapon"), "it asks about a weapon", str(asked))
	check(g.mode == "end", "the walk ends", g.sim.over)
	g.back()
	await frames(3)
	check(g.mode == "fire" and "spear" in g.known, "back at the fire, with what was found to pick from")
