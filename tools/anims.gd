extends SceneTree
## Every attack side by side on plain floors, looping, aimed straight ahead,
## drawn the way the game draws them (no lighting), 3x. ROWS says who's in it.
##   godot --path . --resolution 1152x648 --script res://tools/anims.gd   (or anims.bat)
## Or GIF pictures (two a step, 1x) for tools/previews/gif.py <folder> <name>.gif 3:
##   godot --path . --script res://tools/anims.gd -- <folder>

const Shadow = preload("res://scripts/shadow.gd")
const ShadowView = preload("res://scripts/shadow_view.gd")
const STAGE := Rect2(860, 0, 384, 216)  # in the world: the bottom floor on the knight's arena floor, so arrows fly
const PAUSE := 6  # steps standing between attacks
const STEP_T := 0.07
const HERO_RIG := "res://art/skeleton.rig.json"
## [floor y (from the stage's top), [[label, who, weapon, move, heavy], ...]]; who:
## "hero" (his puppet) or a FOES kind; move "draw" = the archer's.
const ROWS := [
	[62, [["SWIPE", "hero", "sword", "sword swipe", false], ["STAB", "hero", "sword", "sword stab", false],
		["CHOP", "hero", "sword", "sword chop", true], ["SPEAR", "hero", "spear", "spear stab", false],
		["LUNGE", "hero", "spear", "spear lunge", true]]],
	[124, [["GS CHOP", "hero", "greatsword", "greatsword chop", false], ["CHARGED", "hero", "greatsword", "greatsword charged", true],
		["GS STAB", "hero", "greatsword", "greatsword stab", false], ["SOLDIER", "soldier", "", "sword swipe", false],
		["SOLDIER", "soldier", "", "sword stab", false]]],
	[200, [["ARCHER", "archer", "", "draw", false], ["CHOP", "boss", "", "greatsword chop", false],
		["CHARGED", "boss", "", "greatsword charged", true], ["STAB", "boss", "", "greatsword stab", false],
		["LOW", "boss", "", "greatsword low", false]]],
]

var s
var view
var vp: SubViewport
var units: Array = []  # [unit, move, heavy, steps to wait]
var acc := 0.0
var out := ""
var n := 0


func _initialize() -> void:
	s = Shadow.new(1)
	s.foes.clear()
	s.hero.pos = Vector2(-500, -500)  # (out of the way)
	s.hero.was = s.hero.pos
	vp = SubViewport.new()
	vp.size = Vector2i(STAGE.size)
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	view = ShadowView.new()
	view.sim = s
	view.stage = STAGE
	for row in ROWS:
		var list: Array = row[1]
		for i in list.size():
			var e: Array = list[i]
			var x := STAGE.position.x + 18.0 + i * (STAGE.size.x - 40.0) / (list.size() - 1) - (14.0 if e[1] == "boss" else 0.0)
			var u = _unit(String(e[1]), String(e[2]), Vector2(x, STAGE.position.y + float(row[0])))
			units.append([u, String(e[3]), bool(e[4]), 2])
			view.names[u] = e[0]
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


func _unit(who: String, gear: String, at: Vector2):
	var u = Shadow.Unit.new()
	var kind := "soldier" if who == "hero" else who
	var d: Dictionary = Shadow.FOES[kind]
	u.kind = kind
	u.rig = HERO_RIG if who == "hero" else d.rig
	u.gear = gear
	u.w = d.w
	u.h = 20.0 if who == "hero" else d.h
	u.scale = d.scale
	u.most = 999.0
	u.hp = u.most
	u.pos = at
	u.was = at
	u.home = at
	u.face = 1
	u.pose = s.hold_of(u)
	u.was_pose = u.pose
	s.foes.append(u)
	return u


## One step: each starts its attack again once it's stood a while, and goes
## back to its place after.
func _step() -> void:
	for r in units:
		var u = r[0]
		u.was = u.pos
		u.was_pose = u.pose
		if u.cur.is_empty():
			if u.pos != u.home:
				u.pos = u.home
				u.was = u.home
			if r[3] > 0:
				r[3] -= 1
			else:
				r[3] = PAUSE
				if r[1] == "draw":
					u.cur = {"k": "draw", "s": 0, "n": int(Shadow.FOES.archer.draw), "aim": 0.0}
				else:
					s.start_move(u, r[1], 0.0, 1.0, r[2])
		s._act(u)
	for sh in s.shots.duplicate():
		sh.was = sh.pos
	s._fly()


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
	for i in 44:
		_step()
		for t in [0.5, 1.0]:
			view.t = t
			view.queue_redraw()
			await process_frame
			await RenderingServer.frame_post_draw
			vp.get_texture().get_image().save_png("%s/%03d.png" % [out, n])
			n += 1
	quit()
