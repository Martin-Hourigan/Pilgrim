extends Node2D
## SHADOW drawn at its own pixels (a 384x216 SubViewport, shown scaled up with
## shaders/light.gdshader darkening and dithering it): rock, ledges, torches,
## the rest spot, the puppets (RigArt), red warnings of enemy swings, shots,
## numbers. Between steps everyone is drawn part way (t), so it moves smoothly.

const Shadow = preload("res://scripts/shadow.gd")
const RigArt = preload("res://scripts/rig_art.gd")
const W := 384
const H := 216
const BG := Color("0b0a10")
const WALL := Color("1c1a22")
const WALL_LINE := Color("15131a")
const ROCK := Color("3a3540")
const ROCK_TOP := Color("57505e")
const ROCK_EDGE := Color("1a171e")
const LEDGE := Color("6b4a30")
const OUT := Color("141218")

var sim
var w := W  # px across: as wide as the screen leaves room for
## What the picked command would do, drawn over the world: {kind: "path"
## (dots), "strike" (a line), "mark"; pts: world points; ok: can do it now}.
var preview := {}
var t := 1.0  # how far through the step being shown (0..1)
var cam := Vector2.ZERO
var time := 0.0
var bits: Array = []  # {kind, at, t, text, c}: numbers, sparks
var font: Font
## A plain strip of floor with no map, for showing the animations
## (tools/anims.gd): its rect in the world, and names under the units.
var stage := Rect2()
var names := {}  # unit -> label


const RAISE_T := 0.15  # seconds to raise the shield
var cover := 0.0  # how far the hero's shield is up


func _ready() -> void:
	font = ThemeDB.fallback_font
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _process(dt: float) -> void:
	time += dt
	if sim != null:
		# the shield comes up (or down) in real time: GUARD costs no steps
		var up: bool = sim.guard and String(sim.hero.cur.get("k", "wait")) == "wait"
		cover = move_toward(cover, 1.0 if up else 0.0, dt / RAISE_T)
	for b in bits.duplicate():
		b.t -= dt
		if b.t <= 0.0:
			bits.erase(b)
	queue_redraw()


func drawn_at(u) -> Vector2:
	return u.was.lerp(u.pos, t)


## The camera's corner: the hero a little low of middle, kept inside the map.
func aim_camera() -> void:
	var p: Vector2 = drawn_at(sim.hero)
	var c := p - Vector2(w / 2.0, H * 0.5)
	c.x = clampf(c.x, 0.0, maxf(0.0, sim.cols * Shadow.T - w))
	c.y = clampf(c.y, 0.0, sim.rows * Shadow.T - H + 40.0)
	cam = c.round()
	position = -cam


func saw(e: Dictionary) -> void:
	match e.what:
		"hit":
			bits.append({"kind": "num", "at": e.at, "t": 0.6, "text": str(roundi(e.dmg)), "c": Color("ffd58a") if e.foe else Color("ff5a4a")})
		"blocked":
			bits.append({"kind": "spark", "at": e.at, "t": 0.25, "c": Color("ffe8b0")})
		"dodged":
			bits.append({"kind": "num", "at": sim.hero.mid(), "t": 0.5, "text": "-", "c": Color("c8ccd8")})
		"splash":
			bits.append({"kind": "spark", "at": e.at, "t": 0.3, "c": Color("ff8a3a") if e.kind == "fire" else (Color("8ad04a") if e.kind == "poison" else Color("e8e0c8"))})


## Lights for the shader: [screen pos, radius, strength].
func lights() -> Array:
	var out: Array = []
	var h: Vector2 = drawn_at(sim.hero) - cam - Vector2(0, 12)
	out.append([h, 95.0, 0.75])
	var r: Vector2 = sim.rest_at - cam - Vector2(0, 4)
	out.append([r, 90.0 + 4.0 * sin(time * 9.0), 1.0])
	for tp in sim.torches:
		var p: Vector2 = tp - cam
		if p.x > -80 and p.x < w + 80 and p.y > -80 and p.y < H + 80:
			out.append([p, 70.0 + 3.0 * sin(time * 11.0 + tp.x), 0.9])
	for s in sim.shots:
		if s.kind in ["fire", "bolt"]:
			out.append([(s.was as Vector2).lerp(s.pos, t) - cam, 40.0, 0.8])
	if sim.flame == "fire" or sim.coat == "fire":
		out.append([h, 60.0, 0.5])
	return out.slice(0, 8)


func _draw() -> void:
	if sim == null:
		return
	if stage.size != Vector2.ZERO:
		_stage()
		return
	aim_camera()
	var x0 := maxi(0, floori(cam.x / Shadow.T))
	var y0 := maxi(0, floori(cam.y / Shadow.T))
	var x1 := mini(sim.cols - 1, x0 + w / Shadow.T + 1)
	var y1 := mini(sim.rows - 1, y0 + H / Shadow.T + 1)
	draw_rect(Rect2(cam, Vector2(w, H)), WALL)
	# the back wall: rough blocks
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var p := Vector2(x * Shadow.T, y * Shadow.T)
			var c: String = sim.cell(x, y)
			if c == "#":
				continue
			if (y % 2 == 0 and x % 3 == 0) or (y % 2 == 1 and x % 3 == 1):
				draw_rect(Rect2(p, Vector2(1, Shadow.T)), WALL_LINE)
			if y % 2 == 0:
				draw_rect(Rect2(p, Vector2(Shadow.T, 1)), WALL_LINE)
	# rock and ledges
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var p := Vector2(x * Shadow.T, y * Shadow.T)
			var c: String = sim.cell(x, y)
			if c == "#":
				draw_rect(Rect2(p, Vector2(Shadow.T, Shadow.T)), ROCK)
				var hsh := (x * 73856093) ^ (y * 19349663)
				if hsh % 5 == 0:
					draw_rect(Rect2(p + Vector2(2 + hsh % 3, 3), Vector2(2, 1)), ROCK_EDGE)
				if sim.cell(x, y - 1) != "#":
					draw_rect(Rect2(p, Vector2(Shadow.T, 2)), ROCK_TOP)
					draw_rect(Rect2(p + Vector2(0, -1), Vector2(Shadow.T, 1)), OUT)
				if sim.cell(x - 1, y) != "#":
					draw_rect(Rect2(p, Vector2(1, Shadow.T)), ROCK_EDGE)
				if sim.cell(x + 1, y) != "#":
					draw_rect(Rect2(p + Vector2(Shadow.T - 1, 0), Vector2(1, Shadow.T)), ROCK_EDGE)
				if sim.cell(x, y + 1) != "#":
					draw_rect(Rect2(p + Vector2(0, Shadow.T - 1), Vector2(Shadow.T, 1)), ROCK_EDGE)
			elif c == "=":
				draw_rect(Rect2(p + Vector2(0, -1), Vector2(Shadow.T, 4)), OUT)
				draw_rect(Rect2(p, Vector2(Shadow.T, 2)), LEDGE)
				if x % 2 == 0:
					draw_rect(Rect2(p + Vector2(1, 2), Vector2(1, 4)), LEDGE.darkened(0.4))
	_torches()
	_rest_spot()
	_warnings()
	for f in sim.foes:
		_unit(f)
	_unit(sim.hero)
	_shots()
	_preview()
	for b in bits:
		var k: float = 1.0 - b.t / 0.6
		if b.kind == "num":
			var c: Color = b.c
			c.a = clampf(b.t * 3.0, 0.0, 1.0)
			_label(b.at + Vector2(0, -6 - 10 * k), b.text, c)
		elif b.kind == "spark":
			for i in 6:
				var a := TAU * i / 6.0 + time
				draw_rect(Rect2((b.at + Vector2(cos(a), sin(a)) * (3.0 + 10.0 * (1.0 - b.t / 0.3))).round(), Vector2(1, 1)), b.c)


const AIM := Color("9fc862")  # the picked command's preview (as Pack-hero's picked green)
const AIM_NO := Color("6a655c")  # it can't be done right now


func _preview() -> void:
	if preview.is_empty():
		return
	var col: Color = AIM if preview.get("ok", true) else AIM_NO
	var pts: Array = preview.get("pts", [])
	match String(preview.kind):
		"path":
			for i in pts.size():
				draw_rect(Rect2((pts[i] as Vector2).round() - Vector2(0, 1), Vector2(1, 1)), col)
			if not pts.is_empty():
				_mark(pts[-1], col)
		"strike":
			var last := Vector2.INF
			for q in pts:
				if last != Vector2.INF:
					draw_line(last.round(), (q as Vector2).round(), col, 1.0)
				last = q
		"shot":
			if pts.size() == 2:
				var a: Vector2 = pts[0]
				var d: Vector2 = ((pts[1] as Vector2) - a).normalized()
				for i in 24:
					var q := a + d * (4.0 + 6.0 * i)
					if sim.solid_at(q):
						break
					draw_rect(Rect2(q.round(), Vector2(1, 1)), col)
		"mark":
			if not pts.is_empty():
				_mark(pts[0], col)


## Where a command ends: a small bracket on the ground.
func _mark(at: Vector2, col: Color) -> void:
	var p := at.round()
	draw_rect(Rect2(p + Vector2(-3, -1), Vector2(2, 1)), col)
	draw_rect(Rect2(p + Vector2(2, -1), Vector2(2, 1)), col)
	draw_rect(Rect2(p + Vector2(-3, -3), Vector2(1, 2)), col)
	draw_rect(Rect2(p + Vector2(3, -3), Vector2(1, 2)), col)


func _stage() -> void:
	position = -stage.position
	draw_rect(stage, WALL)
	var ys := {}
	for u in names:
		ys[u.home.y] = true
	for y in ys:
		draw_rect(Rect2(stage.position.x, y, stage.size.x, 14.0), ROCK)
		draw_rect(Rect2(stage.position.x, y, stage.size.x, 1.0), ROCK_TOP)
	_warnings()
	for f in sim.foes:
		_unit(f)
	_shots()
	for u in names:
		_label(Vector2(u.home.x, u.home.y + 10.0), names[u], Color("cfc6b8"))


func _label(at: Vector2, text: String, c: Color) -> void:
	var p := at.round() - Vector2(text.length() * 2.5, 0)
	draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, 2, OUT)
	draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, c)


func _flame_at(p: Vector2, c: Color, size: float) -> void:
	var f := 0.5 + 0.5 * sin(time * 17.0 + p.x)
	draw_rect(Rect2((p + Vector2(-size / 2, -size)).round(), Vector2(size, size + 1)), c.darkened(0.3))
	draw_rect(Rect2((p + Vector2(-size / 4, -size * (1.3 + 0.3 * f))).round(), Vector2(maxf(1, size / 2), size * 0.8)), c)
	draw_rect(Rect2((p + Vector2(-0.5, -size * 0.9)).round(), Vector2(1, maxf(1, size * 0.5))), Color("fff0c0"))


func _torches() -> void:
	for tp in sim.torches:
		draw_rect(Rect2(tp + Vector2(-1, -1), Vector2(2, 6)), Color("4a3424"))
		draw_rect(Rect2(tp + Vector2(-2, -2), Vector2(4, 2)), OUT)
		_flame_at(tp + Vector2(0, -2), Color("ff9a3a"), 3.0)


func _rest_spot() -> void:
	var p: Vector2 = sim.rest_at
	for i in 5:
		draw_rect(Rect2(p + Vector2(-6 + i * 2.4, -2), Vector2(3, 2)), Color("5a5560") if i % 2 == 0 else Color("4a4550"))
	draw_rect(Rect2(p + Vector2(-4, -3), Vector2(8, 1)), Color("3a2a20"))
	_flame_at(p + Vector2(-1, -3), Color("ff8a2a"), 4.0)
	_flame_at(p + Vector2(2, -3), Color("ffb040"), 3.0)
	# a sword stuck in the ground by it
	draw_rect(Rect2(p + Vector2(7, -14), Vector2(1, 12)), Color("a8adb5"))
	draw_rect(Rect2(p + Vector2(5, -14), Vector2(5, 1)), Color("5a5560"))


## Faint red arcs where an enemy's blade will sweep, while it winds up.
func _warnings() -> void:
	for f in sim.foes:
		if not f.alive() or f.cur.get("k", "") != "swing":
			continue
		var c: Dictionary = f.cur
		if int(c.s) > int(c.wind):
			continue
		var k := clampf(float(c.s) / maxf(1.0, float(c.wind)), 0.0, 1.0)
		var col := Color(1, 0.2, 0.15, 0.25 + 0.5 * k)
		var last := Vector2.INF
		for tip in sim.strike_path(f):
			if last != Vector2.INF:
				draw_line(last.round(), (tip as Vector2).round(), col, 1.0)
			last = tip
		if int(c.s) == int(c.wind) or (int(c.wind) - int(c.s)) <= 1:
			draw_rect(Rect2((f.mid() + Vector2(-1, -f.h * 0.75 * f.scale)).round(), Vector2(2, 2)), Color("ff4a3a"))
	for f in sim.foes:
		if f.alive() and f.cur.get("k", "") == "draw":
			var k := float(f.cur.s) / float(f.cur.n)
			var a := deg_to_rad(float(f.cur.aim))
			var from: Vector2 = sim.shoulder(f)
			var dir := Vector2(cos(a) * f.face, sin(a))
			var col := Color(1, 0.2, 0.15, 0.15 + 0.45 * k)
			var p := from
			for i in 18:
				if sim.solid_at(p):
					break
				draw_rect(Rect2(p.round(), Vector2(1, 1)), col)
				p += dir * 6.0


func _unit(u) -> void:
	if u.dead and u != sim.hero:
		return
	var p: Vector2 = drawn_at(u)
	var pz: Dictionary = sim.lerp_pose(u.was_pose, u.pose, t)
	pz["cover"] = 0.0
	if u == sim.hero and cover > 0.0:
		# guarding: the sword drawn back behind the shield, or upright without one
		pz = sim.lerp_pose(pz, sim.SHIELD_POSE if sim.blocks > 0 else sim.GUARD_POSE, smoothstep(0.0, 1.0, cover))
		pz["cover"] = cover if sim.blocks > 0 else 0.0
	var o: Dictionary = sim.look(u, pz)
	var rot: Dictionary = o.rot
	# legs: a walk (a slow one, or a quicker stride), the jump by how fast
	# he's rising or falling, a crouch on landing
	var ph: float = u.walked * 0.35
	var grounded := true
	if u.air:
		grounded = false
		var j := _jump_legs(u.vel.y)
		for k in j:
			rot[k] = j[k]
	elif u.moving or (u == sim.hero and sim.hold != 0 and u.cur.is_empty()):
		var quick: bool = u.pace / u.scale >= 2.5
		if quick:
			# a slow, long stride: 6 steps a leg, smooth between steps
			ph = (float(u.strides) - 1.0 + t) * PI / RUN_STRIDE
		var swing := 0.9 if quick else 0.45
		var knee := 1.6 if quick else 1.0
		var lf := _gait(ph, swing, knee)
		var lb := _gait(ph + PI, swing, knee)
		rot["thigh_f"] = lf[0]
		rot["shin_f"] = lf[1]
		rot["thigh_b"] = lb[0]
		rot["shin_b"] = lb[1]
		if quick:
			rot["torso"] = float(rot.get("torso", 0.0)) + 0.12
	elif u.land == 0 and float(pz.cover) > 0.0 and String(u.cur.get("k", "wait")) == "wait":
		# braced behind the shield
		var k := smoothstep(0.0, 1.0, float(pz.cover))
		rot["thigh_f"] = deg_to_rad(-24.0) * k
		rot["shin_f"] = deg_to_rad(20.0) * k
		rot["thigh_b"] = deg_to_rad(20.0) * k
		rot["shin_b"] = deg_to_rad(14.0) * k
	elif u.land > 0 and u.cur.get("k", "") != "dash":
		var d := 1.0 if u.land >= 2 else 0.5
		rot["thigh_f"] = deg_to_rad(-55) * d
		rot["shin_f"] = deg_to_rad(85) * d
		rot["thigh_b"] = deg_to_rad(-25) * d
		rot["shin_b"] = deg_to_rad(70) * d
	if grounded and u.cur.get("k", "") == "swing" and u.cur.has("keys"):
		var st := _swing_stance(u.cur, float(u.cur.s) - 1.0 + t)
		for k in st:
			rot[k] = float(rot.get(k, 0.0)) + float(st[k]) if k == "torso" else st[k]
	if u.cur.get("k", "") == "dash":
		# low slide: front leg reaching, back knee down, leaning in
		rot["thigh_f"] = deg_to_rad(-50)
		rot["shin_f"] = deg_to_rad(20)
		rot["thigh_b"] = deg_to_rad(35)
		rot["shin_b"] = deg_to_rad(75)
		rot["torso"] = float(rot.get("torso", 0.0)) + 0.3
	if grounded:
		# the hip comes down until the lower foot is on the ground
		p.y += roundf(_hip_drop(rot) * u.scale)
	var c: Dictionary = u.cur
	var r: Transform2D = sim.root(u, p, u.face)
	var ghosts := []
	if c.get("k", "") == "dash":
		# afterimages where he really was on the last steps
		var tr: Array = c.get("trail", [])
		var now: Vector2 = u.was.lerp(u.pos, t)
		if int(c.s) < int(c.n):
			for i in mini(3, tr.size()):
				var d: Vector2 = (tr[tr.size() - 1 - i] as Vector2) - now
				if absf(d.x) >= 2.0:
					ghosts.append([Transform2D(0.0, Vector2(roundf(d.x), 0)) * r, GHOST[i]])
	for g in ghosts:
		var go := o.duplicate()
		go["all"] = g[1]
		RigArt.draw(self, u.rig, g[0], go)
	RigArt.draw(self, u.rig, r, o)
	# what's held in the off hand, or on the blade
	if u == sim.hero and (sim.flame != "" or sim.coat != ""):
		var col := Color("ff8a2a") if (sim.flame == "fire" or sim.coat == "fire") else Color("8ad04a")
		if sim.flame != "":
			_flame_at(RigArt.point(u.rig, "off", r, o) + Vector2(0, 1), col, 3.0)
		else:
			var b: Array = sim.blade(u, sim.lerp_pose(u.was_pose, u.pose, t), p, u.face)
			for i in 4:
				_flame_at((b[0] as Vector2).lerp(b[1], 0.3 + 0.2 * i), col, 2.0)
	for k in u.status:
		var col := Color("ff8a2a") if k == "burn" else Color("8ad04a")
		if int(time * 8.0) % 2 == 0:
			draw_rect(Rect2((p + Vector2(-2, -u.h * u.scale - 3)).round(), Vector2(1, 1)), col)
			draw_rect(Rect2((p + Vector2(2, -u.h * u.scale * 0.6)).round(), Vector2(1, 1)), col)


const GHOST := [Color("8a2a1e"), Color("5a1c15"), Color("36110d")]
## Legs through a swing: the front foot steps forward over the strike, the
## stance is held, then the back foot comes up over the last of the recovery.
func _swing_stance(c: Dictionary, sf: float) -> Dictionary:
	var a := -1.0
	var b := 0.0
	var total := 0.0
	for k in c["keys"]:
		if String(k[2]) == "s":
			if a < 0.0:
				a = total
			b = total + float(k[0])
		total += float(k[0])
	if a < 0.0:
		return {}
	var rest: float = minf(3.0, total - b)
	var fwd := smoothstep(a - 0.5, b, sf)  # front foot out
	var back := smoothstep(total - rest, total, sf)  # back foot up
	var k := fwd * (1.0 - back)
	var lift_f := sin(PI * clampf((sf - (a - 0.5)) / (b - a + 0.5), 0.0, 1.0))
	var lift_b := sin(PI * clampf((sf - (total - rest)) / maxf(rest, 0.01), 0.0, 1.0))
	return {
		"thigh_f": deg_to_rad(-34.0 * k - 30.0 * lift_f),
		"shin_f": deg_to_rad(14.0 * k + 50.0 * lift_f),
		"thigh_b": deg_to_rad(28.0 * k - 30.0 * lift_b),
		"shin_b": deg_to_rad(8.0 * k + 45.0 * lift_b),
		"torso": deg_to_rad(6.0 * k),
	}


const RUN_STRIDE := 6.0  # steps for one leg to come through when running


## One leg at stride phase ph: on the ground it sweeps back nearly straight;
## coming forward the knee lifts and the foot clears the ground.
static func _gait(ph: float, swing: float, knee: float) -> Array:
	var lift := maxf(0.0, -cos(ph))
	return [swing * sin(ph) - lift * swing, knee * lift + 0.1 * (1.0 - lift)]


## Leg angles in the air: pushing off (back leg trailing), tucked over the
## top, reaching down to land; blended by vy (px a step, minus up).
const JUMP_KEYS := [
	[-7.0, {"thigh_f": -60.0, "shin_f": 75.0, "thigh_b": 30.0, "shin_b": 15.0}],
	[-2.5, {"thigh_f": -70.0, "shin_f": 100.0, "thigh_b": -15.0, "shin_b": 85.0}],
	[1.0, {"thigh_f": -55.0, "shin_f": 95.0, "thigh_b": -35.0, "shin_b": 95.0}],
	[5.0, {"thigh_f": -25.0, "shin_f": 25.0, "thigh_b": 0.0, "shin_b": 40.0}],
]


static func _jump_legs(vy: float) -> Dictionary:
	var a: Array = JUMP_KEYS[0]
	var b: Array = JUMP_KEYS[0]
	for i in JUMP_KEYS.size():
		b = JUMP_KEYS[i]
		if vy <= float(b[0]):
			break
		a = b
	var k := 0.0 if float(b[0]) == float(a[0]) else clampf((vy - float(a[0])) / (float(b[0]) - float(a[0])), 0.0, 1.0)
	var out := {}
	for n in a[1]:
		out[n] = deg_to_rad(lerpf(float(a[1][n]), float(b[1][n]), k))
	return out


## How far the hip sits below standing, with these leg angles.
static func _hip_drop(rot: Dictionary) -> float:
	var reach := 0.0
	for s in ["_f", "_b"]:
		var t: float = rot.get("thigh" + s, 0.0)
		var k: float = rot.get("shin" + s, 0.0)
		reach = maxf(reach, 5.0 * cos(t) + 5.2 * cos(t + k))
	return 10.2 - reach


func _shots() -> void:
	for s in sim.shots:
		var p: Vector2 = (s.was as Vector2).lerp(s.pos, t)
		var d: Vector2 = (s.vel as Vector2).normalized()
		match String(s.kind):
			"arrow", "foe arrow":
				draw_line((p - d * 6).round(), p.round(), Color("c8a878"), 1.0)
				draw_rect(Rect2(p.round() - Vector2(1, 1), Vector2(2, 2)), Color("d7dbe2"))
			"bolt":
				draw_rect(Rect2(p.round() - Vector2(2, 2), Vector2(4, 4)), Color("8ab0ff"))
				draw_rect(Rect2(p.round() - Vector2(1, 1), Vector2(2, 2)), Color("e8f0ff"))
				draw_line((p - d * 6).round(), p.round(), Color(0.5, 0.7, 1.0, 0.6), 1.0)
			"fire":
				_flame_at(p + Vector2(0, 2), Color("ff8a2a"), 4.0)
			"poison":
				draw_rect(Rect2(p.round() - Vector2(2, 2), Vector2(4, 4)), Color("6aa03a"))
				draw_rect(Rect2(p.round() - Vector2(1, 1), Vector2(1, 1)), Color("c8f08a"))
