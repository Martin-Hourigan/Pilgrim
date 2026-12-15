extends "res://tests/suite.gd"
## godot --headless --path . --script res://tests/walk.gd [-- level,cards,walks,screen]

const Sim = preload("res://scripts/sim.gd")


func _initialize() -> void:
	start(150.0)
	_go.call_deferred()


func _go() -> void:
	await process_frame
	await run_sections("walk", ["level", "cards", "walks", "run", "screen"])


func card(id: String) -> Dictionary:
	return {"id": id, "parts": [id]}


## A walk with cards played as they come: "none", or any that fit, by luck.
func run(seed_: int, how: String) -> RefCounted:
	var s = Sim.new(seed_)
	var luck := RandomNumberGenerator.new()
	luck.seed = seed_
	while s.over == "" and s.ticks < 20 * 600:
		if not s.pending.is_empty():
			s.choose(s.pending.of[0] if s.pending.kind == "card" else ["left", "right"][luck.randi() % 2])
		s.step()
		s.events.clear()
		if how == "any" and s.ticks % 25 == 0 and not s.hand.is_empty():
			if luck.randf() < 0.3 and s.hand.size() > 1 and s.combine(0, 1 + luck.randi() % (s.hand.size() - 1)):
				continue
			s.play(luck.randi() % s.hand.size(), Sim.SLOTS[luck.randi() % 4])
	return s


func _level() -> void:
	var ok := true
	for i in 30:
		var s = Sim.new(i)
		for r in s.level.map:
			ok = ok and (r as String).length() == 15
		for f in s.foes:
			ok = ok and s.fits(f, f.pos)
		ok = ok and s.level.forks.size() == 2
	check(ok, "30 paths, all whole, everyone standing on ground")


func _cards() -> void:
	var s = Sim.new(1)
	s.hand = [card("wood"), card("steel"), card("fire"), card("wood"), card("steel"), card("wood"), card("ice"), card("wood")]
	s.play(0, "weapon")
	check(s.weapon.id == "club", "wood: a club")
	s.play(0, "weapon")
	check(s.weapon.id == "knife", "steel takes its place: a dagger")
	s.weapon.left = 3
	s.play(0, "weapon")  # fire
	check(s.weapon.el == "fire" and s.weapon.left == 3, "fire doesn't reset the wear")
	check(s.combine(0, 1) and s.hand[0].id == "sword", "wood and steel in the hand: a sword")
	check(s.combine(0, 1) and s.hand[0].id == "spear", "and another wood: a spear")
	check(not s.combine(0, 1) and not s.combine(0, 2), "no ice in it, and no fourth")
	check(not s.play(0, "shield"), "no spear on a shield")
	var gone: int = s.spent.size()
	s.play(0, "weapon")
	check(s.weapon.id == "spear" and s.weapon.el == "fire" and s.weapon.left == Sim.WEAPONS.spear.lasts and s.spent.size() == gone + 3, "a spear in hand, still alight; three cards go back")
	s.play(0, "weapon")  # ice
	check(s.weapon.el == "ice", "ice takes the fire's place")
	s.weapon.left = 1
	s._wear("weapon")
	check(s.weapon.id == "plain" and s.weapon.el == "", "worn out: the old sword, no ice")
	s.hand = [card("fire"), card("ice"), card("fire"), card("wood")]
	check(s.combine(0, 1) and s.hand[0].id == "water", "fire and ice make water")
	check(not s.combine(1, 0), "water won't mix again")
	check(not s.combine(1, 2), "fire and wood don't mix")
	check(not s.play(0, "spell") and s.hand.size() == 3, "no spell with nobody there")
	check(not s.play(2, "dodge"), "no wood on a dodge")
	var n: int = s.spent.size()
	s.play(0, "shield")
	check(s.spent.size() == n + 2 and s.shield.el == "water", "a mix goes back as its two cards")
	for el in ["fire", "ice", "lightning", "water", "explosion", "storm", "fire2", "ice2", "lightning2"]:
		var t = Sim.new(3)
		var who = t.foes[-1]
		who.awake = true
		who.pos = t.hero.pos + Vector2i(0, -2)
		who.from = who.pos
		t._mark()
		var hp: float = who.hp
		t.hand = [card(el)]
		t.play(0, "spell")
		t._elements()
		for i in 12:
			t._elements()
		check(who.hp < hp, el + " cast: hurts")


func _run() -> void:
	var s = Sim.new(2, "spear")
	check(s.run and s.weapon.id == "spear" and s.hand.is_empty() and s.pending.kind == "pick", "a run: the spear, no cards, a pick first")
	var places: Array = s.pending.of.map(func(o): return o.place)
	check(places == Sim.RUN_PLACES, "one for each place", str(s.pending.of))
	s.pending = {"kind": "pick", "of": [{"place": "weapon", "el": "ice"}, {"place": "dodge", "el": "wood"}, {"place": "spell", "el": "steel"}]}
	s.choose("0")
	check(s.weapon.el == "ice" and not s.weapon.big and s.pending.is_empty(), "ice on the weapon")
	s.pending = {"kind": "pick", "of": [{"place": "weapon", "el": "ice"}], "fork": 0}
	s.choose("0")
	check(s.weapon.big and s.pending.kind == "fork", "ice again: bigger; then the way")
	s.pending = {}
	check(not s.cast(), "no spell yet")
	s.spell.el = "steel"
	check(not s.cast(), "nobody there")
	var f = s.foes[-1]
	f.awake = true
	f.pos = s.hero.pos + Vector2i(0, -2)
	f.from = f.pos
	s._mark()
	var hp: float = f.hp
	check(s.cast() and f.hp < hp and s.charges == Sim.CHARGES - 1, "steel: knives into them, a charge gone")
	s.charges = 0
	check(not s.cast(), "none left")
	s.weapon.big = false
	f.hp = 999.0
	s._struck(f)
	s._struck(f)
	check(f.frozen == 0, "two ice hits: cold")
	s._struck(f)
	check(f.frozen > 0, "the third: frozen")
	s.weapon.el = "storm"
	s._struck(f)
	check(s.storm == 0, "storm on the weapon: no cloud")
	s.weapon.el = "explosion"
	s.events.clear()
	s._struck(f)
	s._struck(f)
	var blew := func(): return s.events.any(func(e): return e.what == "blast")
	check(not blew.call(), "two planted")
	s._struck(f)
	check(blew.call(), "the third goes off")
	var stuck := []
	for i in 10:
		var t = Sim.new(i + 1, Sim.RUN_WEAPONS[i % Sim.RUN_WEAPONS.size()])
		var luck := RandomNumberGenerator.new()
		luck.seed = i
		var picks := 0
		while t.over == "" and t.ticks < 20 * 600:
			if not t.pending.is_empty():
				if t.pending.kind == "pick":
					picks += 1
				t.choose(str(luck.randi() % 3) if t.pending.kind == "pick" else ["left", "right"][luck.randi() % 2])
			t.step()
			t.events.clear()
			if t.ticks % 40 == 0:
				t.cast()
		if t.over == "" or t.over == "win" and picks != 8:
			stuck.append([i + 1, t.over, picks, t.hero.pos])
		if "show" in OS.get_cmdline_user_args():
			print("   -> run ", i + 1, " ", t.weapon.id, " ", t.over, " ", t.ticks / 20, "s picks ", picks, " ", t.weapon.el, "/", t.dodge.el, "/", t.spell.el)
	check(stuck.is_empty(), "runs go to the end, picking on the way", str(stuck))


func _walks() -> void:
	var stuck := []
	for how in ["none", "any"]:
		for i in (4 if how == "none" else 14):
			var began := Time.get_ticks_msec()
			var s = run(i + 1, how)
			if s.over == "":
				stuck.append([how, i + 1, s.hero.pos])
			if "show" in OS.get_cmdline_user_args():
				print("   -> ", how, " ", i + 1, " ", s.over, " ", s.ticks / 20, "s slain ", s.slain, "/", s.foes.size(), " hp ", int(s.hero.hp), " fl ", s.flasks, " ", s.ended, " boss ", int(s.foes[0].hp), " took ", Time.get_ticks_msec() - began)
	check(stuck.is_empty(), "no walk gets stuck", str(stuck))
	var a = run(5, "any")
	var b = run(5, "any")
	check(a.ticks == b.ticks and a.hero.hp == b.hero.hp, "the same path and plays go the same way")


func _screen() -> void:
	var g = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	await frames(3)
	check(g.mode == "fire", "starts at the bonfire")
	g.set_out()
	await frames(5)
	var n: int = g.sim.hand.size()
	var touch := func(p: Vector2, down: bool) -> void:
		var e := InputEventScreenTouch.new()
		e.position = p
		e.pressed = down
		g._unhandled_input(e)
	g.sim.hand[0] = card("wood")
	touch.call(g.card_rect(0).get_center(), true)
	check(g.drag == 0, "a card's picked up")
	var m := InputEventScreenDrag.new()
	m.position = g.slot_rect("weapon").get_center()
	g._unhandled_input(m)
	touch.call(m.position, false)
	check(g.sim.hand.size() == n - 1 and g.drag == -1 and g.sim.weapon.id == "club", "and dropped on the weapon")
	Engine.time_scale = 12.0
	var asked := {}
	for i in 12000:
		await process_frame
		if not g.sim.pending.is_empty():
			asked[g.sim.pending.kind] = true
			g.answer(g.sim.pending.of[0] if g.sim.pending.kind == "card" else "left")
		g.sim.hero.hp = maxf(g.sim.hero.hp, 60.0)  # (to see the whole way)
		if i % 20 == 0 and not g.sim.hand.is_empty():
			g.sim.play(0, Sim.SLOTS[(i / 20) % 4])
		if g.mode == "end":
			break
	Engine.time_scale = 1.0
	check(asked.has("card") and asked.has("fork"), "it asks for a card and a way", str(asked))
	check(g.mode == "end", "the walk ends", g.sim.over)
	g.back()
	await frames(3)
	check(g.mode == "fire", "back at the fire")
	g.style = "run"
	g.arm = "bow"
	g._fresh()
	g.set_out()
	await frames(3)
	check(g.sim.run and g.sim.weapon.id == "bow" and g.sim.pending.kind == "pick", "a run with the bow asks first")
	g.answer("2")
	await frames(3)
	check(g.sim.pending.is_empty() and g.sim.spell.el != "", "the pick goes on the spell")
	g.back()
