extends Node3D
## The arena drawn: the army's grid near the camera, the foes' grid across a
## gap, the cells foes have marked glowing red as their blow comes, soldiers
## sliding between cells.

const Arena = preload("res://scripts/arena.gd")
const View = preload("res://scripts/view.gd")
const S := 1.6  # metres to a cell
const MID := 1.0  # half the gap between the sides

var sim
var kit  # (the crawl's figure builder)
var cam: Camera3D
var bodies := {}  # unit or foe -> {node, to, face, lunge, t, dying, flash}
var marks := {}  # "a"/"f" + cell -> mark node
var flashes := {}  # army cell -> seconds of the blow landing
var bits: Array = []
var shake := 0.0
var _built := false


func _ready() -> void:
	kit = View.new()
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
		o.position = Vector3(x * 5.0, 3.0, 0.0)
		add_child(o)
		var fire: MeshInstance3D = kit._box(Vector3(0.35, 0.35, 0.35), Color("ffb040"))
		fire.position = Vector3(x * 5.0, 1.6, 0.0)
		add_child(fire)
		var post: MeshInstance3D = kit._box(Vector3(0.3, 1.5, 0.3), Color("3a3440"))
		post.position = Vector3(x * 5.0, 0.75, 0.0)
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


func saw(e: Dictionary) -> void:
	match e.what:
		"hit":
			var a: Vector3 = army_w(e.from)
			var b: Vector3 = foe_w(e.to)
			if bodies.has(e.who):
				bodies[e.who].lunge = (b - a).normalized() * 0.35
				bodies[e.who].t = 0.16
			if e.kind == "bow":
				_arrow(a + Vector3(0, 0.8, 0), b + Vector3(0, 0.8, 0))
			_number(b + Vector3(0, 1.6, 0), str(roundi(e.dmg)), Color("ffd58a"))
		"land":
			if bodies.has(e.who):
				bodies[e.who].lunge = Vector3(0, 0, 0.6)
				bodies[e.who].t = 0.16
			for c in e.cells:
				flashes[c] = 0.25
		"hurt":
			if bodies.has(e.who):
				bodies[e.who].flash = 0.15
			_number(army_w(e.at) + Vector3(0, 1.6, 0), str(roundi(e.dmg)), Color("ff6a5a"))
			shake = maxf(shake, 0.15)


func _arrow(a: Vector3, b: Vector3) -> void:
	var n: MeshInstance3D = kit._box(Vector3(0.05, 0.05, 0.5), Color("e8dcc0"))
	add_child(n)
	n.position = a
	n.look_at_from_position(a, b, Vector3.UP)
	bits.append({"node": n, "from": a, "to": b, "t": 0.15, "len": 0.15})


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
	for x in bits.duplicate():
		x.t -= dt
		var q: float = 1.0 - x.t / x.len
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
		cam.position = Vector3(0, 13.0, 3.6)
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
