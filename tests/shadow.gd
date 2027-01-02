extends "res://tests/suite.gd"
## SHADOW: the map, moving, swings, enemies, cards, dying and resting, the
## screen.   python tools/test.py shadow  (or shadow:moves,swings,...)

const Shadow = preload("res://scripts/shadow.gd")


func _initialize() -> void:
	start(90.0)
	_go.call_deferred()


func _go() -> void:
	await process_frame
	await run_sections("shadow", ["map", "moves", "swings", "foes", "cards", "rest", "screen"])


## A fresh game with no enemies (or just the ones given, by kind, px ahead).
func game(foes_: Array = []) -> Shadow:
	var s := Shadow.new(1)
	s.foes.clear()
	for f in foes_:
		var u := Shadow.Unit.new()
		var d: Dictionary = Shadow.FOES[f[0]]
		u.kind = f[0]
		u.rig = d.rig
		u.w = d.w
		u.h = d.h
		u.scale = d.scale
		u.most = d.hp
		u.hp = u.most
		u.pos = s.hero.pos + Vector2(f[1], 0)
		u.was = u.pos
		u.face = -1
		u.pose = s.hold_of(u)
		u.was_pose = u.pose
		s.foes.append(u)
	return s


func steps(s: Shadow, n: int) -> void:
	for i in n:
		s.step()


## Steps with the enemies standing still and taking it.
func calm(s: Shadow, n: int) -> void:
	for i in n:
		for f in s.foes:
			f.cur = {"k": "wait", "s": 0, "n": 9999}
			f.hurt = 0
		s.step()


func _map() -> void:
	var s := Shadow.new(1)
	var kinds := {}
	for f in s.foes:
		kinds[f.kind] = kinds.get(f.kind, 0) + 1
	check(s.rest_at != Vector2.ZERO and s.hero.pos == s.rest_at, "he starts at the rest spot")
	check(kinds.get("soldier", 0) == 3 and kinds.get("archer", 0) == 1 and kinds.get("boss", 0) == 1, "3 soldiers, an archer, the knight", str(kinds))
	check(s.ground_under(s.hero.pos) and not s.hero.air, "standing on the ground")
	check(s.hand.size() == Shadow.DEAL, "dealt %d cards" % Shadow.DEAL)
	# the way into the knight's arena: walk off the raised ground under its wall
	var w := Shadow.new(1)
	w.foes = []
	w.hero.pos = Vector2(101 * 8, 20 * 8)
	w.hero.was = w.hero.pos
	w.hold = 1
	steps(w, 40)
	check(w.hero.pos.x > 108 * 8 and not w.hero.air, "walks into the knight's arena", str(w.hero.pos))


func _moves() -> void:
	var s := game()
	check(not s.busy(), "nothing pressed: the world waits")
	var x := s.hero.pos.x
	s.hold = 1
	check(s.busy(), "walk held: steps come")
	steps(s, 10)
	check(is_equal_approx(s.hero.pos.x, x + 30.0) and s.hero.face == 1, "10 steps right: 30 px", str(s.hero.pos.x - x))
	s.hold = -1
	steps(s, 200)
	check(s.hero.pos.x > 8.0 and s.hero.pos.x < 16.0, "the left wall stops him", str(s.hero.pos.x))
	s.hold = 0
	var y := s.hero.pos.y
	check(s.jump(), "jumps")
	var top := y
	var up := 0
	for i in 40:
		s.step()
		top = minf(top, s.hero.pos.y)
		if s.hero.air:
			up += 1
	check(y - top > 23.0 and y - top < 28.0 and not s.hero.air and is_equal_approx(s.hero.pos.y, y), "up about 25 px and back down", str(y - top))
	check(up <= 15, "in the air about 13 steps", str(up))
	# onto the step up to the archer (a ledge 2 squares high), from beside it
	s.hero.pos = Vector2(69 * 8, y)
	var path: Array = s.jump_path(Vector2(73 * 8, y - 20))
	check(absf((path[-1] as Vector2).y - 22 * 8) < 0.5, "the jump's path ends on the step", str(path[-1]))
	s.jump(Vector2(73 * 8, y - 20))
	s.hold = -1  # (no steering in the air)
	steps(s, 8)
	s.hold = 0
	steps(s, 20)
	check(is_equal_approx(s.hero.pos.y, 22 * 8), "jumped up onto the step", str(s.hero.pos))
	# stairs: walked up onto the raised ground, and down off the low rise
	s.hero.pos = Vector2(88 * 8, 24 * 8)
	s.hero.air = false
	s.hold = 1
	steps(s, 40)
	s.hold = 0
	check(s.hero.pos.x > 97 * 8 and is_equal_approx(s.hero.pos.y, 20 * 8) and not s.hero.air, "walks up the stairs", str(s.hero.pos))
	s.hero.pos = Vector2(38 * 8, 22 * 8)
	s.hold = 1
	steps(s, 20)
	s.hold = 0
	check(s.hero.pos.x > 44 * 8 and is_equal_approx(s.hero.pos.y, 24 * 8) and not s.hero.air, "walks down the stairs", str(s.hero.pos))
	# a ledge: land on it from below, then drop through
	var l := Vector2(66 * 8, 20 * 8)
	s.hero.pos = l + Vector2(0, 32)
	s.hero.air = false
	s.jump()
	steps(s, 30)
	check(not s.hero.air and s.hero.pos.y > l.y + 1, "too far below: he doesn't reach the archer's ledge", str(s.hero.pos))
	s.hero.pos = l + Vector2(0, -6)
	s.hero.air = true
	steps(s, 10)
	check(is_equal_approx(s.hero.pos.y, l.y), "lands on a ledge", str(s.hero.pos))
	check(s.drop_down(), "drops")
	steps(s, 20)
	check(s.hero.pos.y > l.y + 20, "through the ledge", str(s.hero.pos))
	var st: float = s.hero.st
	x = s.hero.pos.x
	check(s.dash(-1), "dashes")
	steps(s, Shadow.HERO.dash.steps)
	check(s.hero.pos.x < x - 20 and s.hero.st < st, "dashed left, stamina spent", str(s.hero.pos.x - x))


func _swings() -> void:
	var s := game([["soldier", 14.0]])
	var f = s.foes[0]
	var b: Array = s.blade(s.hero, {"h": Vector2(7, 0), "e": 0.0}, s.hero.pos, 1)
	check(absf((b[1] as Vector2).distance_to(b[0]) - 15.6) < 0.5, "the blade is the puppet's: hand to tip 15.6 px")
	check(s.attack(f.mid()), "ATTACK at him")
	var a: float = s.hero.cur.aim
	check(absf(a) < 30.0, "aimed about level", str(a))
	var hand := s.hand.size()
	steps(s, 12)
	check(f.hp < f.most, "the swing hits him", str(f.hp))
	check(s.hand.size() == hand + 1, "an ATTACK that hits draws a card")
	var s2 := game([["soldier", -14.0]])
	s2.foes[0].cur = {"k": "wait", "s": 0, "n": 99}
	s2.attack(s2.foes[0].mid())
	check(s2.hero.face == -1, "a point behind turns him")
	steps(s2, 13)
	check(s2.foes[0].hp < s2.foes[0].most, "and hits what's behind")
	var s3 := game([["soldier", 14.0]])
	s3.attack(s3.hero.pos + Vector2(10, -80))
	steps(s3, 12)
	check(s3.hero.cur.is_empty(), "swing over")
	var s4 := game([["soldier", 40.0]])
	s4.foes[0].aware = false
	s4.attack(s4.foes[0].mid())
	steps(s4, 12)
	check(s4.foes[0].hp == s4.foes[0].most, "out of reach: missed")
	var s5 := game()
	s5.attack(s5.hero.pos + Vector2(40, -17))
	check(s5.hero.cur.m == "sword swipe", "ATTACK: the sword's swipe")
	while not s5.hero.cur.is_empty():
		s5.step()
	s5.attack(s5.hero.pos + Vector2(40, -17))
	check(s5.hero.cur.m == "sword stab", "straight after: the stab")
	while not s5.hero.cur.is_empty():
		s5.step()
	s5.step()
	s5.step()
	s5.attack(s5.hero.pos + Vector2(40, -17))
	check(s5.hero.cur.m == "sword swipe", "after a pause: the swipe again")


func _foes() -> void:
	var s := game([["soldier", 60.0]])
	var f = s.foes[0]
	s.hold = 0
	var got := false
	for i in 80:
		s.step()
		if s.hero.hp < s.hero.most:
			got = true
			break
	check(f.aware and got, "a soldier sees him, comes and cuts him")
	# dashing through a soldier's swing
	var r := game([["soldier", 16.0]])
	var g = r.foes[0]
	g.aware = true
	r.step()
	check(g.cur.get("k", "") == "swing", "it winds up")
	while int(g.cur.s) < int(g.cur.wind) - 1:
		r.step()
	r.dash(1)
	steps(r, 4)
	check(r.hero.hp == r.hero.most, "dashed through the swing: unhurt")
	check(r.hero.pos.x > g.pos.x, "and out the other side")
	# the knight can be dashed through too
	var k := game([["boss", 30.0]])
	k.foes[0].aware = false
	k.foes[0].cur = {"k": "wait", "s": 0, "n": 99}
	k.dash(1)
	steps(k, 8)
	check(k.hero.pos.x > k.foes[0].pos.x, "dashed through the knight")
	# the archer
	var a := game([["archer", 120.0]])
	var hit := false
	for i in 60:
		a.step()
		if a.hero.hp < a.hero.most:
			hit = true
			break
	check(hit, "the archer's arrow hits him")
	var g2 := game([["soldier", 16.0]])
	g2.foes[0].aware = true
	g2.guard = true
	for i in 16:
		g2.step()
		if g2.hero.hp < g2.hero.most:
			break  # (the first blow)
	check(g2.hero.hp > g2.hero.most - Shadow.FOES.soldier.dmg, "GUARD takes the edge off", str(g2.hero.hp))


func _cards() -> void:
	var s := game([["soldier", 20.0]])
	s.hand = ["greatsword", "shield", "fire", "heavy", "bow"]
	check(s.play(0) and s.weapon == "greatsword", "GREATSWORD in hand")
	calm(s, 3)
	for i in 5:
		s.foes[0].hp = 999
		s.attack(s.foes[0].mid())
		calm(s, 16)
	check(s.weapon == "sword", "5 swings, then the sword's back")
	check(s.play(0) and s.blocks == 5, "SHIELD up")
	calm(s, 3)
	s.guard = true
	var hp: float = s.hero.hp
	s._hurt_hero(s.foes[0], 30.0)
	check(s.hero.hp == hp and s.blocks == 4, "the shield stops a blow")
	check(s.play(0) and s.flame == "fire", "FIRE in the off hand")
	calm(s, 4)
	check(s.loose("fire", s.foes[0].mid()), "thrown")
	var burned := false
	for i in 30:
		s.step()
		if s.foes[0].status.has("burn"):
			burned = true
	check(burned and s.flame == "", "it burns him")
	check(s.use_aimed(0, s.foes[0].mid()) and s.hero.cur.heavy, "HEAVY swings")
	calm(s, 20)
	check(s.used[-1] == "heavy", "the card's used")
	check(s.play(0) and s.weapon == "bow" and s.swings == 3, "BOW in hand, 3 arrows")
	calm(s, 3)
	var drawn := 0
	for i in 3:
		if s.attack(s.foes[0].mid()) and s.hero.cur.k == "draw":
			drawn += 1
		calm(s, 3 if i == 0 else Shadow.BOW_DRAW + 4)
		check(s.hero.cur.get("k", "") == "draw", "held: still drawn")
		s.let_go()
		calm(s, 4)
	check(drawn == 3 and s.weapon == "sword", "ATTACK shoots: 3 arrows, then the sword's back", "%d %s" % [drawn, s.weapon])
	var weak: float = Shadow.SHOTS.arrow.dmg * Shadow.BOW_LEAST
	var t := game([])
	t.hand = ["bow"]
	t.play(0)
	calm(t, 3)
	t.attack(t.hero.pos + Vector2(100, -10))
	t.let_go()
	calm(t, 1)
	var quick: float = t.shots[0].dmg if not t.shots.is_empty() else -1.0
	var qv: float = (t.shots[0].vel as Vector2).length() if not t.shots.is_empty() else 0.0
	calm(t, 6)
	t.shots.clear()
	t.attack(t.hero.pos + Vector2(100, -10))
	calm(t, Shadow.BOW_DRAW + 2)
	t.let_go()
	calm(t, 1)
	var full: float = t.shots[0].dmg if not t.shots.is_empty() else -1.0
	var fv: float = (t.shots[0].vel as Vector2).length() if not t.shots.is_empty() else 0.0
	check(quick > 0.0 and quick < weak * 1.5 and is_equal_approx(full, Shadow.SHOTS.arrow.dmg), "held longer, more damage", "%s %s" % [quick, full])
	check(qv > 0.0 and fv > qv * 1.5, "held longer, faster", "%s %s" % [qv, fv])
	# ducking: lower, the blade from lower, stands up to walk
	var d := game([])
	var h0: float = d.hero.box().size.y
	var sh0: Vector2 = d.shoulder(d.hero)
	d.toggle_duck()
	check(d.duck and d.hero.box().size.y < h0 and d.shoulder(d.hero).y > sh0.y, "ducked: lower", str(d.hero.box()))
	d.hold = 1
	d.step()
	d.hold = 0
	check(not d.duck and d.hero.box().size.y == h0, "walking stands him up")
	# an arrow loosed at him standing flies over him ducked
	var a := Shadow.new(1)
	var ar = null
	for f in a.foes:
		if f.kind == "archer":
			ar = f
	a.foes = [ar]
	a.hero.pos = Vector2(66 * 8, 24 * 8)
	a.hero.was = a.hero.pos
	ar.pos = a.hero.pos + Vector2(100, 0)
	ar.was = ar.pos
	ar.face = -1
	ar.aware = true
	var over := false
	for i in 40:
		a.step()
		if String(ar.cur.get("k", "")) == "draw" and int(ar.cur.s) >= 3:
			a.set_duck(true)
		for sh in a.shots:
			if sh.pos.x < a.hero.pos.x - 6.0:
				over = true
		if over or a.hero.hp < a.hero.most:
			break
	check(over and a.hero.hp == a.hero.most, "ducked: the arrow goes over")


func _rest() -> void:
	var s := game([["soldier", 16.0]])
	s.hero.hp = 1
	s.foes[0].aware = true
	for i in 40:
		s.step()
	check(not s.hero.alive() and s.dead_at > 0, "he dies")
	check(not s.busy(), "and the world stops")
	s.rest()
	check(s.hero.alive() and s.hero.hp == s.hero.most and s.foes.size() == 5 and s.flasks == Shadow.HERO.flasks, "rest: healed, flasks back, enemies back")


func _screen() -> void:
	var g = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	g.keep = false
	await frames(3)
	check(g.mode == "menu", "the menu")
	g.play()
	await frames(3)
	check(g.mode == "game" and g.sim != null, "PLAY")
	var sq: Rect2 = g.command_rect(0)
	check(g.symbols and is_equal_approx(sq.size.x, sq.size.y), "symbol buttons: square", str(sq))
	g.symbols = false
	await frames(2)
	var wr: Rect2 = g.command_rect(0)
	check(wr.size.x > wr.size.y * 2.0 and g.command_rect(1).position.y > wr.position.y, "word buttons: a list", str(wr))
	g.symbols = true
	var x: float = g.sim.hero.pos.x
	var f: Array = g.fit()
	var t := InputEventScreenTouch.new()
	t.position = f[0] + (g.sim.hero.pos + Vector2(30, -4) - g.view.cam) * float(f[1])
	t.pressed = true
	t.index = 0
	g._unhandled_input(t)
	await create_timer(1.0).timeout
	check(g.sim.hero.pos.x > x + 20.0, "MOVE: a click on the picture walks him there", str(g.sim.hero.pos.x - x))
	g._pick("attack")
	var a := InputEventScreenTouch.new()
	a.position = f[0] + (g.sim.hero.pos + Vector2(30, -12) - g.view.cam) * float(f[1])
	a.pressed = true
	a.index = 1
	g._unhandled_input(a)
	await frames(1)
	check(g.sim.hero.cur.get("k", "") == "swing", "ATTACK picked: a click attacks")
	g.settings = true
	await frames(2)
	g.quit_game()
	await frames(2)
	check(g.mode == "menu", "back to the menu")
