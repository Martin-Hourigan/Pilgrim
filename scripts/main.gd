extends Node
## SHADOW: the menu, the game, settings, and the phone update. mode: "menu",
## "game". The game is drawn at 384x216 in a SubViewport (shadow_view.gd)
## and shown scaled up through shaders/light.gdshader; the buttons, cards
## and bars are drawn over it at the screen's own size.
##
## Keys: A/D walk, W or Space jump, S drop through a ledge, Shift roll, F
## guard, R flask, Q wait, B flame on the blade, E rest, 1-5 cards, Esc
## settings; click (or tap) the picture to attack toward that point.

const Update = preload("res://scripts/update.gd")
const Updater = preload("res://scripts/updater.gd")
const Shadow = preload("res://scripts/shadow.gd")
const ShadowView = preload("res://scripts/shadow_view.gd")
const SAVE := "user://shadow.json"
const ORIENTS := ["auto", "portrait", "landscape"]
const TITLE := "SHADOW"
const STEP_T := 0.07  # s a step takes on screen
const WANT_T := 0.6  # s a press is kept, if he's busy, to happen once he can

const INK := Color("f1ead9")
const DIM := Color("a39c98")
const GOLD := Color("ffc766")
const RED := Color("c0392b")
const PANEL := Color(0.07, 0.065, 0.1, 0.85)
const EDGE := Color("6a5f66")

var mode := "menu"
var orient := "landscape"
var settings := false
var keep := true  # (off in tests: nothing saved)

var ui: Control
var updater: Node
var font: Font
var buttons: Array = []  # [rect, callable], as last drawn

var sim = null
var view: Node2D
var port: SubViewport
var screen: TextureRect
var acc := 0.0
var wanted := Callable()
var wanted_t := 0.0
var picked := -1  # the aimed card picked, waiting for a point
var fingers := {}  # touch index -> -1 / 1 (holding walk)
var keys_hold := 0
var was_h := 0  # the walk held last frame
var owed := 0  # a walk press that hasn't had its step yet: -1 / 1
var told := ""
var told_t := 0.0
var died_t := 0.0
var slain_boss := false


func _ready() -> void:
	keep = DisplayServer.get_name() != "headless"
	_load()
	_turn()
	RenderingServer.set_default_clear_color(Color("05040a"))
	var back_layer := CanvasLayer.new()
	add_child(back_layer)
	port = SubViewport.new()
	port.size = Vector2i(ShadowView.W, ShadowView.H)
	port.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(port)
	view = ShadowView.new()
	port.add_child(view)
	screen = TextureRect.new()
	screen.texture = port.get_texture()
	screen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	screen.stretch_mode = TextureRect.STRETCH_SCALE
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/light.gdshader")
	screen.material = mat
	screen.visible = false
	back_layer.add_child(screen)
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	ui = Control.new()
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui)
	ui.draw.connect(_paint)
	font = ThemeDB.fallback_font
	updater = Updater.new()
	add_child(updater)
	if "--play" in OS.get_cmdline_args():
		play()


func vs() -> Vector2:
	return get_viewport().get_visible_rect().size


## One step of UI size: the short side is 360 of them.
func u(x: float) -> float:
	return x * minf(vs().x, vs().y) / 360.0


## What's clear of notches and rounded corners.
func safe() -> Rect2:
	var r := Rect2(Vector2.ZERO, vs())
	if OS.has_feature("mobile"):
		var s := Rect2(DisplayServer.get_display_safe_area())
		if s.size.x > 0.0 and s.size.y > 0.0:
			r = r.intersection(s)
	return r.grow(-u(8))


func _turn() -> void:
	if OS.has_feature("mobile"):
		DisplayServer.screen_set_orientation({"auto": DisplayServer.SCREEN_SENSOR, "portrait": DisplayServer.SCREEN_SENSOR_PORTRAIT,
			"landscape": DisplayServer.SCREEN_SENSOR_LANDSCAPE}[orient])


# ── The game ─────────────────────────────────────────────────────────────────

func play() -> void:
	mode = "game"
	settings = false
	sim = Shadow.new(randi())
	view.sim = sim
	view.bits.clear()
	screen.visible = true
	acc = 0.0
	picked = -1
	fingers.clear()
	slain_boss = sim.boss_slain
	_see()


func quit_game() -> void:
	mode = "menu"
	settings = false
	screen.visible = false
	sim = null
	view.sim = null


## Where the game's picture sits on the screen: [corner, scale].
func fit() -> Array:
	var k := minf(vs().x / ShadowView.W, vs().y / ShadowView.H)
	var size := Vector2(ShadowView.W, ShadowView.H) * k
	return [(vs() - size) / 2.0, k]


## A point on the screen, in the world.
func to_world(p: Vector2) -> Vector2:
	var f := fit()
	return (p - f[0]) / float(f[1]) + view.cam


## Something he's asked to do: now if he can, else kept a moment.
func want(f: Callable) -> void:
	if sim == null or not sim.hero.alive():
		return
	if not f.call():
		wanted = f
		wanted_t = WANT_T


func _process(dt: float) -> void:
	ui.queue_redraw()
	told_t -= dt
	if mode != "game" or sim == null:
		return
	var f := fit()
	screen.position = f[0]
	screen.size = Vector2(ShadowView.W, ShadowView.H) * float(f[1])
	if settings:
		return
	var h := keys_hold
	for k in fingers:
		h = fingers[k]
	if h != 0 and h != was_h:
		owed = h  # a fresh press always gets one step, however short
		if not sim.busy():
			acc = 0.0
	was_h = h
	if h == 0 and owed != 0:
		h = owed
	sim.hold = h if sim.hero.alive() else 0
	if wanted.is_valid():
		wanted_t -= dt
		if wanted_t <= 0.0:
			wanted = Callable()
		elif sim.idle() and wanted.call():
			wanted = Callable()
	if sim.busy():
		acc += dt
		while acc >= STEP_T:
			acc -= STEP_T
			var walked: bool = sim.idle() or sim.hero.air
			sim.step()
			if walked:
				owed = 0
			_see()
			if not sim.busy():
				acc = 0.0
				break
		view.t = clampf(acc / STEP_T, 0.0, 1.0) if sim.busy() else 1.0
	else:
		view.t = 1.0
	if not sim.hero.alive():
		died_t += dt
	var mat: ShaderMaterial = screen.material
	var ls: Array = view.lights()
	var packed: Array = []
	for l in ls:
		packed.append(Vector4(l[0].x, l[0].y, l[1], l[2]))
	while packed.size() < 8:
		packed.append(Vector4.ZERO)
	mat.set_shader_parameter("lights", packed)
	mat.set_shader_parameter("count", ls.size())
	mat.set_shader_parameter("cam", view.cam)


func _see() -> void:
	for e in sim.events:
		view.saw(e)
		match e.what:
			"died":
				died_t = 0.0
			"boss slain":
				told = "BOSS SLAIN"
				told_t = 3.0
			"door":
				told = "THE KNIGHT"
				told_t = 2.0
			"rest":
				told = "RESTED"
				told_t = 1.2
	sim.events.clear()


func _rest() -> void:
	if sim and (sim.near_rest() or not sim.hero.alive()):
		sim.rest()
		_see()
		picked = -1


## A press on the picture: the picked card, the held flame, or ATTACK, toward
## that point.
func _aim_at(p: Vector2) -> void:
	if not sim.hero.alive():
		if died_t > 1.0:
			_rest()
		return
	var w := to_world(p)
	if picked >= 0 and picked < sim.hand.size():
		var i := picked
		picked = -1
		want(func() -> bool: return sim.use_aimed(i, w))
	elif sim.flame != "":
		var k: String = sim.flame
		want(func() -> bool: return sim.loose(k, w))
	else:
		want(func() -> bool: return sim.attack(w))


func _card(i: int) -> void:
	if i >= sim.hand.size():
		return
	if Shadow.CARDS[sim.hand[i]].get("aim", false):
		picked = -1 if picked == i else i
	else:
		picked = -1
		want(func() -> bool: return sim.play(i))


# ── What's pressed ───────────────────────────────────────────────────────────

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey:
		_key(e)
		return
	if e is InputEventScreenDrag and mode == "game":
		if fingers.has(e.index):
			var d := _pad_dir(e.position)
			if d != 0:
				fingers[e.index] = d
		return
	if not e is InputEventScreenTouch:
		return
	if not e.pressed:
		fingers.erase(e.index)
		return
	for i in range(buttons.size() - 1, -1, -1):
		if (buttons[i][0] as Rect2).has_point(e.position):
			(buttons[i][1] as Callable).call()
			return
	if mode == "game" and not settings:
		var d := _pad_dir(e.position)
		if d != 0:
			fingers[e.index] = d
			return
		_aim_at(e.position)


func _key(e: InputEventKey) -> void:
	var on := e.pressed
	if e.keycode in [KEY_A, KEY_LEFT, KEY_D, KEY_RIGHT]:
		var l := Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)
		var r := Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)
		keys_hold = (1 if r else 0) - (1 if l else 0)
		return
	if not on or e.echo:
		return
	if e.keycode == KEY_ESCAPE:
		settings = not settings
		return
	if mode != "game" or settings or sim == null:
		return
	match e.keycode:
		KEY_W, KEY_UP, KEY_SPACE:
			want(sim.jump)
		KEY_S, KEY_DOWN:
			want(sim.drop_down)
		KEY_SHIFT:
			want(func() -> bool: return sim.roll(sim.hold))
		KEY_F:
			sim.toggle_guard()
		KEY_R:
			want(sim.drink)
		KEY_Q:
			want(sim.wait)
		KEY_B:
			want(sim.coat_blade)
		KEY_E:
			_rest()
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
			_card(e.keycode - KEY_1)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		settings = not settings
	elif what == NOTIFICATION_APPLICATION_PAUSED and mode == "game":
		settings = true


# ── The controls' places ─────────────────────────────────────────────────────

const PAD := ["left", "right", "jump", "drop"]


## Walk, jump and drop, bottom left.
func pad_rect(what: String) -> Rect2:
	var s := safe()
	var b := u(52)
	var g := u(5)
	var o := Vector2(s.position.x, s.end.y - b)
	match what:
		"left":
			return Rect2(o, Vector2(b, b))
		"drop":
			return Rect2(o + Vector2(b + g, b * 0.45), Vector2(b, b * 0.55))
		"right":
			return Rect2(o + Vector2(2 * (b + g), 0), Vector2(b, b))
		"jump":
			return Rect2(o + Vector2(b + g, -b * 0.7), Vector2(b, b * 1.1))
	return Rect2()


func _pad_dir(p: Vector2) -> int:
	var l := pad_rect("left").grow(u(6))
	var r := pad_rect("right").grow(u(6))
	if l.has_point(p):
		return -1
	if r.has_point(p):
		return 1
	return 0


const ACTS := [["attack", "ATTACK"], ["roll", "ROLL"], ["guard", "GUARD"], ["flask", "FLASK"], ["wait", "WAIT"], ["extra", ""]]


## The action buttons, bottom right, two across.
func act_rect(i: int) -> Rect2:
	var s := safe()
	var bw := u(70)
	var bh := u(34)
	var g := u(5)
	var col := i % 2
	var row := i / 2
	return Rect2(Vector2(s.end.x - 2 * bw - g + col * (bw + g), s.end.y - 3 * bh - 2 * g + row * (bh + g)), Vector2(bw, bh))


func card_rect(i: int) -> Rect2:
	var s := safe()
	var cw := u(62)
	var ch := u(40)
	var g := u(4)
	return Rect2(Vector2(s.end.x - (Shadow.HAND_MAX - i) * (cw + g), s.position.y + (u(-6) if picked == i else 0.0)), Vector2(cw, ch))


# ── Drawn over the picture ───────────────────────────────────────────────────

func _paint() -> void:
	buttons.clear()
	if mode == "game" and sim != null:
		_game_page()
	else:
		_menu_page()
	if settings:
		_settings_page()


func _text(p: Vector2, t: String, size: float, c := INK, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	var s := int(u(size))
	ui.draw_string_outline(font, p + Vector2(0, u(size) * 0.8), t, align, w, s, int(u(3)), Color(0.03, 0.03, 0.06, 0.8))
	ui.draw_string(font, p + Vector2(0, u(size) * 0.8), t, align, w, s, c)


func _panel(r: Rect2, edge := EDGE, fill := PANEL) -> void:
	ui.draw_rect(r, fill)
	ui.draw_rect(r, edge, false, maxf(1.0, u(1.5)))


func _button(r: Rect2, t: String, do: Callable, loud := false, size := 16.0) -> void:
	_panel(r, GOLD if loud else EDGE, Color(0.36, 0.17, 0.1, 0.9) if loud else PANEL)
	_text(Vector2(r.position.x, r.get_center().y - u(size) * 0.45), t, size, INK if not loud else Color("fff3d6"), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	buttons.append([r, do])


func _bar(r: Rect2, k: float, c: Color) -> void:
	ui.draw_rect(r.grow(u(1)), Color(0.03, 0.03, 0.05, 0.9))
	ui.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(k, 0.0, 1.0), r.size.y)), c)


func _menu_page() -> void:
	var s := safe()
	_text(s.position, TITLE, 30, GOLD)
	_text(s.position + Vector2(0, u(34)), "v" + Update.current(), 11, DIM)
	_button(Rect2(s.end.x - u(88), s.position.y, u(88), u(30)), "SETTINGS", func(): settings = true, false, 12)
	if updater.state in ["new", "downloading", "ready", "download_failed"]:
		_button(Rect2(s.end.x - u(150), s.position.y + u(36), u(150), u(30)), updater.label(), updater.tap, true, 12)
	var w := minf(s.size.x, u(300))
	_button(Rect2(s.get_center().x - w / 2, s.end.y - u(64), w, u(56)), "PLAY", play, true, 20)


func _game_page() -> void:
	var s := safe()
	var hero = sim.hero
	# health, stamina, flasks, what's in hand
	_bar(Rect2(s.position, Vector2(u(150), u(7))), hero.hp / hero.most, RED)
	_bar(Rect2(s.position + Vector2(0, u(11)), Vector2(u(120), u(5))), hero.st / Shadow.HERO.stamina, Color("6fae4a"))
	var line: String = Shadow.WEAPONS[sim.weapon].name
	if sim.swings > 0:
		line += " x%d" % sim.swings
	if sim.blocks > 0:
		line += "   SHIELD x%d" % sim.blocks
	if sim.flame != "":
		line += "   " + sim.flame.to_upper() + " IN HAND"
	if sim.coat != "":
		line += "   " + sim.coat.to_upper() + " BLADE x%d" % sim.coat_hits
	if sim.guard:
		line += "   GUARD"
	_text(s.position + Vector2(0, u(20)), line, 10, INK)
	# the boss
	var b = sim.boss()
	if b and b.aware and b.alive():
		var bw := minf(s.size.x * 0.5, u(260))
		_text(Vector2(s.get_center().x - bw / 2, s.end.y - u(40)), "THE KNIGHT", 11, INK)
		_bar(Rect2(Vector2(s.get_center().x - bw / 2, s.end.y - u(26)), Vector2(bw, u(6))), b.hp / b.most, RED)
	# cards
	for i in Shadow.HAND_MAX:
		var r := card_rect(i)
		if i < sim.hand.size():
			var c: Dictionary = Shadow.CARDS[sim.hand[i]]
			var edge := GOLD if picked == i else EDGE
			_panel(r, edge, Color(0.12, 0.1, 0.09, 0.92))
			_text(r.position + Vector2(u(3), u(3)), str(i + 1), 8, DIM)
			_text(Vector2(r.position.x, r.get_center().y - u(5)), c.name, 10, INK, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
			var ii := i
			buttons.append([r, func(): _card(ii)])
		else:
			ui.draw_rect(r, Color(1, 1, 1, 0.04), false, 1.0)
	_text(Vector2(s.end.x - u(200), s.position.y + u(44)), "DECK %d   USED %d" % [sim.deck.size(), sim.used.size()], 8, DIM)
	# the pad
	for what in PAD:
		var r := pad_rect(what)
		var held: bool = (what == "left" and sim.hold < 0) or (what == "right" and sim.hold > 0)
		_panel(r, GOLD if held else EDGE, Color(0.07, 0.065, 0.1, 0.55))
		var c := r.get_center()
		var k := r.size.x * 0.22
		match what:
			"left":
				ui.draw_colored_polygon(PackedVector2Array([c + Vector2(-k, 0), c + Vector2(k * 0.7, -k), c + Vector2(k * 0.7, k)]), INK)
			"right":
				ui.draw_colored_polygon(PackedVector2Array([c + Vector2(k, 0), c + Vector2(-k * 0.7, -k), c + Vector2(-k * 0.7, k)]), INK)
			"jump":
				ui.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -k), c + Vector2(-k, k * 0.7), c + Vector2(k, k * 0.7)]), INK)
				buttons.append([r, func(): want(sim.jump)])
			"drop":
				ui.draw_colored_polygon(PackedVector2Array([c + Vector2(0, k * 0.5), c + Vector2(-k * 0.6, -k * 0.3), c + Vector2(k * 0.6, -k * 0.3)]), DIM)
				buttons.append([r, func(): want(sim.drop_down)])
	# the actions
	for i in ACTS.size():
		var r := act_rect(i)
		match ACTS[i][0]:
			"attack":
				_button(r, "ATTACK", func(): _aim_at(_ahead_point()), false, 12)
			"roll":
				_button(r, "ROLL", func(): want(func() -> bool: return sim.roll(sim.hold)), false, 12)
			"guard":
				_button(r, "GUARD", sim.toggle_guard, sim.guard, 12)
			"flask":
				_button(r, "FLASK %d" % sim.flasks, func(): want(sim.drink), false, 12)
			"wait":
				_button(r, "WAIT", func(): want(sim.wait), false, 12)
			"extra":
				if sim.near_rest():
					_button(r, "REST", _rest, true, 12)
				elif sim.flame != "":
					_button(r, "BLADE", func(): want(sim.coat_blade), true, 12)
	_button(Rect2(Vector2(s.position.x + u(158), s.position.y), Vector2(u(30), u(24))), "II", func(): settings = true, false, 11)
	if told_t > 0.0:
		var c := GOLD
		c.a = clampf(told_t * 2.0, 0.0, 1.0)
		_text(Vector2(s.position.x, s.position.y + s.size.y * 0.3), told, 24, c, HORIZONTAL_ALIGNMENT_CENTER, s.size.x)
	if not hero.alive() and died_t > 0.6:
		ui.draw_rect(Rect2(Vector2.ZERO, vs()), Color(0, 0, 0, clampf((died_t - 0.6) * 0.8, 0.0, 0.6)))
		_text(Vector2(0, vs().y * 0.38), "YOU DIED", 34, Color("b8322a"), HORIZONTAL_ALIGNMENT_CENTER, vs().x)
		if died_t > 1.0:
			_text(Vector2(0, vs().y * 0.52), "tap to rise at the fire", 12, DIM, HORIZONTAL_ALIGNMENT_CENTER, vs().x)


## Straight ahead of him, for the ATTACK button.
func _ahead_point() -> Vector2:
	var f := fit()
	var w: Vector2 = sim.shoulder(sim.hero) + Vector2(40 * sim.hero.face, 0)
	return (w - view.cam) * float(f[1]) + f[0]


func _settings_page() -> void:
	buttons.clear()
	ui.draw_rect(Rect2(Vector2.ZERO, vs()), Color(0, 0, 0, 0.6))
	var s := safe()
	var r := Rect2(s.get_center() - Vector2(u(160), u(115)), Vector2(u(320), u(230)))
	_panel(r)
	_text(r.position + Vector2(u(14), u(14)), "SCREEN", 15, DIM)
	for i in 3:
		var b := Rect2(r.position + Vector2(u(14) + i * u(99), u(38)), Vector2(u(94), u(42)))
		var o: String = ORIENTS[i]
		_button(b, o.to_upper(), func():
			orient = o
			_turn()
			_save(), orient == o, 12)
	_button(Rect2(r.position + Vector2(u(14), u(98)), Vector2(u(292), u(42))), updater.label(), updater.tap, updater.state in ["new", "ready"], 14)
	if mode == "game":
		_button(Rect2(r.position + Vector2(u(14), u(172)), Vector2(u(140), u(44))), "MAIN MENU", quit_game, false, 14)
		_button(Rect2(r.position + Vector2(u(166), u(172)), Vector2(u(140), u(44))), "CARRY ON", func(): settings = false, true, 14)
	else:
		_button(Rect2(r.position + Vector2(u(14), u(172)), Vector2(u(292), u(44))), "DONE", func(): settings = false, true, 16)


func _save() -> void:
	if not keep:
		return
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"orient": orient}))


func _load() -> void:
	if not keep or not FileAccess.file_exists(SAVE):
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	if typeof(d) == TYPE_DICTIONARY and d.get("orient", "") in ORIENTS:
		orient = d.orient
