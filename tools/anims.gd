extends SceneTree
## The attacks side by side on a plain floor, looping, aimed straight ahead:
## the hero's sword, the soldier, the archer and the knight's three moves.
## Drawn the way the game draws them (no lighting), 3x.
##   godot --path . --resolution 1440x390 --script res://tools/anims.gd
## Or GIF pictures (two a step, 1x) for tools/previews/gif.py <folder> <name>.gif 3:
##   godot --path . --script res://tools/anims.gd -- <folder>

const Shadow = preload("res://scripts/shadow.gd")
const ShadowView = preload("res://scripts/shadow_view.gd")
const STAGE := Rect2(860, 86, 480, 130)  # in the world: its floor on the knight's arena floor, so arrows fly
const PAUSE := 6  # steps standing between attacks
const STEP_T := 0.07

var s
var view
var vp: SubViewport
var rows: Array = []  # [unit, what, steps to wait]
var acc := 0.0
var out := ""
var n := 0


func _initialize() -> void:
	s = Shadow.new(1)
	s.foes.clear()
	var y := STAGE.end.y - 16.0
	s.hero.pos = Vector2(STAGE.position.x + 26, y)
	s.hero.face = 1
	rows.append([s.hero, "sword", 0])
	_add("soldier", "soldier", 88, y)
	_add("archer", "archer", 150, y)
	_add("boss", "sweep", 230, y)
	_add("boss", "overhead", 320, y)
	_add("boss", "low", 410, y)
	for r in rows:
		r[0].was = r[0].pos
	vp = SubViewport.new()
	vp.size = Vector2i(STAGE.size)
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	view = ShadowView.new()
	view.sim = s
	view.stage = STAGE
	for r in rows:
		view.names[r[0]] = "SWORD" if r[0] == s.hero else String(r[1]).to_upper()
	vp.add_child(view)
	var tr := TextureRect.new()
	tr.texture = vp.get_texture()
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(tr)
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
		DirAccess.make_dir_recursive_absolute(out)
		_pictures.call_deferred()


func _add(kind: String, what: String, x: float, y: float) -> void:
	var u = Shadow.Unit.new()
	var d: Dictionary = Shadow.FOES[kind]
	u.kind = kind
	u.rig = d.rig
	u.w = d.w
	u.h = d.h
	u.scale = d.scale
	u.most = d.hp
	u.hp = u.most
	u.pos = Vector2(STAGE.position.x + x, y)
	u.face = 1
	u.arm = d.rest
	u.was_arm = u.arm
	s.foes.append(u)
	rows.append([u, what, PAUSE])


## One step: each one starts its attack again once it's stood a while.
func _step() -> void:
	for r in rows:
		var u = r[0]
		u.was = u.pos
		u.was_arm = u.arm
		u.was_grip = u.grip
		if u.cur.is_empty():
			if r[2] > 0:
				r[2] -= 1
			else:
				r[2] = PAUSE
				_start(u, String(r[1]))
		s._act(u)
		u.pos = u.was  # (stays put: no lunges walking it off)
	for sh in s.shots.duplicate():
		sh.was = sh.pos
	s._fly()
	s.hero.hp = s.hero.most
	s.hero.st = Shadow.HERO.stamina
	s.hero.hurt = 0


func _start(u, what: String) -> void:
	if u == s.hero:
		s.attack(u.pos + Vector2(80, -17), false)
		return
	var d: Dictionary = Shadow.FOES[u.kind]
	match what:
		"soldier":
			s._foe_swing(u, 0.0, [-60.0, 50.0], int(d.wind), int(d.act), int(d.rec), float(d.dmg))
		"archer":
			u.cur = {"k": "draw", "s": 0, "n": int(d.draw), "aim": 0.0}
		_:
			var mv: Dictionary = d.moves[what]
			s._foe_swing(u, 0.0, mv.arc, int(mv.wind), int(mv.act), int(mv.rec), float(d.dmg), what)


func _process(dt: float) -> bool:
	if out != "":
		return false
	acc += dt
	while acc >= STEP_T:
		acc -= STEP_T
		_step()
	view.t = acc / STEP_T
	return false


func _pictures() -> void:
	for i in 40:
		_step()
		for t in [0.5, 1.0]:
			view.t = t
			view.queue_redraw()
			await process_frame
			await RenderingServer.frame_post_draw
			vp.get_texture().get_image().save_png("%s/%03d.png" % [out, n])
			n += 1
	quit()
