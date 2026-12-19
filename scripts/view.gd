extends Node3D
## The picture: the floor in 3D, from above and behind the army, turning
## with it. Soldiers and foes are little figures built from boxes; they ease
## to where the turns put them.

const Sim = preload("res://scripts/sim.gd")
const T := 2.0  # metres to a cell
const WALL := 1.5
const GAP := 0.62  # between soldiers in a rank
const KIND_COLOR := {"sword": Color("b8463a"), "spear": Color("3f6fb8"), "bow": Color("4f8a43")}

var sim
var cam: Camera3D
var torch: OmniLight3D
var world: Node3D  # (this floor's walls and ground)
var walls: MultiMeshInstance3D
var ground: MultiMeshInstance3D
var wall_ix := {}  # cell -> instance
var ground_ix := {}
var bodies := {}  # man or foe -> {node, to, face, lunge, t}
var cage_nodes := {}  # cage dict -> node
var stairs_node: Node3D
var bits: Array = []  # {node, from, to, t, len}: arrows and numbers
var yaw := 0.0
var time := 0.0
var shake := 0.0
var _mats := {}
var _shown_floor = null


func _ready() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("07070c")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("5a5f80")
	e.ambient_light_energy = 0.55
	e.fog_enabled = true
	e.fog_light_color = Color("07070c")
	e.fog_density = 0.035
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-60, 30, 0)
	sun.light_energy = 0.35
	sun.light_color = Color("8f9ccc")
	add_child(sun)
	cam = Camera3D.new()
	cam.fov = 60
	add_child(cam)
	torch = OmniLight3D.new()
	torch.light_color = Color("ffbf73")
	torch.light_energy = 2.2
	torch.omni_range = 13.0
	torch.omni_attenuation = 0.9
	add_child(torch)


func mat(c: Color) -> StandardMaterial3D:
	var k := c.to_html()
	if not _mats.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 1.0
		_mats[k] = m
	return _mats[k]


static func w(p: Vector2i) -> Vector3:
	return Vector3(p.x * T, 0, p.y * T)


static func yaw_of(d: Vector2) -> float:
	return atan2(-d.x, -d.y)


# ── A floor ──────────────────────────────────────────────────────────────────

func start(sim_) -> void:
	sim = sim_
	_build()
	_snap()


func _build() -> void:
	_shown_floor = sim.floor_
	if world != null:
		world.queue_free()
	for b in bodies.values():
		if is_instance_valid(b.node):
			b.node.queue_free()
	bodies.clear()
	cage_nodes.clear()
	wall_ix.clear()
	ground_ix.clear()
	world = Node3D.new()
	add_child(world)
	var f = sim.floor_
	var wall_cells := []
	var ground_cells := []
	for y in f.H:
		for x in f.W:
			var p := Vector2i(x, y)
			if not f.wall(p):
				ground_cells.append(p)
				continue
			for d in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
				if not f.wall(p + d):
					wall_cells.append(p)
					break
	walls = _many(BoxMesh.new(), Vector3(T, WALL, T), wall_cells, wall_ix, WALL / 2, Color("6d6470"), 0.12)
	ground = _many(BoxMesh.new(), Vector3(T * 0.98, 0.1, T * 0.98), ground_cells, ground_ix, -0.05, Color("4a4340"), 0.1)
	stairs_node = Node3D.new()
	for i in 4:
		var s := _box(Vector3(T * 0.8 - i * 0.18, 0.08, T * 0.8 - i * 0.18), Color("15121a").lerp(Color("3a3340"), i / 4.0))
		s.position.y = 0.02 + i * 0.07
		stairs_node.add_child(s)
	var hole := _box(Vector3(T * 0.32, 0.1, T * 0.32), Color("000000"))
	hole.position.y = 0.3
	stairs_node.add_child(hole)
	var glow := OmniLight3D.new()
	glow.light_color = Color("9a8cff")
	glow.light_energy = 1.2
	glow.omni_range = 4.0
	glow.position.y = 0.8
	stairs_node.add_child(glow)
	stairs_node.position = w(f.stairs)
	world.add_child(stairs_node)
	for c in sim.cages:
		var n := Node3D.new()
		for k in 8:  # (bars)
			var a := k * TAU / 8.0
			var b := _box(Vector3(0.06, 1.1, 0.06), Color("8c8a92"))
			b.position = Vector3(cos(a) * 0.75, 0.55, sin(a) * 0.75)
			n.add_child(b)
		var top := _box(Vector3(1.6, 0.08, 1.6), Color("5c5a62"))
		top.position.y = 1.12
		n.add_child(top)
		for i in c.count:
			var m := man(c.kind)
			m.position = Vector3((i - (c.count - 1) / 2.0) * 0.45, 0, 0)
			m.rotation.y = PI
			n.add_child(m)
		n.position = w(c.at)
		world.add_child(n)
		cage_nodes[c] = n
	_fog()


func _many(mesh: BoxMesh, size: Vector3, cells: Array, ix: Dictionary, y: float, c: Color, vary: float) -> MultiMeshInstance3D:
	mesh.size = size
	var m := mat(c).duplicate() as StandardMaterial3D
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color.WHITE
	mesh.material = m
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = cells.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in cells.size():
		ix[cells[i]] = i
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), w(cells[i]) + Vector3(0, y, 0)))
		var k := rng.randf_range(-vary, vary)
		mm.set_instance_color(i, Color(c.r + k, c.g + k, c.b + k))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	world.add_child(node)
	return node


## Only what's been seen is there.
func _fog() -> void:
	for p in sim.seen:
		for pair in [[walls, wall_ix, WALL / 2], [ground, ground_ix, -0.05]]:
			var ix: Dictionary = pair[1]
			if ix.has(p):
				(pair[0] as MultiMeshInstance3D).multimesh.set_instance_transform(ix[p], Transform3D(Basis(), w(p) + Vector3(0, pair[2], 0)))
	stairs_node.visible = sim.seen.has(sim.floor_.stairs)
	for c in cage_nodes:
		cage_nodes[c].visible = sim.seen.has(c.at)


func _box(size: Vector3, c: Color) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	b.material = mat(c)
	var n := MeshInstance3D.new()
	n.mesh = b
	return n


func _put(parent: Node3D, size: Vector3, c: Color, at: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var b := _box(size, c)
	b.position = at
	b.rotation = rot
	parent.add_child(b)
	return b


## A soldier, facing -Z.
func man(kind: String) -> Node3D:
	var n := Node3D.new()
	var c: Color = KIND_COLOR[kind]
	_put(n, Vector3(0.09, 0.26, 0.1), Color("3b3029"), Vector3(-0.07, 0.13, 0))
	_put(n, Vector3(0.09, 0.26, 0.1), Color("3b3029"), Vector3(0.07, 0.13, 0))
	_put(n, Vector3(0.3, 0.32, 0.2), c, Vector3(0, 0.42, 0))
	_put(n, Vector3(0.2, 0.2, 0.2), Color("e0b48c"), Vector3(0, 0.7, 0))
	_put(n, Vector3(0.24, 0.09, 0.24), c.darkened(0.35), Vector3(0, 0.82, 0))
	match kind:
		"sword":
			_put(n, Vector3(0.05, 0.05, 0.5), Color("d7dbe2"), Vector3(0.2, 0.45, -0.22))
			_put(n, Vector3(0.3, 0.36, 0.06), Color("8a5a30"), Vector3(-0.2, 0.42, -0.1))
		"spear":
			_put(n, Vector3(0.04, 0.04, 1.3), Color("a07850"), Vector3(0.19, 0.5, -0.35), Vector3(0.25, 0, 0))
			_put(n, Vector3(0.07, 0.07, 0.16), Color("d7dbe2"), Vector3(0.19, 0.67, -1.0), Vector3(0.25, 0, 0))
		"bow":
			for k in 3:
				_put(n, Vector3(0.04, 0.22, 0.04), Color("8a5a30"), Vector3(-0.2, 0.3 + k * 0.17, -0.15 - (0.06 if k == 1 else 0.0)), Vector3(0.5 * (k - 1), 0, 0))
	return n


## A foe, facing -Z.
func foe(kind: String) -> Node3D:
	var n := Node3D.new()
	match kind:
		"r":
			_put(n, Vector3(0.34, 0.26, 0.6), Color("6b6460"), Vector3(0, 0.15, 0))
			_put(n, Vector3(0.22, 0.2, 0.24), Color("7d7672"), Vector3(0, 0.2, -0.38))
			_put(n, Vector3(0.05, 0.05, 0.5), Color("c99a9a"), Vector3(0, 0.12, 0.5))
			_put(n, Vector3(0.05, 0.05, 0.05), Color("ff4a3a"), Vector3(0.07, 0.26, -0.5))
		"s":
			_put(n, Vector3(0.07, 0.36, 0.07), Color("d8d2c0"), Vector3(-0.08, 0.18, 0))
			_put(n, Vector3(0.07, 0.36, 0.07), Color("d8d2c0"), Vector3(0.08, 0.18, 0))
			_put(n, Vector3(0.28, 0.34, 0.12), Color("cfc8b4"), Vector3(0, 0.55, 0))
			_put(n, Vector3(0.22, 0.22, 0.22), Color("ece6d4"), Vector3(0, 0.86, 0))
			_put(n, Vector3(0.05, 0.05, 0.05), Color("1a1418"), Vector3(-0.05, 0.88, -0.11))
			_put(n, Vector3(0.05, 0.05, 0.05), Color("1a1418"), Vector3(0.05, 0.88, -0.11))
			_put(n, Vector3(0.05, 0.05, 0.55), Color("8d8a80"), Vector3(0.22, 0.55, -0.25))
		"a":
			_put(n, Vector3(0.24, 0.26, 0.18), Color("5c8a3a"), Vector3(0, 0.3, 0))
			_put(n, Vector3(0.22, 0.2, 0.2), Color("7fae4a"), Vector3(0, 0.55, 0))
			_put(n, Vector3(0.26, 0.05, 0.05), Color("7fae4a"), Vector3(0, 0.6, 0))
			for k in 3:
				_put(n, Vector3(0.04, 0.2, 0.04), Color("6b4a2a"), Vector3(-0.17, 0.22 + k * 0.15, -0.12 - (0.05 if k == 1 else 0.0)), Vector3(0.5 * (k - 1), 0, 0))
		"b":
			_put(n, Vector3(0.22, 0.5, 0.24), Color("4a2f2a"), Vector3(-0.17, 0.25, 0))
			_put(n, Vector3(0.22, 0.5, 0.24), Color("4a2f2a"), Vector3(0.17, 0.25, 0))
			_put(n, Vector3(0.75, 0.6, 0.45), Color("8a3a30"), Vector3(0, 0.8, 0))
			_put(n, Vector3(0.3, 0.3, 0.3), Color("a85a48"), Vector3(0, 1.22, -0.05))
			_put(n, Vector3(0.12, 0.12, 0.9), Color("5a4030"), Vector3(0.48, 0.9, -0.35))
			_put(n, Vector3(0.26, 0.26, 0.3), Color("5c5a62"), Vector3(0.48, 0.9, -0.8))
	return n


# ── Where things go ──────────────────────────────────────────────────────────

func _places() -> Dictionary:
	var out := {}  # body -> [position, facing yaw]
	for i in sim.ranks.size():
		var c: Vector2i = sim.at(i)
		var d: Vector2 = Vector2(sim.facing(i))
		var side := Vector2(-d.y, d.x)
		var row: Array = sim.ranks[i]
		var stacked: bool = i > 0 and c == sim.at(i - 1)
		var back := 0.0
		if stacked:  # (waiting their turn, squeezed behind)
			var k: int = i
			while k > 0 and sim.at(k - 1) == c:
				k -= 1
			back = (i - k) * 0.35
		for j in row.size():
			var o: Vector2 = side * (j - (row.size() - 1) / 2.0) * GAP - d * back
			out[row[j]] = [w(c) + Vector3(o.x, 0, o.y), yaw_of(d)]
	for f in sim.foes:
		var to: Vector2 = Vector2(_nearest_army(f.pos) - f.pos)
		out[f] = [w(f.pos), yaw_of(to) if to != Vector2.ZERO else PI]
	return out


func _nearest_army(p: Vector2i) -> Vector2i:
	var best: Vector2i = sim.trail[0]
	for i in sim.ranks.size():
		var c: Vector2i = sim.at(i)
		if absi(c.x - p.x) + absi(c.y - p.y) < absi(best.x - p.x) + absi(best.y - p.y):
			best = c
	return best


func _snap() -> void:
	refresh()
	for b in bodies.values():
		b.node.position = b.to
		b.node.rotation.y = b.face
	yaw = yaw_of(Vector2(Sim.DIRS[sim.dir]))
	_aim(1.0)


## After a turn: new places for everyone, new bodies for new faces.
func refresh() -> void:
	if sim.floor_ != _shown_floor:
		_build()
	var places := _places()
	for who in places:
		if not bodies.has(who):
			var n: Node3D = man(who.kind) if who is Sim.Man else foe(who.kind)
			n.set_meta("size", 1.3 if who is Sim.Man else 1.5)
			add_child(n)
			n.position = places[who][0]
			n.rotation.y = places[who][1]
			bodies[who] = {"node": n, "to": places[who][0], "face": places[who][1], "lunge": Vector3.ZERO, "t": 0.0, "dying": -1.0}
		var b: Dictionary = bodies[who]
		b.to = places[who][0]
		b.face = places[who][1]
	for who in bodies.keys():
		if not places.has(who) and bodies[who].dying < 0.0:
			bodies[who].dying = 0.6
	for f in sim.foes:
		if bodies.has(f):
			bodies[f].node.visible = sim.now_seen.has(f.pos)
	_fog()


func saw(e: Dictionary) -> void:
	match e.what:
		"hit", "hurt":
			if bodies.has(e.by):
				var d: Vector3 = (w(e.to) - w(e.from)).normalized()
				bodies[e.by].lunge = d * 0.35
				bodies[e.by].t = 0.16
			if e.what == "hit" and e.kind == "bow" or e.what == "hurt" and e.shot:
				_arrow(bodies[e.by].node.position + Vector3(0, 0.5, 0) if bodies.has(e.by) else w(e.from), w(e.to) + Vector3(0, 0.5, 0))
			if bodies.has(e.who):
				_number(bodies[e.who].node.position + Vector3(0, 1.1, 0), str(e.dmg), Color("ffe9b8") if e.what == "hit" else Color("ff6a55"))
				bodies[e.who].t = maxf(bodies[e.who].t, 0.0)
				bodies[e.who]["flash"] = 0.15
			if e.what == "hurt":
				shake = maxf(shake, 0.12)
		"bump":
			shake = maxf(shake, 0.08)


func _arrow(a: Vector3, b: Vector3) -> void:
	var n := _box(Vector3(0.04, 0.04, 0.45), Color("e8dcc0"))
	add_child(n)
	n.position = a
	if a.distance_to(b) > 0.01:
		n.look_at_from_position(a, b, Vector3.UP)
	bits.append({"node": n, "from": a, "to": b, "t": 0.18, "len": 0.18})


func _number(at: Vector3, t: String, c: Color) -> void:
	var l := Label3D.new()
	l.text = t
	l.modulate = c
	l.outline_modulate = Color(0, 0, 0, 0.8)
	l.font_size = 64
	l.outline_size = 14
	l.pixel_size = 0.006
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	add_child(l)
	l.position = at
	bits.append({"node": l, "from": at, "to": at + Vector3(0, 0.8, 0), "t": 0.7, "len": 0.7})


func advance(dt: float) -> void:
	time += dt
	var k := 1.0 - exp(-14.0 * dt)
	for who in bodies.keys():
		var b: Dictionary = bodies[who]
		var n: Node3D = b.node
		if b.dying >= 0.0:
			b.dying -= dt
			n.rotation.x = lerpf(n.rotation.x, -PI / 2 if who is Sim.Man else PI / 2, k)
			n.position.y -= dt * 0.4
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
		n.rotation.y = lerp_angle(n.rotation.y, b.face, k)
		var fl: float = b.get("flash", 0.0)
		if fl > 0.0:
			b.flash = fl - dt
		n.scale = Vector3.ONE * float(n.get_meta("size", 1.0)) * (1.0 + 0.25 * maxf(0.0, fl) / 0.15)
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
	yaw = lerp_angle(yaw, yaw_of(Vector2(Sim.DIRS[sim.dir])), 1.0 - exp(-12.0 * dt))
	_aim(1.0 - exp(-10.0 * dt))


var _focus := Vector3.ZERO


## The camera: behind and above the army, looking where the front rank faces;
## on a tall screen the army sits high, clear of the buttons.
func _aim(k: float) -> void:
	var mid: int = maxi(0, sim.ranks.size() - 1)
	var lead: Vector3 = w(sim.trail[0]).lerp(w(sim.at(mid)), 0.5)
	_focus = _focus.lerp(lead, k) if _focus != Vector3.ZERO and k < 1.0 else lead
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	var tall: bool = get_viewport().get_visible_rect().size.y > get_viewport().get_visible_rect().size.x
	var back := 7.5 if tall else 6.0
	var up := 12.0 if tall else 8.0
	cam.position = _focus - fwd * back + Vector3(0, up, 0)
	if shake > 0.0:
		cam.position += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * shake * 0.6
	cam.look_at(_focus + fwd * (2.5 if tall else 2.0), Vector3.UP)
	cam.v_offset = -1.3 if tall else 0.0
	torch.position = _focus + Vector3(0, 3.0, 0) - fwd * 1.0
