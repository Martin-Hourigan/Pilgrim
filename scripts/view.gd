extends Node2D
## The walk as a picture: small pixels, everyone on their tile, looking one of
## four ways. Reads the sim and what just happened; changes nothing in it.

const Sim = preload("res://scripts/sim.gd")
const Art = preload("res://scripts/art.gd")
const T := 16

var sim = null  # (the walk shown)
var part := 0.0  # how far into the tick we are, 0-1
var view := Vector2(216, 400)  # the picture's size
var lean := Vector2.ZERO  # how far off centre the hero is kept (the HUD's in the way)
var resting := true  # sat at the fire
var cam := Vector2.ZERO
var shake := 0.0
var time := 0.0
var bits: Array = []  # sparks and such: {pos, vel, t, color, fall}
var slashes: Array = []  # {tiles, t, color, dir}
var words: Array = []  # numbers floating up: {pos, text, t, color}
var flash := {}  # who -> seconds left white
var bodies: Array = []  # the fallen: {who, pos, t}
var lit := 0.0  # the far fire catching
var bolts: Array = []  # {a, b, t}: lightning, jagged afresh each frame
var balls: Array = []  # {a, b, t, len, el}: a spell on its way
var rings: Array = []  # {pos, r, t, len, color}: a blast or a wave going out
var looks: Dictionary
var ground: ImageTexture
var dark: ColorRect
var flask: Texture2D
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	looks = Art.make()
	flask = Art.icons().flask
	dark = ColorRect.new()
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/dark.gdshader")
	dark.material = m
	add_child(dark)


func start(s) -> void:
	sim = s
	ground = ImageTexture.create_from_image(Art.ground(s.level.map, s.level.hall))
	for a in [bits, slashes, words, bodies, bolts, balls, rings]:
		a.clear()
	flash.clear()
	lit = 0.0
	cam = _want()


func at(a) -> Vector2:  # (the middle of them, in pixels)
	var p := Vector2(a.pos)
	if a.state in ["walk", "roll", "shoved"]:
		p = Vector2(a.from).lerp(p, clampf(1.0 - (a.t - part) / float(a.len), 0.0, 1.0))
	return (p + Vector2.ONE * a.size * 0.5) * T


func _want() -> Vector2:
	return at(sim.hero) - view * 0.5 - lean


func advance(dt: float) -> void:
	time += dt
	cam = cam.lerp(_want(), 1.0 - exp(-7.0 * dt))
	shake = maxf(0.0, shake - dt * 14.0)
	for b in bits:
		b.t -= dt
		b.pos += b.vel * dt
		b.vel.y += b.fall * dt
	for a in [slashes, bolts, balls, rings]:
		for s in a:
			s.t -= dt
	for w in words:
		w.t -= dt
		w.pos.y -= 18.0 * dt
	for b in bodies:
		b.t += dt
	for k in flash.keys():
		flash[k] -= dt
		if flash[k] <= 0.0:
			flash.erase(k)
	bits = bits.filter(func(b): return b.t > 0.0)
	slashes = slashes.filter(func(b): return b.t > 0.0)
	bolts = bolts.filter(func(b): return b.t > 0.0)
	rings = rings.filter(func(b): return b.t > 0.0)
	for b in balls:
		if b.t <= 0.0:
			_burst(b.b, b.r, b.el)
	balls = balls.filter(func(b): return b.t > 0.0)
	words = words.filter(func(b): return b.t > 0.0)
	for f in [sim.level.from, sim.level.to]:  # embers
		if (f == sim.level.from or lit > 0.0) and rng.randf() < dt * 9.0:
			_bit(_mid(f) + Vector2(rng.randf_range(-3, 3), -4), Vector2(rng.randf_range(-5, 5), rng.randf_range(-26, -14)), 0.9, Color("ffb04a"), 0.0)
	for f in sim.foes:
		if f.state != "dead" and f.awake:
			var w: float = 4.0 * f.size
			if f.burn > 0 and rng.randf() < dt * 22.0:
				_bit(at(f) + Vector2(rng.randf_range(-w, w), rng.randf_range(-w, w)), Vector2(0, rng.randf_range(-34, -16)), 0.5, Art.EL.fire[rng.randi() % 2], 0.0)
			if f.wet > 0 and rng.randf() < dt * 9.0:
				_bit(at(f) + Vector2(rng.randf_range(-w, w), 0), Vector2(0, 20), 0.3, Art.EL.water[1], 60.0)
	var h := at(sim.hero)
	if not resting:
		for on in [sim.weapon, sim.dodge, sim.shield, sim.spell]:  # (whatever's loaded sheds a little of it)
			if on.el != "" and rng.randf() < dt * 7.0:
				_bit(h + Vector2(rng.randf_range(-6, 6), rng.randf_range(-5, 6)), Vector2(rng.randf_range(-4, 4), -14), 0.45, Art.EL[on.el][rng.randi() % 2], 0.0)
	if sim.over == "win":
		lit = minf(1.0, lit + dt * 0.8)
	queue_redraw()


func _bit(pos: Vector2, vel: Vector2, t: float, color: Color, fall := 120.0) -> void:
	if bits.size() < 160:
		bits.append({"pos": pos, "vel": vel, "t": t, "color": color, "fall": fall})


func _spray(pos: Vector2, n: int, color: Color, speed := 50.0) -> void:
	for i in n:
		_bit(pos, Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.3, 1.0) * speed, rng.randf_range(0.2, 0.5), color)


func _mid(p: Vector2i) -> Vector2:
	return (Vector2(p) + Vector2(0.5, 0.5)) * T


func _burst(p: Vector2, r: int, el: String) -> void:
	_spray(p, 16 + r * 10, Art.EL[el][0], 70.0 + r * 25.0)
	_spray(p, 8, Art.EL[el][1], 50.0)
	if r > 0:
		rings.append({"pos": p, "r": (r + 0.5) * T, "t": 0.28, "len": 0.28, "color": Art.EL[el][1]})


## Something that just happened, to show.
func saw(e: Dictionary) -> void:
	var p := _mid(e.get("pos", Vector2i.ZERO))
	match e.what:
		"swing":
			slashes.append({"tiles": e.tiles, "t": 0.14, "len": 0.14, "dir": e.who.dir, "mine": e.who == sim.hero, "el": e.el, "bow": e.who.blow.get("bow", false) or e.who.blow.get("arrow", false)})
			if e.who.size > 1:
				shake = 3.0
				for q in e.tiles:
					_spray(_mid(q), 3, Color("8a8577"), 40.0)
		"cut":
			flash[e.who] = 0.08
			var q := at(e.who)
			_spray(q, 5, Color("c9423c") if e.el == "" else Art.EL[e.el][1])
			words.append({"pos": q + Vector2(rng.randf_range(-4, 4), -12 * e.who.size), "text": str(e.dmg), "t": 0.6, "color": Color("ffe9b8") if e.el == "" else Art.EL[e.el][1]})
		"hurt":
			flash[sim.hero] = 0.12
			shake = 4.0
			_spray(p, 9, Color("e0483c"), 70.0)
			words.append({"pos": p + Vector2(0, -12), "text": str(e.dmg), "t": 0.8, "color": Color("ff6a55")})
		"block", "break":
			_spray(p + Vector2(e.dir) * 7.0, 14 if e.what == "break" else 7, Color("ffe08a"), 80.0)
			shake = maxf(shake, 2.5 if e.what == "break" else 1.0)
		"die":
			bodies.append({"who": e.who.kind, "pos": at(e.who), "size": e.who.size, "t": 0.0})
			_spray(at(e.who), 14 * e.who.size, Color("b9b2c9"), 55.0)
			if e.who.size > 1:
				shake = 7.0
		"heal":
			for i in 12:
				_bit(p + Vector2(rng.randf_range(-6, 6), rng.randf_range(-4, 6)), Vector2(0, rng.randf_range(-40, -15)), 0.7, Color("ffcf5c"), 0.0)
		"flask":
			_spray(p, 14, Color("ffcf5c"))
		"bolt":
			var a: Vector2 = at(e.from) if e.from != null else at(e.who) + Vector2(0, -60)
			bolts.append({"a": a, "b": at(e.who), "t": 0.2})
		"strike":
			shake = maxf(shake, 1.5)
		"ball":
			balls.append({"a": at(sim.hero), "b": at(e.who), "t": 0.12, "len": 0.12, "el": e.el, "r": e.r})
		"blast":
			_burst(p, e.r, "explosion")
			shake = maxf(shake, 3.0 + e.r)
		"wave":
			rings.append({"pos": p, "r": (e.r + 0.5) * T, "t": 0.4, "len": 0.4, "color": Art.EL.water[1]})
			_spray(p, 10 + e.r * 8, Art.EL.water[0], 40.0 + e.r * 30.0)
		"splash":
			_spray(at(e.who), 6, Art.EL.water[1])
		"freeze":
			_spray(at(e.who), 8, Art.EL.ice[1])
		"played":
			if e.slot != "spell":
				var c: Color = Art.EL[e.id.trim_suffix("2")][1] if Art.EL.has(e.id.trim_suffix("2")) else (Color("c0935f") if e.id in ["wood", "bow"] else Color("dbe3ea"))
				rings.append({"pos": at(sim.hero), "r": 14.0, "t": 0.25, "len": 0.25, "color": c})
				_spray(at(sim.hero), 10, c, 45.0)
		"worn":
			if e.broke:
				_spray(p, 14, Color("c0935f"), 75.0)
				_spray(p, 10, Color("8d98ab"), 75.0)
		"wake":
			words.append({"pos": at(e.who) + Vector2(0, -12 * e.who.size), "text": "!", "t": 0.5, "color": Color("ff8a4a")})


# ── Drawing ──────────────────────────────────────────────────────────────────

func _draw() -> void:
	var jolt := Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * shake
	var o := (-cam + jolt).round()
	draw_set_transform(o)
	draw_texture(ground, Vector2.ZERO)
	for q in sim.level.flasks:
		draw_texture(flask, _mid(q) + Vector2(-6, -7 + roundf(sin(time * 2.5))))
	for q in sim.lays:
		_lay(q, sim.lays[q])
	for x in sim.fuses:
		draw_rect(Rect2(_mid(x.at) - Vector2(3, 3), Vector2(6, 6)), Color("ffe08a") if fmod(time, 0.1) < 0.05 else Color("c43a2a"))
	for b in bodies:
		_body(b)
	for f in sim.foes:
		if f.state == "wind":
			_warn(f)
	_fire(_mid(sim.level.from), 1.0)
	_fire(_mid(sim.level.to), lit)
	var all := []
	if not resting:
		all.append(sim.hero)
		for f in sim.foes:
			if f.state != "dead" and absf(at(f).y - at(sim.hero).y) < view.y:
				all.append(f)
		all.sort_custom(func(a, b): return at(a).y + a.size * 8 < at(b).y + b.size * 8)
		for a in all:
			_one(a)
	else:
		_sat(_mid(sim.level.hero))
	for s in slashes:
		_slash(s)
	for b in balls:
		var m: Vector2 = (b.b as Vector2).lerp(b.a, b.t / b.len).round()
		draw_rect(Rect2(m - Vector2(4, 4), Vector2(8, 8)), Art.EL[b.el][0])
		draw_rect(Rect2(m - Vector2(2, 2), Vector2(5, 5)), Art.EL[b.el][1])
	for g in rings:
		var k: float = 1.0 - g.t / g.len
		var c: Color = g.color
		c.a = 1.0 - k * 0.7
		var n := int(g.r * 1.6)
		for i in n:
			draw_rect(Rect2((g.pos + Vector2.from_angle(TAU * i / n) * g.r * sqrt(k)).round(), Vector2.ONE * (2 if k < 0.6 else 1)), c)
	for b in bolts:
		_bolt(b)
	if sim.storm > 0 and not resting:
		_cloud(at(sim.hero))
	for b in bits:
		draw_rect(Rect2((b.pos as Vector2).floor(), Vector2.ONE * (2 if b.t > 0.25 else 1)), b.color)
	_light(o)


func _light(o: Vector2) -> void:
	var l: Array = []
	var flick := sin(time * 9.0) * 2.0 + sin(time * 23.0) * 1.5
	var s := _mid(sim.level.from) + o
	l.append(Vector3(s.x, s.y, 100 + flick))
	if lit > 0.0:
		var e := _mid(sim.level.to) + o
		l.append(Vector3(e.x, e.y, 1.0 + lit * 150 + flick))
	if not resting:
		var h := at(sim.hero) + o
		l.append(Vector3(h.x, h.y, 128))
		for f in sim.fighting():
			if l.size() < 8:
				var p := at(f) + o
				l.append(Vector3(p.x, p.y, 34 * f.size))
	while l.size() < 8:
		l.append(Vector3(0, 0, 1))
	dark.size = view
	var m: ShaderMaterial = dark.material
	m.set_shader_parameter("size", view)
	m.set_shader_parameter("count", 8)
	m.set_shader_parameter("lights", PackedVector3Array(l))


## Where a blow's about to land, filling as it comes.
func _warn(f) -> void:
	var k := clampf(1.0 - (f.t - part) / float(f.len), 0.0, 1.0)
	for q in f.tiles:
		var r := Rect2(Vector2(q) * T + Vector2.ONE, Vector2.ONE * (T - 2))
		draw_rect(r, Color(0.85, 0.2, 0.15, 0.16))
		var h := roundf((T - 2) * k)
		draw_rect(Rect2(r.position + Vector2(0, T - 2 - h), Vector2(T - 2, h)), Color(0.95, 0.3, 0.18, 0.3 + 0.25 * k))
		for c in [Vector2(0, 0), Vector2(T - 5, 0), Vector2(0, T - 3), Vector2(T - 5, T - 3)]:
			draw_rect(Rect2(r.position + c, Vector2(3, 1)), Color("ff6a45"))


func _slash(s: Dictionary) -> void:
	var k: float = s.t / s.len
	var c := Color("ff9a6a")
	if s.mine:
		c = Color("fff6df") if s.el == "" else Art.EL[s.el][1]
	c.a = 0.35 + 0.6 * k
	var d := Vector2(s.dir)
	var across := Vector2(absf(d.y), absf(d.x))
	if s.bow:  # (an arrow's streak)
		if not s.tiles.is_empty():
			_line(_mid(s.tiles[0]), _mid(s.tiles[-1]), c, 1)
		return
	for q in s.tiles:
		var m := _mid(q)
		for i in range(-7, 8, 2):  # a bowed line across the tile
			var bow := (1.0 - pow(i / 7.0, 2.0)) * 6.0
			var p := (m + across * i + d * (bow - 1.0 - 4.0 * k)).floor()
			draw_rect(Rect2(p - Vector2.ONE, Vector2(2, 2) + Vector2.ONE * roundf(k * 1.4)), c)


func _fire(p: Vector2, on: float) -> void:
	for a in [[-7, 3, 5, 3], [3, 4, 5, 2], [-4, 5, 9, 2], [-2, 2, 6, 3]]:
		draw_rect(Rect2(p + Vector2(a[0], a[1]), Vector2(a[2], a[3])), Color("2c2630") if a[0] < 0 else Color("4b4450"))
	if on <= 0.0:
		_line(p + Vector2(0, 3), p + Vector2(1, -10), Color("8d94a6"), 1)
		draw_rect(Rect2(p + Vector2(-1, -8), Vector2(5, 1)), Color("8d94a6"))
		return
	for i in 5:
		var h := (9.0 - absf(i - 2) * 3.0 + sin(time * 11.0 + i * 1.9) * 2.0) * on
		var x := -5 + i * 2
		draw_rect(Rect2(p + Vector2(x, 3 - roundf(h)), Vector2(2, roundf(h))), Color("e0622a"))
		draw_rect(Rect2(p + Vector2(x, 3 - roundf(h * 0.55)), Vector2(2, roundf(h * 0.55))), Color("ffc44f"))
	_line(p + Vector2(0, 3), p + Vector2(1, -11), Color("c9ced8"), 1)
	draw_rect(Rect2(p + Vector2(-1, -9), Vector2(5, 1)), Color("c9ced8"))


func _lay(q: Vector2i, l: Dictionary) -> void:
	var o := Vector2(q) * T
	var c: Array = Art.EL[l.el]
	if l.el == "fire":
		for i in 4:
			var h := roundf(5.0 + sin(time * 12.0 + i * 2.3 + q.x) * 2.5) * minf(1.0, l.t / 20.0)
			draw_rect(Rect2(o + Vector2(1 + i * 4, 14 - h), Vector2(3, h)), c[0])
			draw_rect(Rect2(o + Vector2(1 + i * 4, 14 - roundf(h * 0.5)), Vector2(2, roundf(h * 0.5))), c[1])
		return
	var f: Color = c[0]
	f.a = 0.6 * minf(1.0, l.t / 20.0)
	draw_rect(Rect2(o + Vector2(1, 3), Vector2(14, 11)), f)
	draw_rect(Rect2(o + Vector2(3, 1), Vector2(10, 14)), f)
	f = c[1]
	f.a = 0.8 * minf(1.0, l.t / 20.0)
	draw_rect(Rect2(o + Vector2(4, 4), Vector2(5, 1)), f)
	draw_rect(Rect2(o + Vector2(8, 9), Vector2(4, 1)), f)


func _bolt(b: Dictionary) -> void:
	var a: Vector2 = b.a
	var n := maxi(2, int(a.distance_to(b.b) / 9.0))
	var side := (b.b - a as Vector2).orthogonal().normalized()
	for i in n:
		var to: Vector2 = (b.a as Vector2).lerp(b.b, (i + 1.0) / n)
		if i < n - 1:
			to += side * rng.randf_range(-6, 6)
		_line(a, to, Art.EL.lightning[0], 3)
		_line(a, to, Art.EL.lightning[1], 1)
		a = to


func _cloud(p: Vector2) -> void:
	var c := p + Vector2(roundf(sin(time * 2.0) * 2.0), -30)
	for a in [[-14, 0, 28, 6], [-10, -4, 12, 5], [0, -6, 10, 7]]:
		draw_rect(Rect2((c + Vector2(a[0], a[1])).round(), Vector2(a[2], a[3])), Art.EL.storm[0])
	draw_rect(Rect2((c + Vector2(-8, -3)).round(), Vector2(8, 2)), Art.EL.storm[1])


func _body(b: Dictionary) -> void:
	var tex: Texture2D = looks[b.who].front
	var k := clampf(b.t / 0.5, 0.0, 1.0)
	var s := tex.get_size()
	var keep := roundf(s.y * (1.0 - k))  # (sinks into the ground)
	if keep > 0:
		draw_texture_rect_region(tex, Rect2((b.pos + Vector2(-s.x / 2, s.y / 2 - keep)).round(), Vector2(s.x, keep)), Rect2(0, 0, s.x, keep))
	var w: float = 5.0 * b.size
	draw_rect(Rect2((b.pos + Vector2(-w, 4 * b.size)).round(), Vector2(w * 2, 2 * b.size)), Color(0.16, 0.14, 0.2, 0.7 * k))


func _sat(p: Vector2) -> void:
	var tex: Texture2D = looks.hero.front
	draw_rect(Rect2(p + Vector2(-6, 5), Vector2(12, 3)), Color(0, 0, 0, 0.35))
	draw_texture(tex, (p + Vector2(-6, -6)).round())
	draw_rect(Rect2(p + Vector2(-5, 6), Vector2(10, 3)), Color("262433"))


func _one(a) -> void:
	var who: String = "hero" if a == sim.hero else a.kind
	var p := at(a).round()
	var d := Vector2(a.dir)
	var big: bool = a.size > 1
	var tall := 1.0
	var go := clampf(1.0 - (a.t - part) / float(a.len), 0.0, 1.0)
	if a.state == "dead":
		draw_rect(Rect2(p + Vector2(-7, 3), Vector2(14, 5)), Color("5b6478"))
		draw_rect(Rect2(p + Vector2(-7, 3), Vector2(14, 1)), Color("a8323a"))
		return
	draw_rect(Rect2(p + (Vector2(-11, 11) if big else Vector2(-5, 6)), Vector2(22, 4) if big else Vector2(10, 2)), Color(0, 0, 0, 0.35))
	if a == sim.hero and sim.dodge.el != "":  # (what's on their heels)
		var dc: Color = Art.EL[sim.dodge.el][1]
		draw_rect(Rect2(p + Vector2(-6, 8), Vector2(3, 1)), dc)
		draw_rect(Rect2(p + Vector2(3, 8), Vector2(3, 1)), dc)
	if a.state == "roll":  # (a ball of cloak)
		var r := p + Vector2(0, -roundf(sin(go * PI) * 4.0))
		draw_rect(Rect2(r + Vector2(-5, -4), Vector2(10, 9)), Color("14121c"))
		draw_rect(Rect2(r + Vector2(-4, -5), Vector2(8, 11)), Color("14121c"))
		draw_rect(Rect2(r + Vector2(-4, -3), Vector2(8, 7)), Color("5b6478"))
		var spin := int(go * 8.0) % 4
		draw_rect(Rect2(r + [Vector2(-3, -3), Vector2(1, -3), Vector2(1, 1), Vector2(-3, 1)][spin], Vector2(3, 3)), Color("d9534a") if sim.dodge.el == "" else Art.EL[sim.dodge.el][1])
		return
	var look := "side" if a.dir.x != 0 else ("front" if a.dir.y > 0 else "back")
	var tex: Texture2D = looks[who][look + ("!" if flash.has(a) else "")]
	var s := tex.get_size()
	var off := Vector2.ZERO
	match a.state:
		"walk": off.y = -roundf(absf(sin(go * PI * (1 if big else 2))))
		"wind": off = -(d * (3 if big else 2) * go).round()
		"hit": off = d * (5 if big else 3)
		"rest": off = (d * 2 * (1.0 - go)).round()
		"stun": off.x = roundf(sin(time * 40.0))
		"idle", "block", "turn": off.y = roundf(sin(time * 3.0 + a.pos.x) * 0.5 - 0.5) if not a.state == "block" else 0.0
	var q := p + off
	# legs
	if who != "h" or look != "side":
		var leg := Color("262433") if who != "s" else Color("4b5a46")
		var lift := [0, 0]
		if a.state == "walk":
			lift[int(go * 4.0) % 2] = 2 if big else 1
		var lx := 6 if big else 2
		for i in 2:
			var x := -lx - (4 if big else 1) if i == 0 else lx - 1
			draw_rect(Rect2(p + Vector2(x, (10 if big else 4) - lift[i]), Vector2(5, 5) if big else Vector2(2, 4)), leg)
	else:
		for i in 4:
			var swing := roundf(sin(time * 26.0 + i * 2.1) * 2.0) if a.state == "walk" else 0.0
			draw_rect(Rect2(q + Vector2([-5, -3, 3, 5][i] * a.dir.x + swing, 3), Vector2(1, 4)), Color("5a3f35"))
	var held := d.y < 0 or d.x > 0  # (held on the far side: drawn behind)
	if held and who != "h":
		_arm(a, who, q, go)
	var top := (q + Vector2(-s.x / 2, (14 if big else 6) - s.y)).round()
	if a.dir.x < 0:
		draw_texture_rect(tex, Rect2(top, Vector2(-s.x, s.y)), false)  # (a minus width flips it where it stands)
	else:
		draw_texture(tex, top)
	if not held and who != "h":
		_arm(a, who, q, go)
	_shield(a, who, q)
	if who != "hero" and a.frozen > 0:  # (in a block of ice)
		var b := Rect2(q + Vector2(-s.x / 2, (14 if big else 6) - s.y), Vector2(s.x, s.y + 2))
		draw_rect(b, Color(0.5, 0.82, 1.0, 0.5))
		draw_rect(Rect2(b.position + Vector2(2, 2), Vector2(2, b.size.y - 6)), Color(0.92, 1.0, 1.0, 0.8))
		draw_rect(b, Color(0.8, 0.95, 1.0, 0.9), false, 1.0)
	if who != "hero" and a.root > 0:  # (roots round the feet)
		for i in 3:
			draw_rect(Rect2(p + Vector2(-6 + i * 5, 4 - (i % 2) * 2), Vector2(2, 4 + (i % 2) * 2)), Art.EL.wood[i % 2])
	if who != "hero" and a.cold > 0 and a.frozen <= 0:
		draw_rect(Rect2(p + Vector2(-5, 7), Vector2(10, 1)), Art.EL.ice[1])
	if a.state == "drink":
		draw_rect(Rect2(q + Vector2(-1, -4), Vector2(3, 4)), Color("ffb03a"))
		draw_rect(Rect2(q + Vector2(0, -5), Vector2(1, 1)), Color("f1ead9"))


func _shield(a, who: String, q: Vector2) -> void:
	var d := Vector2(a.dir)
	if who == "hero" and a.state != "block" and sim.weapon.id in ["bow", "daggers", "spear", "greatsword"] or who != "hero" and who != "k":
		return  # (slung, with both hands full)
	if d.y < 0 and a.state != "block":
		return
	var up: bool = a.state == "block" or who == "k" and a.state in ["idle", "walk", "turn"]
	var c := q + (d * 6 if up else Vector2(-5 if d.x == 0 else 0, 1)) + Vector2(0, 1)
	var w := 4.0 if d.x != 0 else 8.0
	var h := 10.0 if who == "k" else 8.0
	draw_rect(Rect2((c - Vector2(w / 2 + 1, h / 2 + 1)).round(), Vector2(w + 2, h + 2)), Color("14121c"))
	draw_rect(Rect2((c - Vector2(w / 2, h / 2)).round(), Vector2(w, h)), Color("566175") if who == "k" else {"": Color("5d4a3d"), "wood": Color("a4744a"), "steel": Color("8d98ab")}[sim.shield.mat])
	draw_rect(Rect2((c - Vector2(1, h / 2)).round(), Vector2(2, h)), Color("a8323a") if who == "k" else (Color("c3cdd6") if sim.shield.el == "" else Art.EL[sim.shield.el][1]))
	if who == "hero" and sim.shield.el != "":
		draw_rect(Rect2((c - Vector2(w / 2 + 1, h / 2 + 1)).round(), Vector2(w + 2, h + 2)), Art.EL[sim.shield.el][0], false, 1.0)


func _arm(a, who: String, q: Vector2, go: float) -> void:
	var d := Vector2(a.dir)
	var side := Vector2(-d.y, d.x)
	var id: String = {"hero": sim.weapon.id, "s": "club", "a": "bow", "k": "lance", "B": "halberd"}[who]
	var grip := q + side * (12 if who == "B" else 4) + Vector2(0, 1)
	var to := (d * 0.5 + side * 0.4 + Vector2(0, -1)).normalized()  # (at rest: upright)
	if d.y < 0:
		to = (side * 0.5 + Vector2(0, -1)).normalized()
	var pokes: bool = id in ["spear", "lance", "sword", "daggers", "knife", "plain"]
	match a.state:
		"wind":
			if id == "bow":
				to = d
				grip = q + d * 5
			elif pokes:
				to = d
				grip -= d * roundf(4.0 * go)
			else:
				to = d.rotated(deg_to_rad(95.0 + 35.0 * go))
		"hit":
			to = d if pokes or id == "bow" else d.rotated(deg_to_rad(-50.0))
			grip += d * (6 if pokes else 2)
			if id == "bow":
				grip = q + d * 5
		"rest":
			to = d if pokes or id == "bow" else d.rotated(deg_to_rad(-50.0))
			if id == "bow":
				grip = q + d * 5
	var glow: String = sim.weapon.el if who == "hero" else ""
	_weapon(id, grip, to, go if a.state == "wind" else 0.0, glow)
	if id == "daggers":
		_weapon(id, grip - side * 8, to, 0.0, glow)


func _weapon(id: String, p: Vector2, to: Vector2, pull: float, el := "") -> void:
	var steel := Color("c3cdd6")
	if el != "":
		steel = Art.EL[el][1]
		var long: float = {"plain": 10, "sword": 11, "spear": 18, "greatsword": 18, "bow": 4, "club": 9}.get(id, 7)
		_line(p + to * long * 0.35, p + to * long, Art.EL[el][0], 3 if id != "greatsword" else 7)
	match id:
		"plain":
			_line(p, p + to * 10, Color("14121c"), 3)
			_line(p, p + to * 9, Color("a89c86") if el == "" else steel, 1)
			_line(p + to * 2 + to.orthogonal() * 2, p + to * 2 - to.orthogonal() * 2, Color("74503a"), 1)
		"sword":
			_line(p, p + to * 12, Color("14121c") if el == "" else Art.EL[el][0], 3)
			_line(p, p + to * 10, steel, 1)
			_line(p + to * 2 + to.orthogonal() * 2, p + to * 2 - to.orthogonal() * 2, Color("e8923a"), 1)
		"spear", "lance":
			_line(p - to * 6, p + to * 14, Color("74503a"), 1)
			_line(p + to * 13, p + to * 17, Color("14121c"), 3)
			_line(p + to * 13, p + to * 18, steel, 1)
		"greatsword":
			_line(p, p + to * 18, Color("14121c"), 5)
			_line(p + to * 3, p + to * 17, Color("8390a3"), 3)
			_line(p + to * 3, p + to * 16, steel, 1)
			_line(p + to * 2 + to.orthogonal() * 4, p + to * 2 - to.orthogonal() * 4, Color("74503a"), 2)
		"daggers", "knife":
			_line(p, p + to * 6, Color("14121c"), 2)
			_line(p, p + to * 6, steel, 1)
			draw_rect(Rect2(p.round(), Vector2(2, 2)), Color("a8323a"))
		"club":
			_line(p, p + to * 8, Color("74503a"), 2)
			_line(p + to * 6, p + to * 9, Color("a77b52") if el == "" else steel, 3)
		"halberd":
			_line(p - to * 10, p + to * 24, Color("4a352c"), 2)
			_line(p + to * 17 + to.orthogonal() * 2, p + to * 22 + to.orthogonal() * 7, Color("8390a3"), 4)
			_line(p + to * 24, p + to * 30, steel, 2)
		"bow":
			var n := to.orthogonal()
			_line(p + n * 7 - to * 2, p + n * 3 + to, Color("a77b52"), 1)
			_line(p + n * 3 + to, p - n * 3 + to, Color("a77b52"), 1)
			_line(p - n * 3 + to, p - n * 7 - to * 2, Color("a77b52"), 1)
			var back := p - to * (2 + 4 * pull)
			_line(p + n * 7 - to * 2, back, Color("c3cdd6"), 1)
			_line(p - n * 7 - to * 2, back, Color("c3cdd6"), 1)
			if pull > 0.0:
				_line(back, back + to * 10, Color("f1ead9"), 1)


## A line in whole pixels.
func _line(a: Vector2, b: Vector2, c: Color, thick: int) -> void:
	var d := b - a
	var n := int(maxf(absf(d.x), absf(d.y))) + 1
	for i in n + 1:
		draw_rect(Rect2((a + d * i / n - Vector2.ONE * (thick / 2)).round(), Vector2.ONE * thick), c)
