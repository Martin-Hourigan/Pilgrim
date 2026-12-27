extends Node
## The menu, the crawl, the arena and how it ended; the buttons and what's
## drawn over the picture. mode: "menu", "crawl", "arena", "end".

const Sim = preload("res://scripts/sim.gd")
const View = preload("res://scripts/view.gd")
const Arena = preload("res://scripts/arena.gd")
const ArenaView = preload("res://scripts/arena_view.gd")
const Update = preload("res://scripts/update.gd")
const Updater = preload("res://scripts/updater.gd")
const SAVE := "user://cohort.json"
const ORIENTS := ["auto", "portrait", "landscape"]

const INK := Color("f1ead9")
const DIM := Color("a39c98")
const GOLD := Color("ffc766")
const PANEL := Color(0.07, 0.065, 0.1, 0.9)
const EDGE := Color("6a5f66")
const KIND_COLOR := {"sword": Color("d2584a"), "spear": Color("5a8ae0"), "bow": Color("6fb35f")}

var mode := "menu"
var sim = null
var runs := 0
var best := 0
var best_wave := 0
var arena = null
var ended_from := "crawl"
var held = null  # the army cell a finger is sliding, or null
var anchor := Vector2.ZERO  # where that finger was when it last slid
var orient := "auto"
var settings := false
var told := ""  # a line across the top for a moment
var told_t := 0.0
var ended_t := 0.0
var pressed := {}  # button name -> seconds of glow
var keep := true  # (off in tests: nothing saved)

var view: Node3D
var aview: Node3D
var ui: Control
var updater: Node
var font: Font
var buttons: Array = []  # [rect, callable], as last drawn


func _ready() -> void:
	keep = DisplayServer.get_name() != "headless"
	_load()
	_turn()
	view = View.new()
	add_child(view)
	aview = ArenaView.new()
	add_child(aview)
	aview.visible = false
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = Control.new()
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui)
	ui.draw.connect(_paint)
	font = ThemeDB.fallback_font
	updater = Updater.new()
	add_child(updater)
	_fresh()
	if "--go" in OS.get_cmdline_args():
		set_out()
	elif "--arena" in OS.get_cmdline_args():
		fight()


# ── The size of things ───────────────────────────────────────────────────────

func vs() -> Vector2:
	return get_viewport().get_visible_rect().size


func wide() -> bool:
	return vs().x > vs().y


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
	return r.grow(-u(10))


func _turn() -> void:
	if OS.has_feature("mobile"):
		DisplayServer.screen_set_orientation({"auto": DisplayServer.SCREEN_SENSOR, "portrait": DisplayServer.SCREEN_SENSOR_PORTRAIT,
			"landscape": DisplayServer.SCREEN_SENSOR_LANDSCAPE}[orient])


# ── The crawl ────────────────────────────────────────────────────────────────

## A new army at the top of a new dungeon, waiting behind the menu.
func _fresh() -> void:
	sim = Sim.new(randi())
	view.start(sim)
	sim.events.clear()


func set_out() -> void:
	mode = "crawl"
	settings = false
	told = "FLOOR 1"
	told_t = 1.5


func back() -> void:
	mode = "menu"
	held = null
	aview.visible = false
	view.visible = true
	view.cam.make_current()
	_fresh()


# ── The arena ────────────────────────────────────────────────────────────────

func fight() -> void:
	mode = "arena"
	settings = false
	held = null
	arena = Arena.new(randi())
	view.visible = false
	aview.visible = true
	aview.start(arena)
	aview.cam.make_current()
	told = ""


func _see_arena() -> void:
	for e in arena.events:
		aview.saw(e)
		if e.what == "wave":
			told = "WAVE %d" % e.wave
			told_t = 1.4
	arena.events.clear()
	aview.refresh()
	if arena.over and mode == "arena":
		mode = "end"
		ended_from = "arena"
		ended_t = 0.0
		held = null
		runs += 1
		best_wave = maxi(best_wave, arena.wave)
		_save()


## A finger on the end of a line, dragged far enough one way: it moves that way (the line trailing behind), and
## the finger keeps hold of it.
func _drag(at: Vector2) -> void:
	if held == null or mode != "arena" or settings:
		return
	var off := at - anchor
	var px: float = maxf(aview.cell_px(), u(30))
	if off.length() < px * 0.4:
		return
	var d := Vector2i(signi(int(off.x)), 0) if absf(off.x) > absf(off.y) else Vector2i(0, signi(int(off.y)))
	if arena.drag(held, d):
		held += d
		anchor += Vector2(d) * px
		_see_arena()
	else:
		anchor = at


## What a button or key does in the crawl.
func act(what: String) -> void:
	if mode != "crawl" or settings or sim.over:
		return
	pressed[what] = 0.15
	match what:
		"left":
			sim.turn(-1)
		"right":
			sim.turn(1)
		"forward":
			sim.forward()
		"back":
			sim.back()
		"strafe_left":
			sim.strafe(-1)
		"strafe_right":
			sim.strafe(1)
		"wait":
			sim.wait()
	_see()


func _see() -> void:
	for e in sim.events:
		view.saw(e)
		match e.what:
			"floor":
				told = "FLOOR %d" % e.depth
				told_t = 1.8
			"join":
				told = "+%d %s" % [e.count, Sim.KINDS[e.kind].name]
				told_t = 1.5
	sim.events.clear()
	view.refresh()
	if sim.over and mode == "crawl":
		mode = "end"
		ended_from = "crawl"
		ended_t = 0.0
		runs += 1
		best = maxi(best, sim.depth)
		_save()


func _process(dt: float) -> void:
	told_t -= dt
	ended_t += dt
	for k in pressed.keys():
		pressed[k] -= dt
		if pressed[k] <= 0.0:
			pressed.erase(k)
	if mode == "arena" and not settings:
		arena.step(dt)
		_see_arena()
	if aview.visible:
		aview.advance(dt)
	else:
		view.advance(dt)
	ui.queue_redraw()


# ── What's pressed ───────────────────────────────────────────────────────────

const KEYS := {KEY_Q: "left", KEY_E: "right", KEY_W: "forward", KEY_S: "back", KEY_A: "strafe_left", KEY_D: "strafe_right",
	KEY_UP: "forward", KEY_DOWN: "back", KEY_LEFT: "left", KEY_RIGHT: "right", KEY_SPACE: "wait"}


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_ESCAPE:
			settings = not settings
		elif KEYS.has(e.keycode):
			act(KEYS[e.keycode])
		return
	if e is InputEventScreenDrag:
		_drag(e.position)
		return
	if not e is InputEventScreenTouch:
		return
	if not e.pressed:
		held = null
		return
	for i in range(buttons.size() - 1, -1, -1):
		if (buttons[i][0] as Rect2).has_point(e.position):
			(buttons[i][1] as Callable).call()
			return
	if mode == "arena" and not settings:
		var c = aview.cell_at(e.position)
		if c != null and arena.is_end(c):
			held = c
			anchor = e.position


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		settings = not settings
	elif what == NOTIFICATION_APPLICATION_PAUSED and mode in ["crawl", "arena"]:
		settings = true


# ── Drawn over the picture ───────────────────────────────────────────────────

func _paint() -> void:
	buttons.clear()
	match mode:
		"menu":
			_menu_page()
		"crawl":
			_crawl_page()
		"arena":
			_arena_page()
		"end":
			if ended_from == "arena":
				_arena_page(false)
			else:
				_crawl_page(false)
			_end_page()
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
	_panel(r, GOLD if loud else EDGE, Color(0.36, 0.17, 0.1, 0.97) if loud else PANEL)
	_text(Vector2(r.position.x, r.get_center().y - u(size) * 0.45), t, size, INK if not loud else Color("fff3d6"), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	buttons.append([r, do])


func _bar(r: Rect2, k: float, c: Color) -> void:
	ui.draw_rect(r.grow(u(1)), Color(0.05, 0.05, 0.08, 0.9))
	ui.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(k, 0.0, 1.0), r.size.y)), c)


func _menu_page() -> void:
	var s := safe()
	_text(s.position, "COHORT", 30, GOLD)
	var got := ""
	if best > 0:
		got += "   deepest floor %d" % best
	if best_wave > 0:
		got += "   best wave %d" % best_wave
	_text(s.position + Vector2(0, u(34)), "v" + Update.current() + got, 11, DIM)
	var set_at := Rect2(s.end.x - u(88), s.position.y, u(88), u(30))
	_button(set_at, "SETTINGS", func(): settings = true, false, 12)
	if updater.state in ["new", "downloading", "ready", "download_failed"]:
		_button(Rect2(s.end.x - u(150), s.position.y + u(36), u(150), u(30)), updater.label(), updater.tap, true, 12)
	var w := minf(s.size.x, u(320))
	_button(Rect2(s.get_center().x - w / 2, s.end.y - u(64), w, u(56)), "DESCEND", set_out, true, 20)
	_button(Rect2(s.get_center().x - w / 2, s.end.y - u(130), w, u(56)), "ARENA", fight, true, 20)


func _arena_page(live := true) -> void:
	var s := safe()
	_text(s.position, "WAVE %d" % arena.wave, 16, GOLD)
	if live:
		_button(Rect2(s.end.x - u(40), s.position.y, u(40), u(34)), "II", func(): settings = true, false, 14)
	var bw: float = maxf(u(26), aview.cell_px() * 0.5)
	for p in arena.army:
		var m = arena.army[p]
		var h: Vector2 = aview.head(m)
		var c: Color = KIND_COLOR[m.kind]
		if held == p:
			c = INK
		_bar(Rect2(h - Vector2(bw / 2, u(8)), Vector2(bw, u(4))), m.hp / m.max_hp, c)
	for p in arena.foes:
		var f = arena.foes[p]
		var h: Vector2 = aview.head(f)
		_bar(Rect2(h - Vector2(bw / 2, u(8)), Vector2(bw, u(4))), f.hp / f.max_hp, Color("e0564e"))
	if told_t > 0.0:
		var tc := GOLD
		tc.a = clampf(told_t * 2.0, 0.0, 1.0)
		_text(Vector2(s.position.x, s.position.y + s.size.y * 0.4), told, 26, tc, HORIZONTAL_ALIGNMENT_CENTER, s.size.x)


# ── The crawl's own ──────────────────────────────────────────────────────────
# Tall: the six moves under the picture, wait beside them. Wide: bottom right.

const PAD := [["left", "forward", "right"], ["strafe_left", "back", "strafe_right"]]


func pad_rect(what: String) -> Rect2:
	var s := safe()
	var b := u(64)
	var gap := u(6)
	var block := Vector2(b * 3 + gap * 2, b * 2 + gap)
	var o := Vector2(s.end.x - block.x, s.end.y - block.y)
	if what == "wait":
		return Rect2(o - Vector2(b * 1.3 + gap, 0), Vector2(b * 1.3, block.y))
	for row in 2:
		var i: int = PAD[row].find(what)
		if i >= 0:
			return Rect2(o + Vector2(i * (b + gap), row * (b + gap)), Vector2(b, b))
	return Rect2()


func _crawl_page(live := true) -> void:
	var s := safe()
	_text(s.position, "FLOOR %d" % sim.depth, 16, GOLD)
	_army(Rect2(s.position + Vector2(0, u(26)), Vector2(u(170), u(80))))
	_map(Rect2(s.end.x - u(96), s.position.y + u(40), u(96), u(96)))
	if live:
		_button(Rect2(s.end.x - u(40), s.position.y, u(40), u(34)), "II", func(): settings = true, false, 14)
	if told_t > 0.0:
		var c := GOLD
		c.a = clampf(told_t * 2.0, 0.0, 1.0)
		_text(Vector2(s.position.x, s.position.y + s.size.y * 0.22), told, 24, c, HORIZONTAL_ALIGNMENT_CENTER, s.size.x)
	if not live:
		return
	for row in PAD:
		for what in row:
			_pad(what)
	_pad("wait")


func _pad(what: String) -> void:
	var r := pad_rect(what)
	var lit := pressed.has(what)
	_panel(r, GOLD if lit else EDGE, Color(0.3, 0.22, 0.14, 0.95) if lit else PANEL)
	buttons.append([r, func(): act(what)])
	var c := r.get_center()
	var k := r.size.y / 64.0
	match what:
		"forward", "back", "strafe_left", "strafe_right":
			var d: Vector2 = {"forward": Vector2.UP, "back": Vector2.DOWN, "strafe_left": Vector2.LEFT, "strafe_right": Vector2.RIGHT}[what]
			_arrow(c - d * 12 * k, c + d * 12 * k, k)
			if what.begins_with("strafe"):  # (sideways, still facing on)
				ui.draw_rect(Rect2(c - Vector2(10, 22) * k, Vector2(20, 3) * k), DIM)
		"left", "right":
			var sgn := -1.0 if what == "left" else 1.0
			var pts := PackedVector2Array()
			for i in 9:
				var a := lerpf(PI * 0.15, PI * 0.95, i / 8.0)
				pts.append(c + Vector2(-cos(a) * sgn, sin(a)) * 14 * k + Vector2(0, -2 * k))
			ui.draw_polyline(pts, INK, 4 * k)
			_head(pts[pts.size() - 1], (pts[pts.size() - 1] - pts[pts.size() - 2]).normalized(), k)
		"wait":
			_text(Vector2(r.position.x, c.y - u(9)), "WAIT", 16, INK, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)


func _arrow(a: Vector2, b: Vector2, k: float) -> void:
	ui.draw_line(a, b - (b - a).normalized() * 6 * k, INK, 5 * k)
	_head(b, (b - a).normalized(), k)


func _head(tip: Vector2, d: Vector2, k: float) -> void:
	var side := Vector2(-d.y, d.x)
	ui.draw_colored_polygon(PackedVector2Array([tip + d * 4 * k, tip - d * 8 * k + side * 8 * k, tip - d * 8 * k - side * 8 * k]), INK)


## Everyone in the army, rank by rank, a little bar each.
func _army(r: Rect2) -> void:
	var each := u(15)
	var y := 0.0
	for i in sim.ranks.size():
		var x := r.position.x
		var col: int = i % 2
		var row: int = i / 2
		x += col * (each * 3 + u(10))
		y = r.position.y + row * u(13)
		for m in sim.ranks[i]:
			var c: Color = KIND_COLOR[m.kind]
			ui.draw_rect(Rect2(x, y, each - u(2), u(4)), c)
			_bar(Rect2(x, y + u(5), each - u(2), u(3)), m.hp / m.max_hp, Color("e8e0d0") if m.hp > m.max_hp * 0.35 else Color("e0564e"))
			x += each


## What's been seen, from above, turned so ahead is up.
func _map(r: Rect2) -> void:
	ui.draw_rect(r, Color(0.04, 0.04, 0.07, 0.75))
	var cell := u(4)
	var lead: Vector2i = sim.trail[0]
	var turn: int = sim.dir
	var mid := r.get_center()
	var spin := func(p: Vector2i) -> Vector2:
		var v := Vector2(p - lead)
		for k in turn:
			v = Vector2(v.y, -v.x)
		return mid + v * cell
	for p in sim.seen:
		if sim.floor_.wall(p):
			continue
		var q: Vector2 = spin.call(p)
		if r.grow(-cell / 2).has_point(q):
			ui.draw_rect(Rect2(q - Vector2.ONE * cell / 2, Vector2.ONE * cell), Color(0.45, 0.42, 0.42, 0.8))
	if sim.seen.has(sim.floor_.stairs):
		var q: Vector2 = spin.call(sim.floor_.stairs)
		if r.has_point(q):
			ui.draw_rect(Rect2(q - Vector2.ONE * cell * 0.7, Vector2.ONE * cell * 1.4), Color("9a8cff"))
	for c in sim.cages:
		if sim.seen.has(c.at):
			var q: Vector2 = spin.call(c.at)
			if r.has_point(q):
				ui.draw_rect(Rect2(q - Vector2.ONE * cell / 2, Vector2.ONE * cell), GOLD)
	for f in sim.foes:
		if sim.now_seen.has(f.pos):
			var q: Vector2 = spin.call(f.pos)
			if r.has_point(q):
				ui.draw_rect(Rect2(q - Vector2.ONE * cell / 2, Vector2.ONE * cell), Color("e0564e"))
	for i in sim.ranks.size():
		var q: Vector2 = spin.call(sim.at(i))
		ui.draw_rect(Rect2(q - Vector2.ONE * cell / 2, Vector2.ONE * cell), INK if i == 0 else Color("c9b38a"))
	ui.draw_rect(r, EDGE, false, 1.0)


func _end_page() -> void:
	if ended_t < 1.0:
		return
	var s := safe()
	var w := minf(s.size.x, u(330))
	var r := Rect2(s.get_center().x - w / 2, s.get_center().y - u(80), w, u(170))
	_panel(r, Color("8a2f35"))
	_text(Vector2(r.position.x, r.position.y + u(16)), "THE COHORT FELL", 24, Color("e0564e"), HORIZONTAL_ALIGNMENT_CENTER, w)
	var said := "floor %d, %d foes slain" % [sim.depth, sim.slain]
	if ended_from == "arena":
		said = "wave %d, %d foes slain" % [arena.wave, arena.slain]
	_text(Vector2(r.position.x, r.position.y + u(56)), said, 15, INK, HORIZONTAL_ALIGNMENT_CENTER, w)
	_button(Rect2(r.position.x + u(14), r.end.y - u(58), w - u(28), u(46)), "AGAIN", back, true, 17)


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
	if mode in ["crawl", "arena"]:
		_button(Rect2(r.position + Vector2(u(14), u(172)), Vector2(u(140), u(44))), "GIVE UP", func():
			settings = false
			back(), false, 14)
		_button(Rect2(r.position + Vector2(u(166), u(172)), Vector2(u(140), u(44))), "CARRY ON", func(): settings = false, true, 14)
	else:
		_button(Rect2(r.position + Vector2(u(14), u(172)), Vector2(u(292), u(44))), "DONE", func(): settings = false, true, 16)


# ── Kept between plays ───────────────────────────────────────────────────────

func _save() -> void:
	if not keep:
		return
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"runs": runs, "best": best, "best_wave": best_wave, "orient": orient}))


func _load() -> void:
	if not keep or not FileAccess.file_exists(SAVE):
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	if typeof(d) != TYPE_DICTIONARY:
		return
	runs = int(d.get("runs", 0))
	best = int(d.get("best", 0))
	best_wave = int(d.get("best_wave", 0))
	if d.get("orient", "") in ORIENTS:
		orient = d.orient
