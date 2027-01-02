extends SceneTree
## A GIF of SHADOW as it plays: the real game (shaders, light, grain) at 3x,
## one picture per half step, cropped round the hero, the controls hidden.
##   godot --path . --resolution 1152x648 --script res://tools/previews/gif.gd -- <scene> <out folder>
##   python tools/previews/gif.py <out folder> <name>.gif
## Not headless (it needs the screen drawn). Scenes are below; add one by
## writing a func _scene_<name>() that sets things up and calls run()/pic().

const CROP := Vector2(480, 300)  # px of the 1152x648 window, round the hero
const LIFT := 40.0  # px the crop sits above his feet

var g
var s
var out := ""
var n := 0
var cut := true  # crop round the hero (false: the whole screen, controls on)


func _initialize() -> void:
	_go.call_deferred()


## One picture of the screen as it stands.
func pic() -> void:
	var hold: int = s.hold
	var t: float = g.view.t
	g._process(0.0)  # (lays out the screen; it'd also take the walk from the keys, and the time between steps)
	s.hold = hold
	g.view.t = t
	for i in 2:
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	if cut:
		var k: float = g.screen.size.x / float(g.view.w)
		var p: Vector2 = g.screen.position + (g.view.drawn_at(s.hero) - g.view.cam) * k - Vector2(0, LIFT)
		var r := Rect2i(Vector2i((p - CROP / 2.0).round()), Vector2i(CROP))
		r.position = r.position.clamp(Vector2i.ZERO, img.get_size() - r.size)
		img = img.get_region(r)
	img.save_png("%s/%03d.png" % [out, n])
	n += 1


## Steps, two pictures each (half way and the step's end).
func run(steps: int) -> void:
	for i in steps:
		s.step()
		g._see()
		for t in [0.5, 1.0]:
			g.view.t = t
			g.view.aim_camera()
			await pic()


## Just one foe, of a kind, px ahead of him, facing him.
func foe(kind: String, ahead: float) -> void:
	for f in s.foes.duplicate():
		if f.kind == kind:
			f.pos = s.hero.pos + Vector2(ahead, 0)
			f.was = f.pos
			f.face = -1
			f.aware = true
			s.foes = [f]
			return


func _go() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	out = a[1]
	DirAccess.make_dir_recursive_absolute(out)
	seed(2)
	g = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	g.keep = false
	await process_frame
	g.play()
	g.set_process(false)
	g.ui.visible = false
	s = g.sim
	await call("_scene_" + a[0])
	quit()


# ── Scenes ───────────────────────────────────────────────────────────────────

## Stands, then a light swing aimed level, then one aimed up.
func _scene_swing() -> void:
	await run(4)
	s.attack(s.hero.pos + Vector2(40, -12), false)
	await run(12)
	s.attack(s.hero.pos + Vector2(30, -40), false)
	await run(12)


## A soldier walks up and cuts; he waits it out, then swings back.
func _scene_soldier() -> void:
	s.hero.pos = Vector2(41 * 8, 24 * 8)
	s.hero.was = s.hero.pos
	foe("soldier", 40)
	for i in 30:
		s.wait()
		await run(1)
		if s.foes[0].cur.get("k", "") == "swing" and int(s.foes[0].cur.s) > 8:
			break
	s.attack(s.foes[0].mid(), false)
	await run(12)


## Taps of walk (one step each), a held walk, a jump.
func _scene_move() -> void:
	for i in 3:
		s.hold = 1
		await run(1)
		s.hold = 0
		await pic()
		await pic()
	s.hold = 1
	await run(8)
	s.jump()
	await run(14)
	s.hold = 0
	await run(4)


## A standing jump, then walking up onto the step with one.
func _scene_jump() -> void:
	s.hero.pos = Vector2(26 * 8, 24 * 8)
	s.hero.was = s.hero.pos
	s.foes.clear()
	await run(3)
	s.jump()
	await run(15)
	s.hold = 1
	await run(14)
	s.jump()
	await run(12)
	s.hold = 0
	await run(5)


## A long held run, for the stride.
func _scene_run() -> void:
	s.foes.clear()
	s.hold = 1
	await run(24)
	s.hold = 0
	await run(4)


## A soldier comes on: a dash back away from it, then one forward past it.
func _scene_dash() -> void:
	s.hero.pos = Vector2(48 * 8, 24 * 8)
	s.hero.was = s.hero.pos
	s.hero.face = 1
	foe("soldier", 44)
	await run(3)
	s.dash(-1)
	await run(10)
	s.dash(1)
	await run(10)


## Mock: the hero as a skeleton, swinging, then dashing.
func _scene_skel_attack() -> void:
	s.hero.rig = "res://art/skeleton.rig.json"
	await _scene_swing()


func _scene_skel_dash() -> void:
	s.hero.rig = "res://art/skeleton.rig.json"
	await _scene_dash()


## Pictures with no steps (what plays in real time: summoning, burning).
func linger(n: int) -> void:
	for i in n:
		await pic()


func _fx_start() -> void:
	s.hero.pos = Vector2(64 * 8, 24 * 8)
	s.hero.was = s.hero.pos
	s.hero.face = 1
	foe("soldier", 40)
	s.foes[0].aware = false
	await run(2)


## FIRE summoned into the off hand, thrown at a soldier, who burns.
func _scene_fx_fire() -> void:
	await _fx_start()
	s.hand = ["fire"]
	s.play(0)
	await run(3)
	await linger(8)
	s.loose("fire", s.foes[0].mid() + Vector2(0, -6))
	await run(14)
	await linger(20)
	await run(8)


## POISON summoned, put on the blade, a soldier cut and poisoned.
func _scene_fx_poison() -> void:
	await _fx_start()
	s.hand = ["poison"]
	s.play(0)
	await run(3)
	await linger(8)
	s.coat_blade()
	await run(2)
	await linger(10)
	s.foes[0].pos.x = s.hero.pos.x + 18
	s.foes[0].was = s.foes[0].pos
	s.attack(s.foes[0].mid(), false)
	await run(12)
	await linger(20)
	await run(6)


## BOW summoned: three arrows at a soldier, held longer each time, then the sword's back.
func _scene_fx_bow() -> void:
	await _fx_start()
	s.foes[0].pos.x += 30
	s.foes[0].was = s.foes[0].pos
	s.hand = ["bow"]
	s.play(0)
	await run(2)
	await linger(10)
	for held in [2, 7, 18]:  # let go quickly, half drawn, fully drawn and held
		s.foes[0].hp = 999
		s.attack(s.foes[0].mid() + Vector2(0, -4))
		for i in held:
			s.foes[0].cur = {"k": "wait", "s": 0, "n": 9999}  # (he stands and takes it)
			await run(1)
		s.let_go()
		for i in 8:
			s.foes[0].cur = {"k": "wait", "s": 0, "n": 9999}
			await run(1)
	await run(4)


## An archer on the same floor: he ducks as it draws, the arrow goes over; stands, swings.
func _scene_duck() -> void:
	s.hero.pos = Vector2(66 * 8, 24 * 8)
	s.hero.was = s.hero.pos
	s.hero.face = 1
	var ar = null
	for f in s.foes:
		if f.kind == "archer":
			ar = f
	s.foes = [ar]
	ar.pos = s.hero.pos + Vector2(90, 0)
	ar.was = ar.pos
	ar.face = -1
	ar.aware = true
	var ducked := false
	for i in 34:
		if not ducked and String(ar.cur.get("k", "")) == "draw" and int(ar.cur.s) >= 4:
			s.toggle_duck()
			ducked = true
		await run(1)
	s.toggle_duck()
	await run(6)


## The map: a picture at the low rise, the archer's ledges, the stairs up, the stairs into the arena.
func _scene_tour() -> void:
	for at in [Vector2(38, 22), Vector2(70, 24), Vector2(91, 24), Vector2(104, 20)]:
		s.hero.pos = at * 8.0
		s.hero.was = s.hero.pos
		s.hero.air = false
		await run(1)


## He walks up the stairs onto the raised ground and down into the arena.
func _scene_stairs() -> void:
	s.foes = []
	s.hero.pos = Vector2(86 * 8, 24 * 8)
	s.hero.was = s.hero.pos
	s.hold = 1
	await run(70)
	s.hold = 0
	await run(3)


## Weapons from cards: the greatsword, the spear, the shield.
func _scene_fx_weapons() -> void:
	await _fx_start()
	s.foes[0].pos.x += 200
	s.foes[0].was = s.foes[0].pos
	s.hand = ["greatsword", "spear", "shield"]
	for i in 3:
		s.play(0)
		await run(2)
		await linger(14)


## A shield held up, a soldier's blows blocked, then lowered.
func _scene_block() -> void:
	s.hero.pos = Vector2(41 * 8, 24 * 8)
	s.hero.was = s.hero.pos
	s.blocks = 5
	await run(2)
	s.toggle_guard()
	for i in 6:
		await pic()
	foe("soldier", 30)
	for i in 60:
		s.wait()
		await run(1)
		if s.blocks <= 3:
			break
	await run(4)
	s.toggle_guard()
	for i in 6:
		await pic()


## The whole screen: JUMP aimed (its arc) and done, ATTACK aimed and done,
## MOVE aimed and walked.
func _scene_ui() -> void:
	cut = false
	g.ui.visible = true
	g.told_t = 0.0
	s.hero.pos = Vector2(26 * 8, 24 * 8)
	s.hero.was = s.hero.pos
	s.foes.clear()
	g._pick("jump")
	for x in [8, 20, 32, 44]:
		g.aim = s.hero.pos + Vector2(x, -20)
		for i in 3:
			await pic()
	var at: Vector2 = g.aim
	g._do(at)
	g.aim = Vector2.INF
	await run(14)
	g._pick("attack")
	for y in [-30, -14, 0]:
		g.aim = s.hero.pos + Vector2(30, y)
		for i in 3:
			await pic()
	s.attack(g.aim)
	g.aim = Vector2.INF
	await run(12)
	g._pick("move")
	g.aim = s.hero.pos + Vector2(36, 0)
	for i in 4:
		await pic()
	g.aim = Vector2.INF
	s.hold = 1
	await run(12)
	s.hold = 0
	await run(3)
