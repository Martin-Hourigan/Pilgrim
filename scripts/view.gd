extends Node2D
## The walk as a picture: small pixels, everyone on their tile, looking one of
## four ways. Reads the sim and what just happened; changes nothing in it.

const Level = preload("res://scripts/level.gd")
const Sim = preload("res://scripts/sim.gd")
const Art = preload("res://scripts/art.gd")
const T := 16

var sim = null  # (the walk shown; null: only the fire)
var part := 0.0  # how far into the tick we are, 0-1
var view := Vector2(216, 400)  # the picture's size
var lean := Vector2.ZERO  # how far off centre the hero is kept (the HUD's in the way)
var resting := true  # sat at the fire
var falls: Array = []  # where earlier walks ended
var taken := {}  # weapons picked up off the ground this walk
var cam := Vector2.ZERO
var shake := 0.0
var time := 0.0
var bits: Array = []  # sparks and such: {pos, vel, t, color, fall}
var slashes: Array = []  # {tiles, t, color, dir}
var words: Array = []  # numbers floating up: {pos, text, t, color}
var flash := {}  # who -> seconds left white
var bodies: Array = []  # the fallen: {who, pos, t}
var lit := 0.0  # the far fire catching
var looks: Dictionary
var ground: ImageTexture
var dark: ColorRect
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	looks = Art.make()
	ground = ImageTexture.create_from_image(Art.ground(Level.MAP))
	dark = ColorRect.new()
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/dark.gdshader")
	dark.material = m
	add_child(dark)


func start(s) -> void:
	sim = s
	for a in [bits, slashes, words, bodies]:
		a.clear()
	flash.clear()
	taken.clear()
	lit = 0.0
	cam = _want()


func at(a) -> Vector2:  # (the middle of them, in pixels)
	var p := Vector2(a.pos)
	if a.state in ["walk", "roll"]:
		p = Vector2(a.from).lerp(p, clampf(1.0 - (a.t - part) / float(a.len), 0.0, 1.0))
	return (p + Vector2.ONE * a.size * 0.5) * T


func _want() -> Vector2:
	var p: Vector2 = at(sim.hero) if sim != null and not resting else (Vector2(Level.find("H")) + Vector2(0.5, 0.5)) * T
	return p - view * 0.5 - lean


func advance(dt: float) -> void:
	time += dt
	cam = cam.lerp(_want(), 1.0 - exp(-7.0 * dt))
	shake = maxf(0.0, shake - dt * 14.0)
	for b in bits:
		b.t -= dt
		b.pos += b.vel * dt
		b.vel.y += b.fall * dt
	for s in slashes:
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
	words = words.filter(func(b): return b.t > 0.0)
	for f in [Level.find("S"), Level.find("E")]:  # embers
		if (f == Level.find("S") or lit > 0.0) and rng.randf() < dt * 9.0:
			_bit(_mid(f) + Vector2(rng.randf_range(-3, 3), -4), Vector2(rng.randf_range(-5, 5), rng.randf_range(-26, -14)), 0.9, Color("ffb04a"), 0.0)
	if sim != null and sim.over == "win":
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


## Something that just happened, to show.
func saw(e: Dictionary) -> void:
	var p := _mid(e.get("pos", Vector2i.ZERO))
	match e.what:
		"swing":
			slashes.append({"tiles": e.tiles, "t": 0.14, "len": 0.14, "dir": e.who.dir, "mine": e.who == sim.hero})
			if e.who.size > 1:
				shake = 3.0
				for q in e.tiles:
					_spray(_mid(q), 3, Color("8a8577"), 40.0)
		"cut":
			flash[e.who] = 0.08
			var q := at(e.who)
			_spray(q, 5, Color("c9423c"))
			words.append({"pos": q + Vector2(0, -12 * e.who.size), "text": str(e.dmg), "t": 0.6, "color": Color("ffe9b8")})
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
		"take":
			taken[e.pos] = true
		"wake":
			words.append({"pos": at(e.who) + Vector2(0, -12 * e.who.size), "text": "!", "t": 0.5, "color": Color("ff8a4a")})


# ── Drawing ──────────────────────────────────────────────────────────────────

func _draw() -> void:
	var jolt := Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * shake
	var o := (-cam + jolt).round()
	draw_set_transform(o)
	draw_texture(ground, Vector2.ZERO)
	for f in falls:
		_grave(_mid(f))
	for ch in Level.ITEMS:
		var p := Level.find(ch)
		if not taken.has(p):
			_item(Level.ITEMS[ch], _mid(p))
	for b in bodies:
		_body(b)
	if sim != null:
		for f in sim.foes:
			if f.state == "wind":
				_warn(f)
	_fire(_mid(Level.find("S")), 1.0)
	_fire(_mid(Level.find("E")), lit)
	var all := []
	if sim != null and not resting:
		all.append(sim.hero)
		for f in sim.foes:
			if f.state != "dead":
				all.append(f)
		all.sort_custom(func(a, b): return at(a).y + a.size * 8 < at(b).y + b.size * 8)
		for a in all:
			_one(a)
	else:
		_sat(_mid(Level.find("H")))
	for s in slashes:
		_slash(s)
	for b in bits:
		draw_rect(Rect2((b.pos as Vector2).floor(), Vector2.ONE * (2 if b.t > 0.25 else 1)), b.color)
	_light(o)


func _light(o: Vector2) -> void:
	var l: Array = []
	var flick := sin(time * 9.0) * 2.0 + sin(time * 23.0) * 1.5
	var s := _mid(Level.find("S")) + o
	l.append(Vector3(s.x, s.y, 100 + flick))
	if lit > 0.0:
		var e := _mid(Level.find("E")) + o
		l.append(Vector3(e.x, e.y, 1.0 + lit * 150 + flick))
	if sim != null and not resting:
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
	var c := Color("fff6df") if s.mine else Color("ff9a6a")
	c.a = 0.35 + 0.6 * k
	var d := Vector2(s.dir)
	var across := Vector2(absf(d.y), absf(d.x))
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


func _grave(p: Vector2) -> void:
	draw_rect(Rect2(p + Vector2(-4, 1), Vector2(9, 4)), Color(0.45, 0.1, 0.12, 0.7))
	draw_rect(Rect2(p + Vector2(-2, 0), Vector2(6, 6)), Color(0.45, 0.1, 0.12, 0.7))
	_line(p + Vector2(0, 2), p + Vector2(0, -6), Color("a9b0bd"), 1)
	draw_rect(Rect2(p + Vector2(-2, -4), Vector2(5, 1)), Color("7a5a40"))


func _item(id: String, p: Vector2) -> void:
	var bob := roundf(sin(time * 2.5) * 1.0)
	draw_rect(Rect2(p + Vector2(-4, 5), Vector2(9, 2)), Color(0, 0, 0, 0.35))
	_weapon(id, p + Vector2(0, 4 + bob), Vector2(0, -1), 1.0)
	if fmod(time, 1.6) < 0.25:
		draw_rect(Rect2(p + Vector2(3, -8 + bob), Vector2(1, 3)), Color("fff6df"))
		draw_rect(Rect2(p + Vector2(2, -7 + bob), Vector2(3, 1)), Color("fff6df"))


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
	if a.state == "roll":  # (a ball of cloak)
		var r := p + Vector2(0, -roundf(sin(go * PI) * 4.0))
		draw_rect(Rect2(r + Vector2(-5, -4), Vector2(10, 9)), Color("14121c"))
		draw_rect(Rect2(r + Vector2(-4, -5), Vector2(8, 11)), Color("14121c"))
		draw_rect(Rect2(r + Vector2(-4, -3), Vector2(8, 7)), Color("5b6478"))
		var spin := int(go * 8.0) % 4
		draw_rect(Rect2(r + [Vector2(-3, -3), Vector2(1, -3), Vector2(1, 1), Vector2(-3, 1)][spin], Vector2(3, 3)), Color("d9534a"))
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
	if a.state == "drink":
		draw_rect(Rect2(q + Vector2(-1, -4), Vector2(3, 4)), Color("ffb03a"))
		draw_rect(Rect2(q + Vector2(0, -5), Vector2(1, 1)), Color("f1ead9"))


func _shield(a, who: String, q: Vector2) -> void:
	var d := Vector2(a.dir)
	if who == "hero" and sim.weapon != "sword" or who != "hero" and who != "k":
		return
	if d.y < 0 and a.state != "block":
		return
	var up: bool = a.state == "block" or who == "k" and a.state in ["idle", "walk", "turn"]
	var c := q + (d * 6 if up else Vector2(-5 if d.x == 0 else 0, 1)) + Vector2(0, 1)
	var w := 4.0 if d.x != 0 else 8.0
	var h := 10.0 if who == "k" else 8.0
	draw_rect(Rect2((c - Vector2(w / 2 + 1, h / 2 + 1)).round(), Vector2(w + 2, h + 2)), Color("14121c"))
	draw_rect(Rect2((c - Vector2(w / 2, h / 2)).round(), Vector2(w, h)), Color("566175") if who == "k" else Color("74503a"))
	draw_rect(Rect2((c - Vector2(1, h / 2)).round(), Vector2(2, h)), Color("a8323a") if who == "k" else Color("c3cdd6"))


func _arm(a, who: String, q: Vector2, go: float) -> void:
	var d := Vector2(a.dir)
	var side := Vector2(-d.y, d.x)
	var id: String = {"hero": sim.weapon, "s": "club", "a": "bow", "k": "lance", "B": "halberd"}[who]
	var grip := q + side * (12 if who == "B" else 4) + Vector2(0, 1)
	var to := (d * 0.5 + side * 0.4 + Vector2(0, -1)).normalized()  # (at rest: upright)
	if d.y < 0:
		to = (side * 0.5 + Vector2(0, -1)).normalized()
	var pokes: bool = id in ["spear", "lance", "sword", "daggers"]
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
	_weapon(id, grip, to, go if a.state == "wind" else 0.0)
	if id == "daggers":
		_weapon(id, grip - side * 8, to, 0.0)


func _weapon(id: String, p: Vector2, to: Vector2, pull: float) -> void:
	var steel := Color("c3cdd6")
	match id:
		"sword":
			_line(p, p + to * 11, Color("14121c"), 3)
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
		"daggers":
			_line(p, p + to * 6, Color("14121c"), 2)
			_line(p, p + to * 6, steel, 1)
			draw_rect(Rect2(p.round(), Vector2(2, 2)), Color("a8323a"))
		"club":
			_line(p, p + to * 8, Color("74503a"), 2)
			_line(p + to * 6, p + to * 9, Color("a77b52"), 3)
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
