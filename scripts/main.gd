extends Node
## The fire, the walk and how it ended, with the few things you can press.
## mode: "fire" (pick what to leave with), "walk", "end".

const Sim = preload("res://scripts/sim.gd")
const Level = preload("res://scripts/level.gd")
const View = preload("res://scripts/view.gd")
const Update = preload("res://scripts/update.gd")
const Updater = preload("res://scripts/updater.gd")
const SAVE := "user://pilgrim.json"
const ORDER := ["sword", "spear", "greatsword", "daggers"]
const ORIENTS := ["auto", "portrait", "landscape"]

const INK := Color("f1ead9")
const DIM := Color("a39c98")
const GOLD := Color("ffc766")
const PANEL := Color(0.07, 0.065, 0.1, 0.93)
const EDGE := Color("6a5f66")

var mode := "fire"
var sim = null
var known: Array = ["sword"]  # what can be left with
var start_with := "sword"
var falls: Array = []  # the last few places a walk ended
var walks := 0
var fires := 0
var orient := "auto"
var fast := false
var settings := false
var clock := 0.0
var hold := 0.0  # (a beat of stillness on a hard blow)
var told := ""  # the line being said
var told_t := 0.0
var ended_t := 0.0
var new_found: Array = []
var keep := true  # (off in tests: nothing saved)

var view: Node2D
var box: SubViewportContainer
var ui: Control
var updater: Node
var font: Font
var buttons: Array = []  # [rect, callable], as last drawn


func _ready() -> void:
	keep = DisplayServer.get_name() != "headless"
	_load()
	_turn()
	var layer := CanvasLayer.new()
	add_child(layer)
	box = SubViewportContainer.new()
	box.stretch = true
	box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(box)
	var sub := SubViewport.new()
	sub.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	box.add_child(sub)
	var back := ColorRect.new()
	back.color = Color("0a0a12")
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sub.add_child(back)
	view = View.new()
	sub.add_child(view)
	ui = Control.new()
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui)
	ui.draw.connect(_paint)
	font = ThemeDB.fallback_font
	updater = Updater.new()
	add_child(updater)
	view.falls = falls
	_fit()
	view.start(null)
	if "--go" in OS.get_cmdline_args():
		set_out()


# ── The size of things ───────────────────────────────────────────────────────

func vs() -> Vector2:
	return get_viewport().get_visible_rect().size


func wide() -> bool:
	return vs().x > vs().y


## One step of UI size: the short side is 360 of them.
func u(x: float) -> float:
	return x * minf(vs().x, vs().y) / 360.0


## The picture's whole-number scale: about 13 tiles across the short side.
func zoom() -> int:
	return maxi(1, roundi(minf(vs().x, vs().y) / 212.0))


## What's clear of notches and rounded corners.
func safe() -> Rect2:
	var r := Rect2(Vector2.ZERO, vs())
	if OS.has_feature("mobile"):
		var s := Rect2(DisplayServer.get_display_safe_area())
		if s.size.x > 0.0 and s.size.y > 0.0:
			r = r.intersection(s)
	return r.grow(-u(10))


func _fit() -> void:
	var z := zoom()
	box.position = Vector2.ZERO
	box.stretch_shrink = z
	box.size = (vs() / z).ceil() * z
	ui.size = vs()
	view.view = box.size / z


func _turn() -> void:
	if OS.has_feature("mobile"):
		DisplayServer.screen_set_orientation({"auto": DisplayServer.SCREEN_SENSOR, "portrait": DisplayServer.SCREEN_SENSOR_PORTRAIT,
			"landscape": DisplayServer.SCREEN_SENSOR_LANDSCAPE}[orient])


# ── The walk ─────────────────────────────────────────────────────────────────

func set_out() -> void:
	sim = Sim.new(start_with)
	mode = "walk"
	settings = false
	clock = 0.0
	hold = 0.0
	new_found = []
	view.resting = false
	view.start(sim)


func answer(what: String) -> void:
	sim.choose(what)


func back() -> void:
	mode = "fire"
	sim = null
	told_t = 0.0
	view.resting = true
	view.start(null)


func _process(dt: float) -> void:
	_fit()
	told_t -= dt
	var rate := 2.0 if fast else 1.0
	if mode == "walk" and not settings:
		hold -= dt
		if hold <= 0.0 and sim.pending.is_empty():
			clock += minf(dt * rate, 0.5)
			while clock >= Sim.TICK and sim.over == "" and sim.pending.is_empty():
				clock -= Sim.TICK
				sim.step()
				for e in sim.events:
					_saw(e)
				sim.events.clear()
			view.part = clampf(clock / Sim.TICK, 0.0, 1.0)
		if sim.over != "":
			_finish()
	elif mode == "end":
		ended_t += dt
	var asking: bool = mode != "walk" or not sim.pending.is_empty()
	var off := Vector2.ZERO  # (keep them clear of whatever's over the picture)
	if wide():
		off.x = -view.view.x * 0.2 if asking else 0.0
	else:
		off.y = -view.view.y * (0.2 if asking else 0.04)
	view.lean = off
	view.advance(dt * rate)
	ui.queue_redraw()


func _saw(e: Dictionary) -> void:
	view.saw(e)
	match e.what:
		"say":
			told = Level.SAID[e.id]
			told_t = 5.0
		"hurt":
			hold = 0.07
		"die":
			hold = 0.25 if e.who.size > 1 else 0.05
		"break":
			hold = 0.08


func _finish() -> void:
	mode = "end"
	ended_t = 0.0
	walks += 1
	for w in sim.found:
		if not w in known:
			known.append(w)
			new_found.append(w)
	if sim.over == "win":
		fires += 1
	else:
		falls.append(sim.hero.pos)
		while falls.size() > 5:
			falls.pop_front()
	_save()


# ── What's pressed ───────────────────────────────────────────────────────────

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch and e.pressed:
		for i in range(buttons.size() - 1, -1, -1):
			if (buttons[i][0] as Rect2).has_point(e.position):
				(buttons[i][1] as Callable).call()
				get_viewport().set_input_as_handled()
				return


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and settings:
		settings = false


# ── Drawn over the picture ───────────────────────────────────────────────────

func _paint() -> void:
	buttons.clear()
	match mode:
		"fire":
			_fire_page()
		"walk":
			_walk_page()
		"end":
			_end_page()
	if settings:
		_settings_page()


func _text(p: Vector2, t: String, size: float, c := INK, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	var s := int(u(size))
	ui.draw_string_outline(font, p + Vector2(0, u(size) * 0.8), t, align, w, s, int(u(3)), Color(0.03, 0.03, 0.06, 0.8))
	ui.draw_string(font, p + Vector2(0, u(size) * 0.8), t, align, w, s, c)


## Wrapped text; gives back its height.
func _para(p: Vector2, w: float, t: String, size: float, c := INK, align := HORIZONTAL_ALIGNMENT_LEFT, draw := true) -> float:
	var s := int(u(size))
	if draw:
		ui.draw_multiline_string_outline(font, p + Vector2(0, font.get_ascent(s)), t, align, w, s, -1, int(u(3)), Color(0.03, 0.03, 0.06, 0.8))
		ui.draw_multiline_string(font, p + Vector2(0, font.get_ascent(s)), t, align, w, s, -1, c)
	return font.get_multiline_string_size(t, align, w, s).y


func _panel(r: Rect2, edge := EDGE, fill := PANEL) -> void:
	ui.draw_rect(r, fill)
	ui.draw_rect(r, edge, false, maxf(1.0, u(1.5)))


func _button(r: Rect2, t: String, do: Callable, loud := false, size := 16.0) -> void:
	_panel(r, GOLD if loud else EDGE, Color(0.36, 0.17, 0.1, 0.97) if loud else PANEL)
	_text(Vector2(r.position.x, r.get_center().y - u(size) * 0.45), t, size, INK if not loud else Color("fff3d6"), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	buttons.append([r, do])


func _bar(r: Rect2, k: float, c: Color) -> void:
	ui.draw_rect(r.grow(u(1.5)), Color(0.05, 0.05, 0.08, 0.9))
	ui.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(k, 0.0, 1.0), r.size.y)), c)


## A weapon: its name, how they'll fight with it, and three bars.
func _weapon_card(r: Rect2, id: String, head: String, on: bool, do: Callable) -> void:
	var w: Dictionary = Sim.WEAPONS[id]
	_panel(r, GOLD if on else EDGE, Color(0.16, 0.12, 0.13, 0.96) if on else PANEL)
	var p := r.position + Vector2(u(10), u(9))
	var inside := r.size.x - u(20)
	if head != "":
		_text(p, head, 13, GOLD)
		p.y += u(19)
	_text(p, w.name, 14)
	p.y += u(20)
	p.y += _para(p, inside, w.how, 12, DIM) + u(5)
	for i in 3:
		_text(p, ["POWER", "SPEED", "REACH"][i], 9, DIM)
		for k in 5:
			ui.draw_rect(Rect2(p + Vector2(u(44) + k * u(11), u(1)), Vector2(u(9), u(6))), GOLD if k < w.bars[i] else Color(0.25, 0.23, 0.28))
		p.y += u(12)
	buttons.append([r, do])


## Where a page's panel goes: the bottom when tall, the right when wide.
func _page(h: float) -> Rect2:
	var s := safe()
	if wide():
		var w := minf(u(350), s.size.x * 0.55)
		h = minf(h, s.size.y)
		return Rect2(s.end.x - w, s.get_center().y - h / 2, w, h)
	return Rect2(s.position.x, s.end.y - h, s.size.x, h)


func _fire_page() -> void:
	var s := safe()
	_text(s.position, "PILGRIM", 26, GOLD)
	_text(s.position + Vector2(0, u(30)), "v" + Update.current() + ("   walks %d   fires lit %d" % [walks, fires] if walks > 0 else ""), 11, DIM)
	var set_at := Rect2(s.end.x - u(88), s.position.y, u(88), u(30))
	var new_at := Rect2(s.end.x - u(150), s.position.y + u(36), u(150), u(30))
	if wide():  # (the cards have the right side: these go bottom left)
		set_at.position = Vector2(s.position.x, s.end.y - u(30))
		new_at.position = Vector2(s.position.x, s.end.y - u(66))
	_button(set_at, "SETTINGS", func(): settings = true, false, 12)
	if updater.state in ["new", "downloading", "ready", "download_failed"]:
		_button(new_at, updater.label(), updater.tap, true, 12)
	var rows := ceili(known.size() / 2.0)
	var card := u(122)
	var r := _page(u(30) + rows * (card + u(8)) + u(56))
	_text(r.position, "LEAVE WITH", 14, DIM)
	var cw := (r.size.x - u(8)) / 2
	for i in known.size():
		var id: String = known[i]
		var at := r.position + Vector2((i % 2) * (cw + u(8)), u(22) + (i / 2) * (card + u(8)))
		_weapon_card(Rect2(at, Vector2(cw if known.size() > 1 else r.size.x, card)), id, "", id == start_with, func():
			start_with = id
			_save())
	_button(Rect2(r.position.x, r.end.y - u(50), r.size.x, u(50)), "SET OUT", set_out, true, 19)


func _walk_page() -> void:
	var s := safe()
	var z := float(zoom())
	for w in view.words:
		var p: Vector2 = (w.pos - view.cam) * z
		var c: Color = w.color
		c.a = clampf(w.t * 4.0, 0.0, 1.0)
		_text(p - Vector2(u(40), 0), w.text, 15, c, HORIZONTAL_ALIGNMENT_CENTER, u(80))
	var bar := u(170)
	_bar(Rect2(s.position, Vector2(bar, u(10))), sim.hero.hp / Sim.HP, Color("c43c3c"))
	_bar(Rect2(s.position + Vector2(0, u(15)), Vector2(bar * 0.85, u(6))), sim.stam / Sim.STAM, Color("6fae5c"))
	for i in Sim.FLASKS:
		var f := Rect2(s.position + Vector2(u(1) + i * u(16), u(28)), Vector2(u(10), u(13)))
		ui.draw_rect(f.grow(u(1.5)), Color(0.05, 0.05, 0.08, 0.9))
		ui.draw_rect(f, GOLD if i < sim.flasks else Color(0.2, 0.19, 0.24))
	_text(s.position + Vector2(u(40), u(29)), Sim.WEAPONS[sim.weapon].name, 12)
	_button(Rect2(s.end.x - u(52), s.position.y, u(52), u(34)), "x2" if fast else "x1", func(): fast = not fast, fast, 15)
	for f in sim.fighting():
		if f.size > 1:
			var w := minf(s.size.x, u(420))
			var b := Vector2(s.get_center().x - w / 2, s.end.y - u(16))
			_text(b - Vector2(0, u(20)), f.def.name, 14)
			_bar(Rect2(b, Vector2(w, u(9))), f.hp / f.max_hp, Color("c43c3c"))
		elif f.hp < f.max_hp:
			var p: Vector2 = (view.at(f) - view.cam) * z + Vector2(0, -10 * z)
			_bar(Rect2(p - Vector2(u(13), 0), Vector2(u(26), u(3))), f.hp / f.max_hp, Color("c43c3c"))
	if sim.pending.is_empty():
		if told_t > 0.0:
			var w := minf(s.size.x, u(430))
			var h := _para(Vector2.ZERO, w, told, 16, INK, HORIZONTAL_ALIGNMENT_CENTER, false)
			var c := INK
			c.a = clampf(told_t * 2.0, 0.0, 1.0)
			_para(Vector2(s.get_center().x - w / 2, s.end.y - u(48) - h), w, told, 16, c, HORIZONTAL_ALIGNMENT_CENTER)
		return
	if sim.pending.kind == "fork":
		var r := _page(u(190))
		_text(r.position, "WHICH WAY?", 18, GOLD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		var cw := (r.size.x - u(8)) / 2
		for i in 2:
			var way: String = ["left", "right"][i]
			var c := Rect2(r.position + Vector2(i * (cw + u(8)), u(30)), Vector2(cw, u(160)))
			_panel(c)
			_arrow(c.position + Vector2(cw / 2, u(24)), -1.0 if i == 0 else 1.0)
			_text(c.position + Vector2(0, u(46)), Level.FORK[way][0], 15, INK, HORIZONTAL_ALIGNMENT_CENTER, cw)
			_para(c.position + Vector2(u(10), u(70)), cw - u(20), Level.FORK[way][1], 13, DIM, HORIZONTAL_ALIGNMENT_CENTER)
			buttons.append([c, func(): answer(way)])
	else:
		var r := _page(u(178))
		_text(r.position, "SOMETHING LEFT BEHIND", 16, GOLD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		var cw := (r.size.x - u(8)) / 2
		var c := Rect2(r.position + Vector2(0, u(28)), Vector2(cw, u(150)))
		_weapon_card(c, sim.weapon, "KEEP", false, func(): answer("keep"))
		c.position.x += cw + u(8)
		_weapon_card(c, sim.pending.id, "TAKE", false, func(): answer("take"))


func _arrow(p: Vector2, d: float) -> void:
	ui.draw_colored_polygon(PackedVector2Array([p + Vector2(d * u(16), 0), p + Vector2(0, -u(11)), p + Vector2(0, u(11))]), GOLD)
	ui.draw_rect(Rect2(p + Vector2(-u(14) if d > 0 else 0.0, -u(4)), Vector2(u(14), u(8))), GOLD)


func _end_page() -> void:
	if ended_t < 1.2:
		return
	var won: bool = sim.over == "win"
	var r := _page(u(190))
	_panel(r, GOLD if won else Color("8a2f35"))
	var x := r.position.x + u(14)
	var w := r.size.x - u(28)
	_text(Vector2(x, r.position.y + u(14)), "THE FIRE IS LIT" if won else "THEY FELL", 24, GOLD if won else Color("e0564e"), HORIZONTAL_ALIGNMENT_CENTER, w)
	var line := "%s, with %d flask%s to spare." % [Sim.WEAPONS[sim.weapon].name, sim.flasks, "" if sim.flasks == 1 else "s"]
	if not won:
		line = "%s got them %s." % [sim.ended.by, sim.ended.how]
	var y := r.position.y + u(50)
	y += _para(Vector2(x, y), w, line, 15, INK, HORIZONTAL_ALIGNMENT_CENTER) + u(6)
	if not new_found.is_empty():
		var names := new_found.map(func(id): return Sim.WEAPONS[id].name)
		_para(Vector2(x, y), w, "Waiting at the fire now: " + ", ".join(names), 13, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_button(Rect2(x, r.end.y - u(58), w, u(46)), "BACK TO THE FIRE", back, true, 17)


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
	_button(Rect2(r.position + Vector2(u(14), u(172)), Vector2(u(292), u(44))), "DONE", func(): settings = false, true, 16)


# ── Kept between plays ───────────────────────────────────────────────────────

func _save() -> void:
	if not keep:
		return
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"known": known, "start": start_with, "walks": walks, "fires": fires, "orient": orient,
			"falls": falls.map(func(p): return [p.x, p.y])}))


func _load() -> void:
	if not keep or not FileAccess.file_exists(SAVE):
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	if typeof(d) != TYPE_DICTIONARY:
		return
	for id in d.get("known", []):
		if id in ORDER and not id in known:
			known.append(id)
	if d.get("start", "") in known:
		start_with = d.start
	walks = int(d.get("walks", 0))
	fires = int(d.get("fires", 0))
	if d.get("orient", "") in ORIENTS:
		orient = d.orient
	for p in d.get("falls", []):
		falls.append(Vector2i(int(p[0]), int(p[1])))
