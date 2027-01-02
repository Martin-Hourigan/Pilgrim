extends Node
## SHADOW: the menu, the game, settings, and the phone update. mode: "menu",
## "game". The game is drawn 216 px tall (as wide as there's room for) in a
## SubViewport (shadow_view.gd), scaled up by whole pixels through
## shaders/light.gdshader, between two columns (as Pack-hero): the left one
## the bars and the commands, the right one the cards.
##
## Commands (Pack-hero's way): pick one (MOVE, JUMP, DASH, ATTACK, THROW, or
## an aimed card) and it's the tool; the picture shows what it would do
## where you point, and doing it there does it. On the phone a tap aims and
## a second tap on the same spot does it; with the mouse, a click. The tool
## stays picked. GUARD, FLASK, WAIT, BLADE, REST and the other cards just
## happen. Keys: W MOVE, J JUMP, R DASH, E ATTACK, V THROW, F GUARD, T FLASK,
## Space WAIT, B BLADE, Z REST, 1-5 cards, A/D (arrows) a step each way,
## S drop through a ledge, Esc settings.

const Update = preload("res://scripts/update.gd")
const Updater = preload("res://scripts/updater.gd")
const Shadow = preload("res://scripts/shadow.gd")
const ShadowView = preload("res://scripts/shadow_view.gd")
const SAVE := "user://shadow.json"
const ORIENTS := ["auto", "portrait", "landscape"]
const TITLE := "SHADOW"
const STEP_T := 0.07  # s a step takes on screen
const WANT_T := 0.6  # s a press is kept, if he's busy, to happen once he can

# Pack-hero's colours
const INK := Color("e8e2d0")
const DIM := Color("6a655c")
const GOLD := Color("9fc862")  # picked, lit (Pack-hero's green)
const RED := Color("d9784a")
const PANEL := Color("000000")
const EDGE := Color("222a18")
const FRAME := Color("46562f")
const CARD := Color("1a2114")
const CARD_PIC := Color("12170d")
const SAME_TAP := 10.0  # world px: a second tap this near the aim does it

var mode := "menu"
var orient := "landscape"
var settings := false
var keep := true  # (off in tests: nothing saved)

var ui: Control
var updater: Node
var font: Font  # the one in use (null: the pixel font)
var fonts := {}  # FONTS' key -> its font, unsmoothed
## SETTINGS' FONT: a key in FONTS, or "" for the pixel font.
var font_k := "metamorphous"
## The fonts: cap is how much of the size a capital's height is (sized so capitals come out alike).
const FONTS := {
	"metamorphous": {"file": "res://fonts/Metamorphous-Regular.ttf", "cap": 0.75},
	"eagle lake": {"file": "res://fonts/EagleLake-Regular.ttf", "cap": 0.77},
	"grenze": {"file": "res://fonts/Grenze.ttf", "cap": 0.61},
}
const FONT_SHOWS := [["", "Pixel"], ["eagle lake", "Eagle Lake"], ["grenze", "Grenze"], ["metamorphous", "Metamorphous"]]
# The pixel font: 3x5 glyphs, rows top to bottom, "#" lit (M and W 5 wide).
const GLYPHS := {
	"A": ".#.#.#####.##.#", "B": "##.#.###.#.###.", "C": ".###..#..#...##", "D": "##.#.##.##.###.",
	"E": "####..##.#..###", "F": "####..##.#..#..", "G": ".###..#.##.#.##", "H": "#.##.#####.##.#",
	"I": "###.#..#..#.###", "J": "..#..#..##.#.#.", "K": "#.##.###.#.##.#", "L": "#..#..#..#..###",
	"M": "#.########.##.#", "N": "##.#.##.##.##.#", "O": ".#.#.##.##.#.#.", "P": "##.#.###.#..#..",
	"Q": ".#.#.##.###..##", "R": "##.#.###.#.##.#", "S": ".###...#...###.", "T": "###.#..#..#..#.",
	"U": "#.##.##.##.####", "V": "#.##.##.##.#.#.", "W": "#.##.########.#", "X": "#.##.#.#.#.##.#",
	"Y": "#.##.#.#..#..#.", "Z": "###..#.#.#..###", "0": "####.##.##.####", "1": ".#.##..#..#.###",
	"2": "##...#.#.#..###", "3": "##...#.#...###.", "4": "#.##.####..#..#", "5": "####..##...###.",
	"6": ".###..####.####", "7": "###..#.#..#..#.", "8": "####.#####.####", "9": "####.####..###.",
	".": ".............#.", ":": "....#.....#....", "-": "......###......", "/": "..#..#.#.#..#..",
	"?": "##...#.#.....#.", ">": "#...#...#.#.#..", "<": "..#.#.#...#...#", "+": "....#.###.#....", " ": "...............",
	",": "..........#.#..", "'": ".#..#..........", "!": ".#..#..#.....#.", "(": "..#.#..#..#...#", ")": "#...#..#..#.#..",
}
const WIDE := {"M": "#...###.###.#.##...##...#", "W": "#...##...##.#.###.###...#"}
var buttons: Array = []  # [rect, callable], as last drawn

var sim = null
var view: Node2D
var port: SubViewport
var screen: TextureRect
var acc := 0.0
var wanted := Callable()
var wanted_t := 0.0
var symbols := true  # SETTINGS' BUTTONS: square symbol buttons in a grid (else a list of words)
var tool := "move"  # the picked command: move, jump, dash, attack, throw, card
var picked := -1  # the aimed card, when tool is "card"
var aim := Vector2.INF  # (phone) where the first tap aimed, in the world
var hover := Vector2.INF  # (mouse) where it points, in the world
var walk_to := INF  # MOVE: the x he's walking to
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
	# the fonts unsmoothed, drawn small and scaled up whole (chunky, as the game)
	for k in FONTS:
		var ff := (load(FONTS[k]["file"]) as FontFile).duplicate() as FontFile
		ff.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		ff.hinting = TextServer.HINTING_NONE
		ff.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		ff.generate_mipmaps = false
		fonts[k] = ff
	use_font(font_k)
	ui.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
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
	tool = "move"
	picked = -1
	aim = Vector2.INF
	walk_to = INF
	slain_boss = sim.boss_slain
	_see()


func quit_game() -> void:
	mode = "menu"
	settings = false
	screen.visible = false
	sim = null
	view.sim = null


var BARS_H: float:
	get: return 0.0 if landscape() else u(16)  # (portrait: health and stamina over the picture)


## Key letters on the buttons: not on a phone.
func show_keys() -> bool:
	return not OS.has_feature("mobile")


func landscape() -> bool:
	return vs().x >= vs().y


## The columns: [left, right] (in portrait: under the picture, side by side).
func columns() -> Array:
	var s := safe()
	if landscape():
		var cw := u(128)
		return [Rect2(s.position, Vector2(cw, s.size.y)), Rect2(Vector2(s.end.x - cw, s.position.y), Vector2(cw, s.size.y))]
	var top := s.position.y + BARS_H + s.size.y * 0.45
	var w := (s.size.x - u(6)) / 2.0
	return [Rect2(Vector2(s.position.x, top), Vector2(w, s.end.y - top)), Rect2(Vector2(s.position.x + w + u(6), top), Vector2(w, s.end.y - top))]


## Where the picture sits: [corner, scale (whole pixels), px across].
func fit() -> Array:
	var s := safe()
	var room: Rect2
	if landscape():
		var c := columns()
		var full := safe().grow(u(8))  # (the picture can go right to the top and bottom)
		room = Rect2(Vector2(c[0].end.x + u(6), full.position.y), Vector2(c[1].position.x - c[0].end.x - u(12), full.size.y))
	else:
		room = Rect2(s.position + Vector2(0, BARS_H), Vector2(s.size.x, s.size.y * 0.45 - u(6)))
	var k := maxi(1, floori(room.size.y / ShadowView.H))
	var w := clampi(floori(room.size.x / k), 120, 480)
	while w * k > room.size.x and k > 1:
		k -= 1
		w = clampi(floori(room.size.x / k), 120, 480)
	var size := Vector2(w, ShadowView.H) * k
	return [(room.position + (room.size - size) / 2.0).round(), k, w]


## A point on the screen, in the world.
func to_world(p: Vector2) -> Vector2:
	var f := fit()
	return (p - f[0]) / float(f[1]) + view.cam


func on_view(p: Vector2) -> bool:
	var f := fit()
	return Rect2(f[0], Vector2(f[2], ShadowView.H) * float(f[1])).has_point(p)


## Something he's asked to do: now if he can, else kept a moment.
func want(f: Callable) -> void:
	if sim == null or not sim.hero.alive():
		return
	walk_to = INF
	if not f.call():
		wanted = f
		wanted_t = WANT_T


func _process(dt: float) -> void:
	ui.queue_redraw()
	told_t -= dt
	if mode != "game" or sim == null:
		return
	var f := fit()
	if port.size.x != int(f[2]):
		port.size = Vector2i(int(f[2]), ShadowView.H)
		view.w = int(f[2])
	screen.position = f[0]
	screen.size = Vector2(f[2], ShadowView.H) * float(f[1])
	if settings:
		return
	var h := keys_hold
	if h != 0:
		walk_to = INF
	elif walk_to != INF:
		var dx: float = walk_to - sim.hero.pos.x
		h = 0 if absf(dx) < Shadow.HERO.walk * 0.5 else int(signf(dx))
		if h == 0:
			walk_to = INF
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
			var x0: float = sim.hero.pos.x
			sim.step()
			if walked:
				owed = 0
			if walk_to != INF and (absf(sim.hero.pos.x - x0) < 0.5 or _foe_starts()):
				walk_to = INF  # blocked, or something's coming: stop and choose again
				sim.hold = 0
			_see()
			if not sim.busy():
				acc = 0.0
				break
		view.t = clampf(acc / STEP_T, 0.0, 1.0) if sim.busy() else 1.0
	else:
		view.t = 1.0
	if not sim.hero.alive():
		died_t += dt
	_update_preview()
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
	mat.set_shader_parameter("view_px", Vector2(f[2], ShadowView.H))


## An enemy that's seen him just started an attack (a walk stops for it).
func _foe_starts() -> bool:
	for fo in sim.foes:
		if fo.alive() and fo.aware and String(fo.cur.get("k", "")) in ["swing", "draw"] and int(fo.cur.s) <= 1:
			return true
	return false


func _see() -> void:
	for e in sim.events:
		view.saw(e)
		match e.what:
			"died":
				died_t = 0.0
				walk_to = INF
			"boss slain":
				told = "Boss Slain"
				told_t = 3.0
			"door":
				told = "The Knight"
				told_t = 2.0
			"rest":
				told = "Rested"
				told_t = 1.2
	sim.events.clear()


func _rest() -> void:
	if sim and (sim.near_rest() or not sim.hero.alive()):
		sim.rest()
		_see()
		_pick("move")


# ── Commands ─────────────────────────────────────────────────────────────────

## Picks a command to aim (a card: picked = its place in the hand).
func _pick(t: String, i := -1) -> void:
	if tool == t and picked == i and t == "card":
		t = "move"  # (the picked card again: put it back)
		i = -1
	tool = t
	picked = i
	aim = Vector2.INF


func _card(i: int) -> void:
	if i >= sim.hand.size():
		return
	if not Shadow.CARDS[sim.hand[i]].get("aim", false) and tool == "card" and picked == i:
		# the picked card again, one that needs no aim: play it
		want(func() -> bool: return sim.play(i))
		_pick("move")
		return
	_pick("card", i)  # picked: it opens out and says what it does


## Does the picked command toward world point w.
func _do(w: Vector2) -> void:
	aim = Vector2.INF
	match tool:
		"move":
			walk_to = clampf(w.x, 0.0, sim.cols * Shadow.T)
			wanted = Callable()
		"jump":
			want(func() -> bool: return sim.jump(w))
		"dash":
			var d := int(signf(w.x - sim.hero.pos.x))
			want(func() -> bool: return sim.dash(d))
		"attack":
			want(func() -> bool: return sim.attack(w))
		"throw":
			if sim.flame == "":
				_pick("move")
				return
			var k: String = sim.flame
			want(func() -> bool: return sim.loose(k, w))
		"card":
			if picked < 0 or picked >= sim.hand.size():
				_pick("move")
				return
			var i := picked
			if Shadow.CARDS[sim.hand[i]].get("aim", false):
				want(func() -> bool: return sim.use_aimed(i, w))
			else:
				want(func() -> bool: return sim.play(i))
			_pick("move")


## The preview of the picked command, at the mouse (or the phone's aim).
func _update_preview() -> void:
	var at := aim if aim != Vector2.INF else hover
	view.preview = {}
	if at == Vector2.INF or not sim.hero.alive() or settings:
		return
	var ok: bool = sim.idle()
	match tool:
		"move":
			# the way he'd walk there: along the ground, up or down stairs
			var x := clampf(at.x, 0.0, sim.cols * Shadow.T)
			view.preview = {"kind": "path", "pts": sim.walk_path(x), "ok": ok or sim.hold != 0}
		"jump":
			view.preview = {"kind": "path", "pts": sim.jump_path(at), "ok": ok and sim.hero.st >= Shadow.HERO.jump_st}
		"dash":
			var d := signf(at.x - sim.hero.pos.x)
			view.preview = {"kind": "mark", "pts": [sim.hero.pos + Vector2(d * Shadow.dash_reach(), 0)], "ok": ok and sim.hero.st >= Shadow.HERO.dash.st}
		"attack":
			if sim.weapon_spec().has("shot"):
				view.preview = {"kind": "shot", "pts": [sim.shoulder(sim.hero), at], "ok": ok}
			else:
				view.preview = {"kind": "strike", "pts": sim.attack_path(at), "ok": ok}
		"throw":
			view.preview = {"kind": "shot", "pts": [sim.shoulder(sim.hero), at], "ok": ok}
		"card":
			if picked >= 0 and picked < sim.hand.size():
				var id: String = sim.hand[picked]
				if id == "heavy":
					view.preview = {"kind": "strike", "pts": sim.attack_path(at, true), "ok": ok}
				elif Shadow.CARDS[id].has("shot"):
					view.preview = {"kind": "shot", "pts": [sim.shoulder(sim.hero), at], "ok": ok}


# ── What's pressed ───────────────────────────────────────────────────────────

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey:
		_key(e)
		return
	if e is InputEventMouseMotion and mode == "game" and sim != null:
		hover = to_world(e.position) if on_view(e.position) and not OS.has_feature("mobile") else Vector2.INF
		return
	if e is InputEventScreenTouch and not e.pressed and mode == "game" and sim != null:
		sim.let_go()  # (a drawn bow: the finger's up, it flies)
		return
	if not e is InputEventScreenTouch or not e.pressed:
		return
	for i in range(buttons.size() - 1, -1, -1):
		if (buttons[i][0] as Rect2).has_point(e.position):
			(buttons[i][1] as Callable).call()
			return
	if mode != "game" or settings or sim == null or not on_view(e.position):
		return
	if not sim.hero.alive():
		if died_t > 1.0:
			_rest()
		return
	var w := to_world(e.position)
	if not OS.has_feature("mobile") or (aim != Vector2.INF and aim.distance_to(w) <= SAME_TAP):
		_do(w)
	else:
		aim = w  # first tap: see it, tap again to do it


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
		KEY_W:
			_pick("move")
		KEY_J:
			_pick("jump")
		KEY_R:
			_pick("dash")
		KEY_E:
			_pick("attack")
		KEY_V:
			if sim.flame != "":
				_pick("throw")
		KEY_S, KEY_DOWN:
			want(sim.drop_down)
		KEY_F:
			sim.toggle_guard()
		KEY_C:
			sim.toggle_duck()
		KEY_T:
			want(sim.drink)
		KEY_SPACE:
			want(sim.wait)
		KEY_B:
			want(sim.coat_blade)
		KEY_Z:
			_rest()
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
			_card(e.keycode - KEY_1)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		settings = not settings
	elif what == NOTIFICATION_APPLICATION_PAUSED and mode == "game":
		settings = true


# ── The columns ──────────────────────────────────────────────────────────────

## The left column's commands: [id, key, name, second line, picked/lit, does].
func commands() -> Array:
	var spec: Dictionary = sim.weapon_spec()
	var out := [
		["move", "W", "Move", "", tool == "move", func(): _pick("move")],
		["jump", "J", "Jump", "", tool == "jump", func(): _pick("jump")],
		["dash", "R", "Dash", "", tool == "dash", func(): _pick("dash")],
		["attack", "E", "Attack", String(spec.name).capitalize(), tool == "attack", func(): _pick("attack")],
		["guard", "F", "Guard", "", sim.guard, sim.toggle_guard],
		["duck", "C", "Duck", "", sim.duck, sim.toggle_duck],
		["flask", "T", "Flask", "", false, func(): want(sim.drink)],
		["wait", "Spc", "Wait", "", false, func(): want(sim.wait)],
	]
	if sim.flame != "":
		out.append(["throw", "V", "Throw", sim.flame.capitalize(), tool == "throw", func(): _pick("throw")])
		out.append(["blade", "B", "Blade", sim.flame.capitalize(), false, func(): want(sim.coat_blade)])
	if sim.near_rest():
		out.append(["rest", "Z", "Rest", "", false, _rest])
	return out


const GRID := 3  # buttons across
func command_rect(i: int) -> Rect2:
	var c: Rect2 = columns()[0]
	var g := u(4)
	var top := c.position.y + (u(16) if landscape() else 0.0)
	if not symbols:
		var h := u(25)
		if not landscape():
			h = minf(u(25), (c.size.y - u(30)) / 10.0 - g)
		return Rect2(Vector2(c.position.x, top + i * (h + g)), Vector2(c.size.x, h))
	var side := floorf((c.size.x - g * (GRID - 1)) / GRID)
	side = minf(side, (c.size.y - (top - c.position.y) - u(30)) / 4.0 - g)
	return Rect2(Vector2(c.position.x + (i % GRID) * (side + g), top + (i / GRID) * (side + g)), Vector2(side, side))


## The right column's cards: a strip each, the picked one (else the last)
## opened out with its picture.
func card_rect(i: int) -> Rect2:
	var c: Rect2 = columns()[1]
	var top := c.position.y + u(26)
	var strip := u(22)
	var g := u(3)
	var open: int = picked if (tool == "card" and picked >= 0) else sim.hand.size() - 1
	var tall := u(96) + card_text(open).size() * u(12)
	var y := top
	for j in i:
		y += (tall if j == open else strip) + g
	return Rect2(Vector2(c.position.x, y), Vector2(c.size.x, tall if i == open else strip))


## What the picked card does, in lines to fit its column (none when it isn't picked).
func card_text(i: int) -> Array:
	if tool != "card" or picked != i or i < 0 or i >= sim.hand.size():
		return []
	var w: float = (columns()[1] as Rect2).size.x - u(12)
	var out := []
	var line := ""
	for word in String(Shadow.CARDS[sim.hand[i]].get("text", "")).split(" "):
		var more: String = word if line == "" else line + " " + word
		if line != "" and text_w(more, 9) > w:
			out.append(line)
			line = word
		else:
			line = more
	if line != "":
		out.append(line)
	return out


# ── Drawn over the picture ───────────────────────────────────────────────────

func _paint() -> void:
	buttons.clear()
	if mode == "game" and sim != null:
		_game_page()
	else:
		_menu_page()
	if settings:
		_settings_page()


## Text's pixels: half a game pixel (whole screen pixels, at least 1).
func text_px() -> int:
	return maxi(1, int((fit()[1] as int + 1) / 2))


func use_font(k: String) -> void:
	font_k = k if FONTS.has(k) else ""
	font = fonts.get(font_k)


## Text drawn at text_px(): small, unsmoothed, scaled up whole. In the font in
## use, or fk's ("" the pixel font).
func _text(p: Vector2, t: String, size: float, c := INK, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0, fk: Variant = null) -> void:
	var key: String = font_k if fk == null else String(fk)
	var k := float(text_px())
	var tw := text_w(t, size, key)
	var x := p.x
	if w > 0 and align == HORIZONTAL_ALIGNMENT_CENTER:
		x += (w - tw) / 2.0
	elif w > 0 and align == HORIZONTAL_ALIGNMENT_RIGHT:
		x += w - tw
	if key == "":
		var bs := _block_px(size)
		_block(Vector2(roundf(x), roundf(p.y + u(size) * 0.8 - 5 * bs)), t, bs, c)
		return
	ui.draw_set_transform(Vector2(roundf(x), roundf(p.y + u(size) * 0.8)), 0.0, Vector2(k, k))
	ui.draw_string(fonts[key], Vector2.ZERO, t, HORIZONTAL_ALIGNMENT_LEFT, -1.0, _font_px(size, key), c)
	ui.draw_set_transform(Vector2.ZERO)


func _font_px(size: float, key: String) -> int:
	return maxi(4, roundi(u(size) / text_px() * 0.77 / float(FONTS[key]["cap"])))


## The pixel font's pixel: whole text pixels, capitals as tall as the fonts'.
func _block_px(size: float) -> float:
	return text_px() * maxi(1, roundi(u(size) * 0.75 / text_px() / 5.0))


func _block(at: Vector2, t: String, bs: float, c: Color) -> void:
	var x := at.x
	for ch in t.to_upper():
		var gw := 5 if WIDE.has(ch) else 3
		var g: String = WIDE[ch] if WIDE.has(ch) else GLYPHS.get(ch, GLYPHS["?"])
		for i in gw * 5:
			if g[i] == "#":
				ui.draw_rect(Rect2(x + (i % gw) * bs, at.y + (i / gw) * bs, bs, bs), c)
		x += (gw + 1) * bs


func text_w(t: String, size: float, fk: Variant = null) -> float:
	var key: String = font_k if fk == null else String(fk)
	if key == "":
		var n := 0
		for ch in t.to_upper():
			n += 6 if WIDE.has(ch) else 4
		return (n - 1) * _block_px(size)
	return fonts[key].get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_px(size, key)).x * text_px()


func _panel(r: Rect2, edge := EDGE, fill := PANEL) -> void:
	ui.draw_rect(r, fill)
	ui.draw_rect(r.grow(-maxf(1.0, u(1))), edge, false, maxf(1.0, u(1.5)))


## A button: label over an optional second line, Pack-hero's style (dark
## green edge, the picked one lit green).
func _button(r: Rect2, t: String, do: Callable, loud := false, size := 12.0, under := "") -> void:
	_panel(r, GOLD if loud else EDGE, PANEL)
	var y := r.get_center().y - u(size) * (0.95 if under != "" else 0.5)
	_text(Vector2(r.position.x, y), t, size, INK, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	if under != "":
		_text(Vector2(r.position.x, y + u(size) * 0.95), under, size * 0.85, DIM, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	buttons.append([r, do])


func _bar(r: Rect2, k: float, c: Color) -> void:
	ui.draw_rect(r, Color("2a2826"))
	ui.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(k, 0.0, 1.0), r.size.y)), c)


func _menu_page() -> void:
	var s := safe()
	_text(s.position, TITLE, 30, INK)
	_text(s.position + Vector2(0, u(34)), "v" + Update.current(), 11, DIM)
	_button(Rect2(s.end.x - u(88), s.position.y, u(88), u(30)), "Settings", func(): settings = true, false, 12)
	if updater.state in ["new", "downloading", "ready", "download_failed"]:
		_button(Rect2(s.end.x - u(150), s.position.y + u(36), u(150), u(30)), updater.label(), updater.tap, true, 12)
	var w := minf(s.size.x, u(300))
	_button(Rect2(s.get_center().x - w / 2, s.end.y - u(64), w, u(56)), "Play", play, true, 20)


func _game_page() -> void:
	var hero = sim.hero
	var f := fit()
	# the picture's frame
	ui.draw_rect(Rect2(f[0], Vector2(f[2], ShadowView.H) * float(f[1])).grow(u(2)), FRAME, false, maxf(1.0, u(1.5)))
	var cl: Rect2 = columns()[0]
	var cr: Rect2 = columns()[1]
	# health and stamina: atop the left column, or (portrait) over the picture
	var bars := Rect2(cl.position, Vector2(cl.size.x, 0)) if landscape() else Rect2(safe().position, Vector2(safe().size.x, 0))
	_bar(Rect2(bars.position, Vector2(bars.size.x, u(5))), hero.hp / hero.most, INK)
	_bar(Rect2(bars.position + Vector2(0, u(8)), Vector2(bars.size.x, u(3))), hero.st / Shadow.HERO.stamina, GOLD)
	# the commands: square buttons, a symbol each
	var cmds := commands()
	for i in cmds.size():
		var c: Array = cmds[i]
		var r := command_rect(i)
		if symbols:
			_icon_button(r, c)
		else:
			_button(r, (c[1] + " " if show_keys() else "") + c[2], c[5], c[4], 11, c[3])
		match c[0]:
			"attack":
				_pips(r, sim.swings, GOLD)
			"flask":
				_pips(r, sim.flasks, RED)
			"guard":
				if sim.blocks > 0:
					_pips(r, sim.blocks, INK)
	# settings, bottom left
	var cog := Rect2(Vector2(cl.position.x, cl.end.y - u(22)), Vector2(u(22), u(22)))
	_cog(cog.get_center(), DIM)
	buttons.append([cog, func(): settings = true])
	# the knight's health atop the right column
	var b = sim.boss()
	if b and b.aware and b.alive():
		_bar(Rect2(cr.position, Vector2(cr.size.x, u(5))), b.hp / b.most, DIM)
		_text(cr.position + Vector2(0, u(8)), "The Knight", 10, INK)
	# the cards
	for i in sim.hand.size():
		_hand_card(i, card_rect(i))
	_text(Vector2(cr.position.x, cr.end.y - u(14)), "Deck %d   Used %d" % [sim.deck.size(), sim.used.size()], 9, DIM)
	if told_t > 0.0:
		var c := INK
		c.a = clampf(told_t * 2.0, 0.0, 1.0)
		var vr := Rect2(f[0], Vector2(f[2], ShadowView.H) * float(f[1]))
		_text(Vector2(vr.position.x, vr.position.y + vr.size.y * 0.3), told, 22, c, HORIZONTAL_ALIGNMENT_CENTER, vr.size.x)
	if not hero.alive() and died_t > 0.6:
		ui.draw_rect(Rect2(Vector2.ZERO, vs()), Color(0, 0, 0, clampf((died_t - 0.6) * 0.8, 0.0, 0.6)))
		_text(Vector2(0, vs().y * 0.38), "You Died", 34, RED, HORIZONTAL_ALIGNMENT_CENTER, vs().x)
		if died_t > 1.0:
			_text(Vector2(0, vs().y * 0.52), "tap to rise at the fire", 12, DIM, HORIZONTAL_ALIGNMENT_CENTER, vs().x)


## Small squares along a button's bottom (words: its right edge): how many left.
func _pips(r: Rect2, n: int, c: Color) -> void:
	if not symbols:
		# (words: along the right edge)
		var s4 := u(4)
		for j in mini(n, 8):
			ui.draw_rect(Rect2(Vector2(r.end.x - u(8) - j * (s4 + u(2)) - s4, r.get_center().y - s4 / 2.0), Vector2(s4, s4)), c)
		return
	var sz := maxf(2.0, floorf(u(3)))
	var gap := maxf(1.0, floorf(u(1.5)))
	var m := mini(n, 8)
	var x0 := r.get_center().x - (m * (sz + gap) - gap) / 2.0
	for j in m:
		ui.draw_rect(Rect2(Vector2(x0 + j * (sz + gap), r.end.y - u(5) - sz), Vector2(sz, sz)).abs(), c)


## A command: a square with its symbol (the key letter in the corner, not on a phone).
func _icon_button(r: Rect2, c: Array) -> void:
	_panel(r, GOLD if c[4] else EDGE, PANEL)
	var id: String = c[0]
	var key := id
	var col := INK
	match id:
		"attack":
			key = String(sim.weapon_spec().part)
		"throw", "blade":
			col = Color("ff8a2a") if sim.flame == "fire" else Color("8ad04a")
	var rows: Array = ICONS.get(key, ICONS["wait"])
	var px := maxf(1.0, floorf(r.size.x * 0.55 / 11.0))
	var o := (r.get_center() - Vector2(11, rows.size()) * px / 2.0 - Vector2(0, u(2))).round()
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var ch := row[x]
			if ch == ".":
				continue
			var cc := col
			if ch == "f":
				cc = Color("ff8a2a") if sim.flame != "poison" else Color("8ad04a")
			elif ch == "d":
				cc = DIM
			ui.draw_rect(Rect2(o + Vector2(x, y) * px, Vector2(px, px)), cc)
	if show_keys():
		_text(r.position + Vector2(u(3), u(2)), c[1], 8, DIM)
	buttons.append([r, c[5]])


## The commands' symbols, 11 wide (# ink, f its flame's colour, d dim).
const ICONS := {
	"move": ["...........", "...###.....", "...###.....", "...###.....", "...###.....", "...####....", "...######..", "...#######.", "...#######.", "...........", "..........."],
	"jump": ["....#......", "...###.....", "..#.#.#....", "....#......", "....#......", "...........", "..d...d....", ".dd...dd...", "ddddddddd..", "...........", "..........."],
	"dash": ["...........", "...........", "d...#...#..", "dd..##..##.", "ddd.###.###", "dd..##..##.", "d...#...#..", "...........", "###########", "...........", "..........."],
	"sword": ["........##.", ".......###.", "......###..", ".....###...", "..#.###....", "...###.....", "...##......", "..#.#......", ".#.........", "...........", "..........."],
	"greatsword": [".......####", "......#####", ".....#####.", "....#####..", ".#.#####...", "..#####....", "..####.....", ".#.##......", "#..........", "...........", "..........."],
	"spear": ["........###", ".........##", "........#.#", ".......#...", "......#....", ".....#.....", "....#......", "...#.......", "..#........", ".#.........", "..........."],
	"guard": [".#########.", ".#ddddddd#.", ".#ddd#ddd#.", ".#d#####d#.", ".#ddd#ddd#.", ".#ddd#ddd#.", "..#dd#dd#..", "...#ddd#...", "....#d#....", ".....#.....", "..........."],
	"flask": ["....###....", ".....#.....", ".....#.....", "....#.#....", "...#...#...", "..#.....#..", "..#ddddd#..", "..#ddddd#..", "...#####...", "...........", "..........."],
	"wait": ["..#######..", "...#...#...", "...#ddd#...", "....#d#....", ".....#.....", "....#.#....", "...#...#...", "...#ddd#...", "..#######..", "...........", "..........."],
	"throw": ["......f....", ".....fff...", ".....fff...", "....fffff..", "....fffff..", ".....fff...", "...........", "#.#.#......", "...........", "...........", "..........."],
	"blade": ["........#f.", ".......#ff.", "......#ff..", ".....#ff...", "..#.#ff....", "...##f.....", "...##......", "..#.#......", ".#.........", "...........", "..........."],
	"duck": ["...........", "...........", "...........", "....###....", "....###....", "..d#####...", ".dd.###.#..", "....#####..", "...##...##.", "...........", "###########"],
	"bow": ["...##......", ".....#.....", "......#....", "......#..#.", ".......##..", "###########", ".......##..", "......#..#.", "......#....", ".....#.....", "...##......"],
	"rest": [".....f.....", "....fff....", "....fff....", "...fffff...", "...fffff...", "....fff....", "..d#####d..", ".d#######d.", "...........", "...........", "..........."],
}


func _cog(p: Vector2, c: Color) -> void:
	for j in 8:
		var a := TAU * j / 8.0
		ui.draw_rect(Rect2(p + Vector2(cos(a), sin(a)) * u(6) - Vector2.ONE * u(1.5), Vector2.ONE * u(3)), c)
	ui.draw_circle(p, u(5), c)
	ui.draw_circle(p, u(2), PANEL)


## Each card's colour strip, by what it is.
func _card_col(id: String) -> Color:
	var c: Dictionary = Shadow.CARDS[id]
	if c.has("weapon"):
		return Color("8a94a8")
	if c.has("blocks"):
		return Color("a0764a")
	if c.get("flame", "") == "fire":
		return Color("ae603b")
	if c.get("flame", "") == "poison":
		return Color("7a9a3a")
	if c.has("shot"):
		return Color("599286")
	return Color("c36c43")  # HEAVY


## What a card takes: steps to do.
func _card_steps(id: String) -> int:
	var c: Dictionary = Shadow.CARDS[id]
	if id == "heavy":
		var n := 0
		for k in Shadow.MOVES[String(sim.weapon_spec().heavy)].keys:
			if String(k[2]) != "r":
				n += int(k[0])
		return n
	if c.has("shot"):
		return Shadow.CAST
	if c.has("flame"):
		return 3
	return 2


func _hand_card(i: int, r: Rect2) -> void:
	var id: String = sim.hand[i]
	var c: Dictionary = Shadow.CARDS[id]
	var on := tool == "card" and picked == i
	_panel(r, GOLD if on else FRAME, CARD)
	ui.draw_rect(Rect2(r.position + Vector2(u(4), u(4)), Vector2(u(3), u(14))), _card_col(id))
	if show_keys():
		_text(r.position + Vector2(u(11), u(4)), str(i + 1), 10, DIM)
	_text(r.position + Vector2(u(22) if show_keys() else u(12), u(4)), String(c.name).capitalize(), 11, INK)
	if r.size.y > u(40):
		var pic := Rect2(r.position + Vector2(u(5), u(22)), Vector2(r.size.x - u(10), u(52)))
		ui.draw_rect(pic, CARD_PIC)
		ui.draw_rect(Rect2(pic.position, Vector2(pic.size.x, maxf(1.0, u(1)))), _card_col(id).darkened(0.3))
		_card_pic(id, pic)
		var what := "Aim" if c.get("aim", false) else "Self"
		var base := r.end.y - card_text(i).size() * u(12)
		_text(Vector2(r.position.x + u(6), base - u(18)), "%s  %d steps" % [what, _card_steps(id)], 10, _card_col(id))
		var lines := card_text(i)
		for j in lines.size():
			_text(Vector2(r.position.x + u(6), base + u(12) * j - u(2)), lines[j], 9, INK.darkened(0.15))
	var ii := i
	buttons.append([r, func(): _card(ii)])


## A card's picture: a few blocks, whole UI pixels.
const PICS := {
	"weapon": ["....#", "...#.", "..#..", "##...", ".#...", "#.#.."],
	"blocks": ["#####", "#.#.#", "#####", ".###.", "..#.."],
	"flame": ["..#..", "..#..", ".###.", ".###.", "#####", "#####", ".###."],
	"shot": ["#...#", ".#.#.", "..#..", ".#.#.", "#...#"],
	"heavy": ["..##.", ".####", "####.", ".##..", "#...."],
}


func _card_pic(id: String, r: Rect2) -> void:
	var c: Dictionary = Shadow.CARDS[id]
	var key := "heavy"
	for k in ["weapon", "blocks", "flame", "shot"]:
		if c.has(k):
			key = k
	var rows: Array = PICS[key]
	var px := floorf(minf(r.size.x / 7.0, r.size.y / (rows.size() + 2)))
	var o := r.get_center() - Vector2(5 * px, rows.size() * px) / 2.0
	for y in rows.size():
		for x in 5:
			if String(rows[y])[x] == "#":
				ui.draw_rect(Rect2((o + Vector2(x, y) * px).round(), Vector2(px, px)), _card_col(id))


func _settings_page() -> void:
	buttons.clear()
	ui.draw_rect(Rect2(Vector2.ZERO, vs()), Color(0, 0, 0, 0.6))
	var s := safe()
	var r := Rect2(s.get_center() - Vector2(u(160), u(169)), Vector2(u(320), u(338)))
	_panel(r)
	_text(r.position + Vector2(u(14), u(12)), "Screen", 13, DIM)
	for i in 3:
		var b := Rect2(r.position + Vector2(u(14) + i * u(99), u(32)), Vector2(u(94), u(36)))
		var o: String = ORIENTS[i]
		_button(b, o.capitalize(), func():
			orient = o
			_turn()
			_save(), orient == o, 12)
	_text(r.position + Vector2(u(14), u(76)), "Buttons", 13, DIM)
	for i in 2:
		var b := Rect2(r.position + Vector2(u(14) + i * u(148), u(96)), Vector2(u(144), u(36)))
		var sy := i == 0
		_button(b, "Symbols" if sy else "Words", func():
			symbols = sy
			_save(), symbols == sy, 12)
	_text(r.position + Vector2(u(14), u(140)), "Font", 13, DIM)
	for i in FONT_SHOWS.size():
		var b := Rect2(r.position + Vector2(u(14) + i * u(74), u(160)), Vector2(u(70), u(36)))
		var fk: String = FONT_SHOWS[i][0]
		_panel(b, GOLD if font_k == fk else EDGE, PANEL)
		# (each named in its own font)
		var fsz := 10.0
		while fsz > 5.0 and text_w(FONT_SHOWS[i][1], fsz, fk) > b.size.x - u(6):
			fsz -= 0.5
		_text(Vector2(b.position.x, b.get_center().y - u(fsz) * 0.5), FONT_SHOWS[i][1], fsz, INK, HORIZONTAL_ALIGNMENT_CENTER, b.size.x, fk)
		buttons.append([b, func():
			use_font(fk)
			_save()])
	_text(r.position + Vector2(u(14), u(204)), "Fire in your off hand. Throw it, or put it on your blade.", 9, DIM)
	_button(Rect2(r.position + Vector2(u(14), u(228)), Vector2(u(292), u(38))), updater.label(), updater.tap, updater.state in ["new", "ready"], 14)
	if mode == "game":
		_button(Rect2(r.position + Vector2(u(14), u(280)), Vector2(u(140), u(44))), "Main Menu", quit_game, false, 14)
		_button(Rect2(r.position + Vector2(u(166), u(280)), Vector2(u(140), u(44))), "Carry On", func(): settings = false, true, 14)
	else:
		_button(Rect2(r.position + Vector2(u(14), u(280)), Vector2(u(292), u(44))), "Done", func(): settings = false, true, 16)


func _save() -> void:
	if not keep:
		return
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"orient": orient, "symbols": symbols, "font": font_k}))


func _load() -> void:
	if not keep or not FileAccess.file_exists(SAVE):
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	if typeof(d) != TYPE_DICTIONARY:
		return
	if d.get("orient", "") in ORIENTS:
		orient = d.orient
	symbols = bool(d.get("symbols", true))
	use_font(String(d.get("font", font_k)))
