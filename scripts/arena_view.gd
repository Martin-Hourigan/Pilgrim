extends Node3D
## The arena drawn: the army's grid near the camera, the foes' grid across a
## gap, the cells foes have marked glowing red as their blow comes (with the
## weapon held over them), soldiers sliding between cells, every blow's weapon.

const Arena = preload("res://scripts/arena.gd")
const View = preload("res://scripts/view.gd")
const Sfx = preload("res://scripts/sfx.gd")
const S := 1.4  # metres to a cell
const MID := 1.0  # half the gap between the sides

var sim
var kit  # (the crawl's figure builder)
var cam: Camera3D
var bodies := {}  # unit or foe -> {node, to, face, lunge, t, dying, flash}
var marks := {}  # "a"/"f" + cell -> mark node
var flashes := {}  # army cell -> seconds of the blow landing
var bits: Array = []  # {node, t, len, and from/to, or do(q)}: weapons, arrows, numbers
var held := {}  # foe -> the weapon it holds over its mark
var sfx: Node
var shake := 0.0
var _built := false


func _ready() -> void:
	kit = View.new()
	sfx = Sfx.new()
	add_child(sfx)
	cam = Camera3D.new()
	cam.fov = 50
	add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 25, 0)
	sun.light_energy = 0.9
	sun.light_color = Color("c8ccee")
	sun.shadow_enabled = true
	add_child(sun)
	for x in [-1, 1]:
		var o := OmniLight3D.new()
		o.light_color = Color("ffb36a")
		o.light_energy = 2.5
		o.omni_range = 12.0
		o.position = Vector3(x * 5.6, 3.0, 0.0)
		add_child(o)
		var fire: MeshInstance3D = kit._box(Vector3(0.35, 0.35, 0.35), Color("ffb040"))
		fire.position = Vector3(x * 5.6, 1.6, 0.0)
		add_child(fire)
		var post: MeshInstance3D = kit._box(Vector3(0.3, 1.5, 0.3), Color("3a3440"))
		post.position = Vector3(x * 5.6, 0.75, 0.0)
		add_child(post)


func _exit_tree() -> void:
	if kit:
		kit.free()


static func army_w(p: Vector2i) -> Vector3:
	return Vector3((p.x - (Arena.COLS - 1) / 2.0) * S, 0, MID + S / 2 + p.y * S)


static func foe_w(p: Vector2i) -> Vector3:
	return Vector3((p.x - (Arena.COLS - 1) / 2.0) * S, 0, -(MID + S / 2 + p.y * S))


func start(sim_) -> void:
	sim = sim_
	for b in bodies.values():
		b.node.queue_free()
	bodies.clear()
	for b in bits:
		b.node.queue_free()
	bits.clear()
	for n in held.values():
		n.queue_free()
	held.clear()
	flashes.clear()
	if not _built:
		_build()
	refresh()
	for who in bodies:
		bodies[who].node.position = bodies[who].to


func _build() -> void:
	_built = true
	var ground: MeshInstance3D = kit._box(Vector3(30, 0.2, 30), Color("1d1a22"))
	ground.position = Vector3(0, -0.12, 0)
	add_child(ground)
	for side in ["a", "f"]:
		for r in Arena.ROWS:
			for c in Arena.COLS:
				var p := Vector2i(c, r)
				var at: Vector3 = army_w(p) if side == "a" else foe_w(p)
				var base := Color("4a4552") if side == "a" else Color("4a3a3e")
				var tile: MeshInstance3D = kit._box(Vector3(S - 0.08, 0.1, S - 0.08), base.lightened(0.06 * ((c + r) % 2)))
				tile.position = at + Vector3(0, -0.04, 0)
				add_child(tile)
				var m := MeshInstance3D.new()
				var q := BoxMesh.new()
				q.size = Vector3(S - 0.16, 0.02, S - 0.16)
				var mt := StandardMaterial3D.new()
				mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mt.albedo_color = Color(1, 0.15, 0.1, 0)
				q.material = mt
				m.mesh = q
				m.position = at + Vector3(0, 0.03, 0)
				add_child(m)
				marks[side + str(p)] = m
	# a low wall round the foes' side
	var w := Arena.COLS * S + 1.0
	var far := -(MID + Arena.ROWS * S) - 0.4
	var back: MeshInstance3D = kit._box(Vector3(w, 0.9, 0.4), Color("2e2a33"))
	back.position = Vector3(0, 0.45, far)
	add_child(back)


func refresh() -> void:
	var now := {}
	for p in sim.army:
		now[sim.army[p]] = army_w(p)
	for p in sim.foes:
		now[sim.foes[p]] = foe_w(p)
	for who in now:
		if not bodies.has(who):
			var is_man: bool = who is Arena.Unit
			var n: Node3D = kit.man(who.kind) if is_man else kit.foe(who.kind)
			var size := 1.7 if is_man else 2.0
			if not is_man and who.kind == "b":
				size = 1.6
			n.set_meta("size", size)
			n.scale = Vector3.ONE * size
			n.rotation.y = 0.0 if is_man else PI
			add_child(n)
			n.position = now[who] + (Vector3(0, 0, -6) if not is_man else Vector3.ZERO)
			bodies[who] = {"node": n, "to": now[who], "face": n.rotation.y, "lunge": Vector3.ZERO, "t": 0.0, "dying": -1.0, "flash": 0.0}
		bodies[who].to = now[who]
	for who in bodies:
		if not now.has(who) and bodies[who].dying < 0.0:
			bodies[who].dying = 0.6
	for who in held.keys():
		if not now.has(who) or who.marks.is_empty():
			held[who].queue_free()
			held.erase(who)


func saw(e: Dictionary) -> void:
	match e.what:
		"hit":
			var a: Vector3 = army_w(e.from)
			var b: Vector3 = foe_w(e.to)
			if bodies.has(e.who):
				bodies[e.who].lunge = (b - a).normalized() * 0.35
				bodies[e.who].t = 0.16
			match e.kind:
				"sword":
					_sword(a, b)
					sfx.play("slash")
				"spear":
					_spear(a, b)
					sfx.play("thrust")
				"bow":
					_arrow(a + Vector3(0, 0.9, 0), b + Vector3(0, 0.9, 0))
					sfx.play("twang")
			_number(b + Vector3(0, 1.6, 0), str(roundi(e.dmg)), Color("ffd58a"))
		"mark":
			if held.has(e.who):
				held[e.who].queue_free()
			held[e.who] = _raise(e.how, e.at, e.cells)
		"land":
			if bodies.has(e.who):
				bodies[e.who].lunge = Vector3(0, 0, 0.6)
				bodies[e.who].t = 0.16
			for c in e.cells:
				flashes[c] = 0.25
			if held.has(e.who):
				_strike_with(held[e.who], e.how, e.at, e.cells)
				held.erase(e.who)
			sfx.play(e.how)
			if e.how == "smash":
				shake = maxf(shake, 0.3)
		"hurt":
			if bodies.has(e.who):
				bodies[e.who].flash = 0.15
			_number(army_w(e.at) + Vector3(0, 1.6, 0), str(roundi(e.dmg)), Color("ff6a5a"))
			shake = maxf(shake, 0.15)


const STEEL := Color("dfe3ea")
const WOOD := Color("8a5a30")
const BONE := Color("ece6d4")


## A soldier's sword swinging across at the foe.
func _sword(a: Vector3, b: Vector3) -> void:
	var pivot := Node3D.new()
	add_child(pivot)
	var at := a + Vector3(0, 0.9, 0)
	pivot.look_at_from_position(at, Vector3(b.x, at.y, b.z), Vector3.UP)
	var blade: MeshInstance3D = kit._box(Vector3(0.08, 0.04, 1.1), STEEL)
	blade.position = Vector3(0, 0, -0.75)
	pivot.add_child(blade)
	kit._put(pivot, Vector3(0.36, 0.06, 0.08), Color("c9a040"), Vector3(0, 0, -0.18))
	var base_y := pivot.rotation.y
	bits.append({"node": pivot, "t": 0.2, "len": 0.2, "do": func(q: float) -> void:
		pivot.rotation.y = base_y + lerpf(1.1, -1.1, q)
		pivot.position = at + (b - a).normalized() * 0.4 * sin(q * PI)})


## A spear thrust out at the foe and drawn back.
func _spear(a: Vector3, b: Vector3) -> void:
	var pivot := Node3D.new()
	add_child(pivot)
	var at := a + Vector3(0, 0.8, 0)
	var to := b + Vector3(0, 0.8, 0)
	pivot.look_at_from_position(at, to, Vector3.UP)
	kit._put(pivot, Vector3(0.05, 0.05, 1.8), WOOD, Vector3(0, 0, -0.6))
	kit._put(pivot, Vector3(0.1, 0.1, 0.3), STEEL, Vector3(0, 0, -1.6))
	var reach: float = maxf(0.0, at.distance_to(to) - 1.6)
	bits.append({"node": pivot, "t": 0.22, "len": 0.22, "do": func(q: float) -> void:
		pivot.position = at + (to - at).normalized() * reach * sin(q * PI)})


## The weapon a foe holds over the cells it has marked, waiting to strike.
func _raise(how: String, at: Vector2i, cells: Array) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	var mid := Vector3.ZERO
	for c in cells:
		mid += army_w(c)
	mid /= maxf(1.0, cells.size())
	match how:
		"bite":  # a rat's head, mouth open, over the cell
			n.position = mid + Vector3(0, 1.6, -0.2)
			n.scale = Vector3.ONE * 1.7
			var fur := Color("7d7672")
			kit._put(n, Vector3(0.75, 0.55, 0.6), fur, Vector3(0, 0.1, -0.35))  # skull
			for x in [-1, 1]:
				kit._put(n, Vector3(0.22, 0.3, 0.08), Color("c99a9a"), Vector3(x * 0.3, 0.5, -0.45))  # ears
				kit._put(n, Vector3(0.1, 0.1, 0.06), Color("ff3a2a"), Vector3(x * 0.2, 0.3, -0.04))  # eyes
			for up in [1, -1]:
				var jaw := Node3D.new()
				jaw.name = "up" if up > 0 else "down"
				n.add_child(jaw)
				jaw.position = Vector3(0, 0.0, -0.1)
				jaw.rotation.x = up * 0.5
				kit._put(jaw, Vector3(0.5, 0.18, 0.7), fur if up > 0 else fur.darkened(0.2), Vector3(0, up * 0.09, 0.35))
				kit._put(jaw, Vector3(0.44, 0.04, 0.6), Color("a0404a"), Vector3(0, 0.0, 0.33))  # mouth
				for x in [-1, 1]:  # the big front teeth
					kit._put(jaw, Vector3(0.1, 0.24, 0.07), Color("f0e0a0"), Vector3(x * 0.07, -up * 0.1, 0.66))
				if up > 0:
					kit._put(jaw, Vector3(0.14, 0.12, 0.1), Color("e08a9a"), Vector3(0, 0.12, 0.72))  # nose
		"scratch":  # a rat's paw, claws out, raised to rake the cell
			n.position = mid + Vector3(0.7, 1.7, -0.5)
			n.rotation = Vector3(-0.5, 0.0, 0.5)
			n.scale = Vector3.ONE * 1.7
			kit._put(n, Vector3(0.55, 0.2, 0.5), Color("8a7f7a"), Vector3.ZERO)  # paw
			kit._put(n, Vector3(0.3, 0.22, 0.6), Color("7d7672"), Vector3(0, 0, -0.5))  # leg
			for k in 3:
				var x := -0.18 + k * 0.18
				kit._put(n, Vector3(0.07, 0.07, 0.35), Color("f2ead8"), Vector3(x, -0.02, 0.4))
				kit._put(n, Vector3(0.06, 0.06, 0.25), Color("f2ead8"), Vector3(x, -0.13, 0.62), Vector3(-0.9, 0, 0))
		"cut":  # a sword laid over the whole column, point toward you
			var length := cells.size() * S - 0.2
			n.position = mid + Vector3(0, 2.4, 0)
			var blade := length - 1.1
			var steel := Color("c8ccd4")
			kit._put(n, Vector3(0.36, 0.05, blade), steel, Vector3(0, 0, length / 2 - 0.9 - blade / 2))
			kit._put(n, Vector3(0.08, 0.06, blade - 0.2), Color("8c919c"), Vector3(0, 0.01, length / 2 - 0.9 - blade / 2))  # fuller
			kit._put(n, Vector3(0.26, 0.05, 0.26), steel, Vector3(0, 0, length / 2 - 0.9 + 0.02), Vector3(0, PI / 4, 0))  # point
			var hilt := -length / 2
			kit._put(n, Vector3(1.0, 0.12, 0.16), Color("4a4650"), Vector3(0, 0, hilt + 0.75))  # cross-guard
			kit._put(n, Vector3(0.13, 0.13, 0.55), Color("5a3a28"), Vector3(0, 0, hilt + 0.4))  # grip
			kit._put(n, Vector3(0.22, 0.22, 0.2), Color("4a4650"), Vector3(0, 0, hilt + 0.05))  # pommel
		"shot":  # an arrow aimed from the foe at its cell
			var from := foe_w(at) + Vector3(0, 1.2, 0)
			var to := mid + Vector3(0, 0.6, 0)
			n.look_at_from_position(from, to, Vector3.UP)
			_arrow_shape(n, 2.4)
			n.set_meta("to", to)
		"smash":  # a great spiked club over the whole row
			var width := cells.size() * S
			n.position = mid + Vector3(0, 3.0, 0)
			var wood := Color("7a5232")
			kit._put(n, Vector3(1.4, 0.22, 0.22), Color("4a2e1c"), Vector3(-width / 2 + 0.7, 0, 0))  # grip
			for k in 5:  # thicker toward the end
				var t := float(k) / 4.0
				var th := lerpf(0.35, 0.85, t)
				var x := lerpf(-width / 2 + 1.6, width / 2 - 0.5, t)
				kit._put(n, Vector3((width - 1.6) / 5.0 + 0.05, th, th), wood.lightened(0.05 * (k % 2)), Vector3(x, 0, 0))
				if k > 0:
					for sd in [-1, 1]:
						kit._put(n, Vector3(0.08, 0.3, 0.08), Color("b0b4bc"), Vector3(x, th / 2 + 0.1, sd * th * 0.25))
						kit._put(n, Vector3(0.08, 0.08, 0.3), Color("b0b4bc"), Vector3(x + 0.15, 0, sd * (th / 2 + 0.1)))
			kit._put(n, Vector3(0.1, 0.9, 0.9), Color("5c5a62"), Vector3(-width / 2 + 1.5, 0, 0))  # iron band
	n.set_meta("rest", n.position)
	return n


func _arrow_shape(n: Node3D, k: float) -> void:
	kit._put(n, Vector3(0.05, 0.05, 0.8) * k, Color("c8a878"), Vector3.ZERO)  # shaft
	kit._put(n, Vector3(0.14, 0.04, 0.14) * k, STEEL, Vector3(0, 0, -0.44 * k), Vector3(0, PI / 4, 0))  # head
	kit._put(n, Vector3(0.02, 0.14, 0.2) * k, Color("e04a3a"), Vector3(0, 0.06 * k, 0.34 * k))  # feathers
	kit._put(n, Vector3(0.14, 0.02, 0.2) * k, Color("f0f0f0"), Vector3(0, 0, 0.34 * k))


## The held weapon comes down.
func _strike_with(n: Node3D, how: String, at: Vector2i, cells: Array) -> void:
	var rest: Vector3 = n.get_meta("rest")
	match how:
		"bite":
			var up: Node3D = n.get_node("up")
			var down: Node3D = n.get_node("down")
			bits.append({"node": n, "t": 0.32, "len": 0.32, "do": func(q: float) -> void:
				var k := minf(1.0, q * 3.0)
				up.rotation.x = lerpf(0.5, -0.05, k)
				down.rotation.x = lerpf(-0.5, 0.05, k)
				n.position = rest - Vector3(0, 0.8 * k, 0)})
		"scratch":
			bits.append({"node": n, "t": 0.25, "len": 0.25, "do": func(q: float) -> void:
				var k := minf(1.0, q * 2.0)
				n.position = rest + Vector3(-1.3 * k, -1.4 * k, 0.9 * k)})
			for c in cells:
				_claw_marks(army_w(c))
		"cut", "smash":
			var low := 0.45 if how == "smash" else 0.15
			bits.append({"node": n, "t": 0.35, "len": 0.35, "do": func(q: float) -> void:
				var k := minf(1.0, q * 3.5)
				n.position = Vector3(rest.x, lerpf(rest.y, low, k * k), rest.z)})
		"shot":
			var to: Vector3 = n.get_meta("to")
			bits.append({"node": n, "from": n.position, "to": to, "t": 0.14, "len": 0.14})
		_:
			n.queue_free()


## Three red rakes left on the floor of a cell.
func _claw_marks(at: Vector3) -> void:
	var n := Node3D.new()
	add_child(n)
	n.position = at + Vector3(0, 0.06, 0)
	n.rotation.y = 0.7
	for k in 3:
		var m := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.08, 0.02, S * 0.8)
		var mt := StandardMaterial3D.new()
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mt.albedo_color = Color(0.9, 0.1, 0.1, 0.9)
		b.material = mt
		m.mesh = b
		m.position = Vector3(-0.22 + k * 0.22, 0, 0)
		n.add_child(m)
	bits.append({"node": n, "t": 0.8, "len": 0.8, "do": func(q: float) -> void:
		for m in n.get_children():
			((m.mesh as BoxMesh).material as StandardMaterial3D).albedo_color.a = 0.9 * (1.0 - q)})


func _arrow(a: Vector3, b: Vector3) -> void:
	var n := Node3D.new()
	add_child(n)
	n.look_at_from_position(a, b, Vector3.UP)
	_arrow_shape(n, 1.0)
	bits.append({"node": n, "from": a, "to": b, "t": 0.15, "len": 0.15})


## The joins between soldiers in a line, and a plate under each line's ends
## (where a finger takes hold).
func _links() -> void:
	var used := 0
	var plates := 0
	for line in sim.lines:
		for k in line.size():
			var who = sim.army.get(line[k])
			if who == null or not bodies.has(who):
				continue
			var a: Vector3 = bodies[who].node.position
			if k == 0 or k == line.size() - 1:
				var p := _pool(_plates, plates, Vector3(S * 0.55, 0.01, S * 0.55), Color("9a7a3a"))
				p.position = Vector3(a.x, 0.015, a.z)
				plates += 1
			if k == 0:
				continue
			var prev = sim.army.get(line[k - 1])
			if prev == null or not bodies.has(prev):
				continue
			var b: Vector3 = bodies[prev].node.position
			var l := _pool(_joins, used, Vector3(0.16, 0.12, 1.0), Color("c9a24a"))
			var mid := (a + b) / 2.0 + Vector3(0, 0.35, 0)
			var dist := maxf(0.01, Vector2(a.x - b.x, a.z - b.z).length())
			l.position = mid
			l.rotation = Vector3(0, atan2(a.x - b.x, a.z - b.z), 0)
			l.scale = Vector3(1, 1, dist)
			used += 1
	for i in range(used, _joins.size()):
		_joins[i].visible = false
	for i in range(plates, _plates.size()):
		_plates[i].visible = false


var _joins: Array = []
var _plates: Array = []


func _pool(pool: Array, i: int, size: Vector3, c: Color) -> MeshInstance3D:
	while pool.size() <= i:
		var m: MeshInstance3D = kit._box(size, c)
		add_child(m)
		pool.append(m)
	var m: MeshInstance3D = pool[i]
	m.visible = true
	return m


func _number(at: Vector3, t: String, c: Color) -> void:
	var l := Label3D.new()
	l.text = t
	l.modulate = c
	l.outline_modulate = Color(0, 0, 0, 0.8)
	l.font_size = 64
	l.outline_size = 14
	l.pixel_size = 0.008
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	add_child(l)
	l.position = at
	bits.append({"node": l, "from": at, "to": at + Vector3(0, 0.8, 0), "t": 0.6, "len": 0.6})


func advance(dt: float) -> void:
	if sim == null:
		return
	var k := 1.0 - exp(-22.0 * dt)
	for who in bodies.keys():
		var b: Dictionary = bodies[who]
		var n: Node3D = b.node
		if b.dying >= 0.0:
			b.dying -= dt
			n.rotation.x = lerpf(n.rotation.x, -PI / 2, 1.0 - exp(-10.0 * dt))
			n.position.y -= dt * 0.5
			if b.dying <= 0.0:
				n.queue_free()
				bodies.erase(who)
			continue
		b.t = maxf(0.0, b.t - dt)
		var lunge: Vector3 = b.lunge * sin(b.t / 0.16 * PI) if b.t > 0.0 else Vector3.ZERO
		var base: Vector3 = n.position - n.get_meta("lunge", Vector3.ZERO)
		base = base.lerp(b.to, k)
		n.set_meta("lunge", lunge)
		n.position = base + lunge
		b.flash = maxf(0.0, b.flash - dt)
		n.scale = Vector3.ONE * float(n.get_meta("size", 1.0)) * (1.0 + 0.25 * b.flash / 0.15)
	_links()
	# the marks: brighter as the blow comes
	var glow := {}
	for p in sim.foes:
		var f = sim.foes[p]
		if f.marks.is_empty():
			continue
		var wind: float = Arena.FOES[f.kind].wind
		var q: float = clampf(1.0 - f.t / wind, 0.0, 1.0)
		for c in f.marks:
			glow[c] = maxf(glow.get(c, 0.0), q)
	for c in flashes.keys():
		flashes[c] -= dt
		if flashes[c] <= 0.0:
			flashes.erase(c)
	for r in Arena.ROWS:
		for c in Arena.COLS:
			var p := Vector2i(c, r)
			var m: MeshInstance3D = marks["a" + str(p)]
			var mt: StandardMaterial3D = (m.mesh as BoxMesh).material
			if flashes.has(p):
				mt.albedo_color = Color(1, 0.9, 0.7, 0.9)
			elif glow.has(p):
				var q: float = glow[p]
				var pulse := 0.5 + 0.5 * sin(sim.time * (8.0 + 16.0 * q))
				mt.albedo_color = Color(1, 0.15, 0.1, 0.25 + 0.45 * q + 0.15 * pulse)
			else:
				mt.albedo_color.a = 0.0
	for n in held.values():
		var r: Vector3 = n.get_meta("rest")
		n.position = r + Vector3(0, 0.08 * sin(sim.time * 6.0), 0)
	for x in bits.duplicate():
		x.t -= dt
		var q: float = clampf(1.0 - x.t / x.len, 0.0, 1.0)
		if x.has("do"):
			(x.do as Callable).call(q)
		else:
			x.node.position = (x.from as Vector3).lerp(x.to, q)
		if x.node is Label3D:
			x.node.modulate.a = clampf(x.t * 3.0, 0.0, 1.0)
		if x.t <= 0.0:
			x.node.queue_free()
			bits.erase(x)
	shake = maxf(0.0, shake - dt)
	_aim()


## Fixed, behind and above the army, looking across at the foes.
func _aim() -> void:
	var v := get_viewport().get_visible_rect().size
	var tall: bool = v.y > v.x
	if tall:
		cam.position = Vector3(0, 17.0, 8.0)
		cam.look_at(Vector3(0, 0, -0.4), Vector3.UP)
		cam.v_offset = -0.6
	else:
		cam.position = Vector3(0, 16.5, 3.4)
		cam.look_at(Vector3(0, 0, 0.0), Vector3.UP)
		cam.v_offset = 0.0
	if shake > 0.0:
		cam.position += Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake * 0.4


## The army cell under a point on the screen, or null.
func cell_at(at: Vector2):
	var o := cam.project_ray_origin(at)
	var d := cam.project_ray_normal(at)
	if absf(d.y) < 0.001:
		return null
	var hit := o + d * (-o.y / d.y)
	var c := roundi(hit.x / S + (Arena.COLS - 1) / 2.0)
	var r := roundi((hit.z - MID - S / 2) / S)
	var p := Vector2i(c, r)
	return p if Arena.inside(p) else null


## Where on the screen a body's head is.
func head(who) -> Vector2:
	if not bodies.has(who):
		return Vector2(-999, -999)
	var n: Node3D = bodies[who].node
	return cam.unproject_position(n.position + Vector3(0, float(n.get_meta("size", 1.0)), 0))


## How long a cell side looks on screen near the army.
func cell_px() -> float:
	return cam.unproject_position(army_w(Vector2i(1, 0))).x - cam.unproject_position(army_w(Vector2i(0, 0))).x
