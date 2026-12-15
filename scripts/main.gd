extends Node
## The fire, the walk and how it ended; the hand of cards and dragging them.
## mode: "fire", "walk", "end".

const Sim = preload("res://scripts/sim.gd")
const Art = preload("res://scripts/art.gd")
const View = preload("res://scripts/view.gd")
const Update = preload("res://scripts/update.gd")
const Updater = preload("res://scripts/updater.gd")
const SAVE := "user://pilgrim.json"
const ORIENTS := ["auto", "portrait", "landscape"]

const INK := Color("f1ead9")
const DIM := Color("a39c98")
const GOLD := Color("ffc766")
const PANEL := Color(0.07, 0.065, 0.1, 0.93)
const EDGE := Color("6a5f66")

var mode := "fire"
var sim = null
var walks := 0
var fires := 0
var orient := "auto"
var settings := false
var clock := 0.0
var hold := 0.0  # (a beat of stillness on a hard blow)
var told := ""  # the line being said
var told_t := 0.0
var ended_t := 0.0
var drag := -1  # the card held (its place in the hand)
var drag_at := Vector2.ZERO
var finger := -1
var slides: Array = []  # where each card's drawn, easing to its place
var shakes := {}  # slot or "hand" -> seconds of wiggle (no, not there)
var glows := {}  # slot -> seconds of glow (something's just gone on)
var icons: Dictionary
var keep := true  # (off in tests: nothing saved)
var style := "cards"  # "cards", or "run": a weapon from the fire and picks on the way
var arm := "sword"  # (the weapon a run starts with)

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
	ui.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.add_child(ui)
	ui.draw.connect(_paint)
	font = ThemeDB.fallback_font
	updater = Updater.new()
	add_child(updater)
	icons = Art.icons()
	_fit()
	_fresh()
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

## The next path, ready and waiting past the fire.
func _fresh() -> void:
	sim = Sim.new(randi(), arm if style == "run" else "")
	view.resting = true
	view.start(sim)


func set_out() -> void:
	mode = "walk"
	settings = false
	clock = 0.0
	hold = 0.0
	drag = -1
	slides.clear()
	view.resting = false


func answer(what: String) -> void:
	sim.choose(what)
	_let_go()


func back() -> void:
	mode = "fire"
	told_t = 0.0
	_fresh()


func _process(dt: float) -> void:
	_fit()
	told_t -= dt
	for d in [shakes, glows]:
		for k in d.keys():
			d[k] -= dt
			if d[k] <= 0.0:
				d.erase(k)
	if mode == "walk" and not settings:
		hold -= dt
		if hold <= 0.0 and sim.pending.is_empty():
			clock += minf(dt, 0.5)
			while clock >= Sim.TICK and sim.over == "" and sim.pending.is_empty():
				clock -= Sim.TICK
				sim.step()
				_see()
			view.part = clampf(clock / Sim.TICK, 0.0, 1.0)
		if sim.over != "":
			_finish()
	elif mode == "end":
		ended_t += dt
	for i in maxi(slides.size(), sim.hand.size()):
		if i >= sim.hand.size():
			slides.resize(sim.hand.size())
			break
		if i >= slides.size():  # (dealt in from the right)
			slides.append(card_rect(i).position + Vector2(u(80), 0))
		slides[i] = (slides[i] as Vector2).lerp(card_rect(i).position, 1.0 - exp(-16.0 * dt))
	if not sim.pending.is_empty() or mode != "walk":
		_let_go()
	var asking: bool = mode != "walk" or not sim.pending.is_empty()
	var off := Vector2.ZERO  # (keep them clear of whatever's over the picture)
	if wide():
		off.x = -view.view.x * 0.2 if asking else 0.0
		off.y = 0.0 if asking else -view.view.y * 0.1
	else:
		off.y = -view.view.y * (0.2 if asking else 0.09)
	view.lean = off
	view.advance(dt)
	ui.queue_redraw()


func _see() -> void:
	for e in sim.events:
		_saw(e)
	sim.events.clear()


func _saw(e: Dictionary) -> void:
	view.saw(e)
	match e.what:
		"say":
			told = e.text
			told_t = 4.5
		"worn":
			shakes[e.slot] = 0.5
			if e.broke:
				hold = 0.12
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
	if sim.over == "win":
		fires += 1
	_save()


# ── What's pressed ───────────────────────────────────────────────────────────

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventScreenDrag:
		if drag >= 0 and (finger < 0 or e.index == finger):
			drag_at = e.position
		return
	if not e is InputEventScreenTouch:
		return
	if not e.pressed:
		if drag >= 0 and e.index == finger:
			drag_at = e.position
			_drop()
		return
	for i in range(buttons.size() - 1, -1, -1):
		if (buttons[i][0] as Rect2).has_point(e.position):
			(buttons[i][1] as Callable).call()
			return
	if mode == "walk" and not settings and sim.pending.is_empty() and drag < 0:
		for i in sim.hand.size():
			if card_rect(i).grow(u(3)).has_point(e.position):
				drag = i
				drag_at = e.position
				finger = e.index
				return


## What the held card's over: a slot's name, another card's place, or null.
func _over() -> Variant:
	for slot in Sim.SLOTS:
		if slot_rect(slot).grow(u(4)).has_point(drag_at):
			return slot
	for i in sim.hand.size():
		if i != drag and card_rect(i).grow(u(3)).has_point(drag_at):
			return i
	return null


func _drop() -> void:
	var on: Variant = _over()
	var i := drag
	var from := drag_at - card_rect(0).size / 2
	_let_go()
	if on is String:
		if sim.play(i, on):
			slides.remove_at(i)
			glows[on] = 0.4
			_see()
			return
		shakes[on] = 0.4
	elif on is int:
		if sim.combine(i, on):
			slides.remove_at(i)
			glows["hand"] = 0.3
			return
		shakes["hand"] = 0.4
	if i < slides.size():
		slides[i] = from


func _let_go() -> void:
	drag = -1
	finger = -1


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		settings = not settings
	elif what == NOTIFICATION_APPLICATION_PAUSED and mode == "walk":
		settings = true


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


func _pic(id: String, r: Rect2, c := Color.WHITE) -> void:
	if not icons.has(id):
		return
	var t: Texture2D = icons[id]
	var k := maxf(1.0, floorf(minf(r.size.x / t.get_width(), r.size.y / t.get_height())))
	var s := t.get_size() * k
	ui.draw_texture_rect(t, Rect2((r.get_center() - s / 2).round(), s), false, c)


func _jig(what: String) -> Vector2:
	return Vector2(sin(shakes[what] * 60.0) * u(5), 0) if shakes.has(what) else Vector2.ZERO


# ── The hand and the places to put it ────────────────────────────────────────
# Tall: the four places in a row, the hand under them. Wide: all in one row.

func card_rect(i: int) -> Rect2:
	var s := safe()
	if wide():
		var w := minf(u(62), (s.size.x * 0.55 - u(24)) / 5)
		return Rect2(s.end.x - (w + u(6)) * (Sim.HAND - i) + u(6), s.end.y - u(78), w, u(78))
	var w2 := (s.size.x - u(24)) / 5
	return Rect2(s.position.x + i * (w2 + u(6)), s.end.y - u(84), w2, u(84))


func slot_rect(slot: String) -> Rect2:
	var i := Sim.SLOTS.find(slot)
	var s := safe()
	if wide():
		var room := card_rect(0).position.x - s.position.x - u(16)
		var w := minf(u(74), (room - u(18)) / 4)
		return Rect2(s.position.x + i * (w + u(6)), s.end.y - u(78), w, u(78))
	var w2 := (s.size.x - u(18)) / 4
	return Rect2(s.position.x + i * (w2 + u(6)), s.end.y - u(84) - u(16) - u(70), w2, u(70))


func _tint(id: String) -> Color:
	var el := id.trim_suffix("2")
	if Art.EL.has(el):
		return Art.EL[el][0]
	return Color("8a6040") if id in ["wood", "bow"] else Color("7d889b")


func _card(r: Rect2, id: String, lift := false) -> void:
	var c := _tint(id)
	ui.draw_rect(r.grow(u(1)), Color(0, 0, 0, 0.6))
	ui.draw_rect(r, c.darkened(0.62))
	ui.draw_rect(Rect2(r.position, Vector2(r.size.x, u(4))), c)
	ui.draw_rect(r, GOLD if lift else c, false, maxf(1.0, u(1.5)))
	var pic := Rect2(r.position + Vector2(0, u(6)), Vector2(r.size.x, r.size.y - u(26)))
	if id.ends_with("2"):  # (two of it)
		_pic(id.trim_suffix("2"), Rect2(pic.position - Vector2(u(8), u(3)), pic.size), Color(1, 1, 1, 0.7))
		_pic(id.trim_suffix("2"), Rect2(pic.position + Vector2(u(6), u(3)), pic.size))
	else:
		_pic(id, pic)
	var t := Sim.card_name(id)
	_text(Vector2(r.position.x, r.end.y - u(17)), t, 8.0 if t.length() > 9 else (9.5 if t.length() > 7 else 11.0), INK, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)


func _slot(slot: String) -> void:
	var r := slot_rect(slot)
	r.position += _jig(slot)
	var held: Dictionary = sim.hand[drag] if drag >= 0 else {}
	var fits: bool = not held.is_empty() and sim.would(held, slot) != ""
	var on := {"el": "", "left": 0}
	var pic: String = slot
	var top := 0
	var name_ := slot.to_upper()
	match slot:
		"weapon":
			on = sim.weapon
			pic = sim.weapon.id
			top = Sim.WEAPONS[sim.weapon.id].lasts
			name_ = Sim.WEAPONS[sim.weapon.id].name
		"shield":
			on = sim.shield
			top = Sim.SHIELD_MADE if sim.shield.mat != "" else Sim.SHIELD_LASTS
			if sim.shield.mat != "":
				name_ = sim.shield.mat.to_upper() + " SHIELD"
		"dodge":
			on = sim.dodge
			top = Sim.DODGE_LASTS
	var c := PANEL
	if on.el != "":
		c = (Art.EL[on.el][0] as Color).darkened(0.55)
		c.a = 0.95
	var low: bool = on.left > 0 and on.left <= 2
	var edge := EDGE if on.el == "" else Art.EL[on.el][0] as Color
	if fits:
		edge = GOLD
	elif low and fmod(view.time, 0.4) < 0.2:
		edge = Color("ff6a55")
	if glows.has(slot):
		c = c.lerp(Color("fff6df"), glows[slot])
	if not held.is_empty() and not fits:
		c = c.darkened(0.5)
	_panel(r, edge, c)
	if fits:
		ui.draw_rect(r.grow(u(2)), GOLD, false, u(1.5))
	_pic(pic, Rect2(r.position + Vector2(0, u(3)), Vector2(r.size.x, r.size.y - u(27))), Color.WHITE if held.is_empty() or fits else Color(1, 1, 1, 0.35))
	if on.el != "":  # (what's on it, in the corner)
		_pic(on.el, Rect2(r.position + Vector2(u(2), u(2)), Vector2(u(19), u(19))))
		if on.big:
			_text(r.position + Vector2(u(21), u(3)), "+", 13, GOLD)
	_text(Vector2(r.position.x, r.end.y - u(23)), name_, 8.5 if name_.length() > 9 else 10, INK, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	if on.left > 0:
		_bar(Rect2(r.position + Vector2(u(6), r.size.y - u(8)), Vector2(r.size.x - u(12), u(4))), on.left / float(top), Color("e0564e") if low else Color("c9ced8"))


## RUN: the weapon, the dodge and the spell, in a row; the spell's pressed to cast.
func place_rect(i: int) -> Rect2:
	var s := safe()
	var room := s.size.x * 0.5 if wide() else s.size.x
	var w := (room - u(16)) / 3
	return Rect2(s.end.x - room + i * (w + u(8)), s.end.y - u(96), w, u(96))


func _places() -> void:
	for i in 3:
		var place: String = Sim.RUN_PLACES[i]
		var on: Dictionary = {"weapon": sim.weapon, "dodge": sim.dodge, "spell": sim.spell}[place]
		var r := place_rect(i)
		r.position += _jig(place)
		var c := PANEL
		if on.el != "":
			c = (Art.EL[on.el][0] as Color).darkened(0.55)
			c.a = 0.95
		if glows.has(place):
			c = c.lerp(Color("fff6df"), glows[place])
		var ready: bool = place == "spell" and sim.charges > 0 and on.el != "" and not sim.fighting().is_empty()
		_panel(r, GOLD if ready else (EDGE if on.el == "" else Art.EL[on.el][0] as Color), c)
		var pic: String = sim.weapon.id if place == "weapon" else (on.el if place == "spell" and on.el != "" else place)
		var dim := Color.WHITE if place != "spell" or ready else Color(1, 1, 1, 0.45)
		_pic(pic, Rect2(r.position + Vector2(0, u(4)), Vector2(r.size.x, r.size.y - u(34))), dim)
		if on.el != "" and place != "spell":
			_pic(on.el, Rect2(r.position + Vector2(u(2), u(2)), Vector2(u(19), u(19))))
		if on.big:
			_text(r.position + Vector2(u(21), u(3)), "+", 13, GOLD)
		var name_: String = Sim.WEAPONS[sim.weapon.id].name if place == "weapon" else place.to_upper()
		_text(Vector2(r.position.x, r.end.y - u(30)), name_, 8.5 if name_.length() > 9 else 10, INK, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		if place == "spell":
			for n in Sim.CHARGES:
				var p := Rect2(r.get_center().x + (n - 1) * u(14) - u(5), r.end.y - u(13), u(10), u(7))
				ui.draw_rect(p.grow(u(1.5)), Color(0.05, 0.05, 0.08, 0.9))
				ui.draw_rect(p, Color("b9a6ff") if n < sim.charges else Color(0.2, 0.19, 0.24))
			buttons.append([r, func():
				if sim.cast():
					glows["spell"] = 0.4
					_see()
				else:
					shakes["spell"] = 0.4])


func _hand() -> void:
	for slot in Sim.SLOTS:
		_slot(slot)
	var j := _jig("hand")
	for i in Sim.HAND:
		var r := card_rect(i)
		ui.draw_rect(r, Color(0.07, 0.065, 0.1, 0.55))
		if i == sim.hand.size():  # (the next one, on its way)
			var k: float = 1.0 - sim.draw_t / float(Sim.DRAW)
			ui.draw_rect(Rect2(r.position + Vector2(0, r.size.y * (1.0 - k)), Vector2(r.size.x, r.size.y * k)), Color(0.5, 0.46, 0.5, 0.22))
		ui.draw_rect(r, Color(0.42, 0.37, 0.4, 0.5), false, 1.0)
	for i in mini(slides.size(), sim.hand.size()):
		if i == drag:
			continue
		var r := Rect2((slides[i] as Vector2) + j, card_rect(i).size)
		var mixes: bool = drag >= 0 and Sim.mix(sim.hand[drag], sim.hand[i]) != ""
		_card(r, sim.hand[i].id, mixes)
		if drag >= 0 and not mixes:
			ui.draw_rect(r, Color(0, 0, 0, 0.45))
	if drag < 0:
		return
	var size := card_rect(0).size
	var at := Rect2(drag_at - Vector2(size.x / 2, size.y * 0.85), size)  # (kept above the finger)
	var on: Variant = _over()
	var says := ""
	if on is String:
		says = sim.would(sim.hand[drag], on)
	elif on is int:
		says = Sim.card_name(Sim.mix(sim.hand[drag], sim.hand[on]))
	_card(at, sim.hand[drag].id, says != "")
	if says != "":  # (what it'd be, before letting go)
		var w := font.get_string_size(says, HORIZONTAL_ALIGNMENT_LEFT, -1, int(u(17))).x + u(24)
		var b := Rect2(clampf(at.get_center().x - w / 2, safe().position.x, safe().end.x - w), at.position.y - u(38), w, u(30))
		_panel(b, GOLD, Color(0.2, 0.12, 0.1, 0.97))
		_text(b.position + Vector2(0, u(6)), says, 17, Color("fff3d6"), HORIZONTAL_ALIGNMENT_CENTER, w)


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
	var r := _page(u(236))
	var tabs := Rect2(r.position - Vector2(0, u(44)), Vector2(r.size.x, u(38)))
	for k in 2:
		var st: String = ["cards", "run"][k]
		_button(Rect2(tabs.position + Vector2(k * (tabs.size.x / 2 + u(3)), 0), Vector2(tabs.size.x / 2 - u(3), tabs.size.y)), st.to_upper(), func():
			if style != st:
				style = st
				_save()
				_fresh(), style == st, 14)
	if style == "run":
		_panel(Rect2(r.position, Vector2(r.size.x, u(176))))
		var n := Sim.RUN_WEAPONS.size()
		var bw := (r.size.x - u(16) - u(6) * 3) / 4
		for i in n:
			var id: String = Sim.RUN_WEAPONS[i]
			var b := Rect2(r.position + Vector2(u(8) + (i % 4) * (bw + u(6)), u(8) + (i / 4) * u(82)), Vector2(bw, u(78)))
			_panel(b, GOLD if arm == id else EDGE, Color(0.36, 0.17, 0.1, 0.97) if arm == id else PANEL)
			_pic(id, Rect2(b.position + Vector2(0, u(4)), Vector2(bw, u(50))))
			var nm: String = Sim.WEAPONS[id].name
			_text(Vector2(b.position.x, b.end.y - u(20)), nm, 8.0 if nm.length() > 9 else 10, INK, HORIZONTAL_ALIGNMENT_CENTER, bw)
			buttons.append([b, func():
				if arm != id:
					arm = id
					_save()
					_fresh()])
		_button(Rect2(r.position.x, r.end.y - u(50), r.size.x, u(50)), "SET OUT", set_out, true, 19)
		return
	# what makes what, in pictures
	var made := [["wood", "steel", "sword"], ["wood", "wood", "bow"], ["steel", "steel", "daggers"], ["wood", "wood", "steel", "spear"], ["wood", "steel", "steel", "greatsword"]]
	var mixed := [["fire", "ice", "water"], ["fire", "lightning", "explosion"], ["ice", "lightning", "storm"], ["wood", "club"], ["steel", "knife"]]
	_panel(Rect2(r.position, Vector2(r.size.x, u(176))))
	var half := r.size.x * 0.56
	for k in 2:
		var rows: Array = [made, mixed][k]
		for i in rows.size():
			var row: Array = rows[i]
			var p := r.position + Vector2(u(8) + k * half, u(8) + i * u(32))
			for n in row.size():
				var last: bool = n == row.size() - 1
				_pic(row[n], Rect2(p, Vector2(u(27), u(27))))
				p.x += u(28)
				if not last:
					_text(p + Vector2(0, u(7)), "=" if n == row.size() - 2 else "+", 14, GOLD if n == row.size() - 2 else DIM)
					p.x += u(11)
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
	for i in Sim.FLASKS_MAX:
		var f := Rect2(s.position + Vector2(u(1) + i * u(16), u(28)), Vector2(u(10), u(13)))
		ui.draw_rect(f.grow(u(1.5)), Color(0.05, 0.05, 0.08, 0.9))
		ui.draw_rect(f, GOLD if i < sim.flasks else Color(0.2, 0.19, 0.24))
	_button(Rect2(s.end.x - u(40), s.position.y, u(40), u(34)), "II", func(): settings = true, false, 14)
	for f in sim.fighting():
		if f.size > 1:
			var w := minf(s.size.x, u(420))
			var b := Vector2(s.get_center().x - w / 2, slot_rect("weapon").position.y - u(20)) if not wide() else Vector2(s.get_center().x - w / 2, s.position.y + u(20))
			_text(b - Vector2(0, u(19)), f.def.name, 13)
			_bar(Rect2(b, Vector2(w, u(8))), f.hp / f.max_hp, Color("c43c3c"))
		elif f.hp < f.max_hp:
			var p: Vector2 = (view.at(f) - view.cam) * z + Vector2(0, -10 * z)
			_bar(Rect2(p - Vector2(u(13), 0), Vector2(u(26), u(3))), f.hp / f.max_hp, Color("c43c3c"))
	if sim.pending.is_empty():
		if told_t > 0.0:
			var w := minf(s.size.x, u(430))
			var c := INK
			c.a = clampf(told_t * 2.0, 0.0, 1.0)
			_para(Vector2(s.get_center().x - w / 2, s.position.y + u(52)), w, told, 15, c, HORIZONTAL_ALIGNMENT_CENTER)
		if sim.run:
			_places()
		else:
			_hand()
		return
	if sim.pending.kind == "pick":
		var r := _page(u(186))
		_text(r.position, "TAKE ONE", 18, GOLD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		var w := minf(u(104), (r.size.x - u(20)) / 3)
		for i in 3:
			var o: Dictionary = sim.pending.of[i]
			var on: Dictionary = {"weapon": sim.weapon, "dodge": sim.dodge, "spell": sim.spell}[o.place]
			var c := Rect2(r.get_center().x + (i - 1) * (w + u(10)) - w / 2, r.position.y + u(56), w, u(126))
			var place := Rect2(c.position - Vector2(0, u(26)), Vector2(w, u(24)))
			_panel(place)
			_pic(sim.weapon.id if o.place == "weapon" else o.place, Rect2(place.position + Vector2(u(3), u(1)), Vector2(u(22), u(22))))
			_text(place.position + Vector2(u(22), u(5)), o.place.to_upper(), 11, INK, HORIZONTAL_ALIGNMENT_CENTER, w - u(22))
			_card(c, o.el + ("2" if on.el == o.el else ""))
			var k := str(i)
			buttons.append([c.merge(place), func(): answer(k)])
		return
	if sim.pending.kind == "fork":
		var r := _page(u(190))
		_text(r.position, "WHICH WAY?", 18, GOLD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		var cw := (r.size.x - u(8)) / 2
		for i in 2:
			var way: String = ["left", "right"][i]
			var it: Dictionary = sim.level.forks[sim.pending.fork][way]
			var c := Rect2(r.position + Vector2(i * (cw + u(8)), u(30)), Vector2(cw, u(160)))
			_panel(c)
			_arrow(c.position + Vector2(cw / 2, u(24)), -1.0 if i == 0 else 1.0)
			# who's down there, drawn as they are
			var k := maxf(1.0, floorf(u(26) / 12.0))
			var who: String = it.foes
			for n in who.length():
				var t: Texture2D = view.looks[who[n]].front
				var row := n / 3
				var across := mini(3, who.length() - row * 3)
				var p := c.position + Vector2(cw / 2 + (n % 3 - (across - 1) / 2.0) * u(38), u(64) + row * u(36))
				ui.draw_texture_rect(t, Rect2((p - t.get_size() * k / 2).round(), t.get_size() * k), false)
			if it.flask:
				_pic("flask", Rect2(c.position + Vector2(0, u(124)), Vector2(cw, u(30))))
			buttons.append([c, func(): answer(way)])
	else:
		var r := _page(u(160))
		_text(r.position, "TAKE ONE", 18, GOLD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		var w := u(96)
		for i in 3:
			var id: String = sim.pending.of[i]
			var c := Rect2(r.get_center().x + (i - 1) * (w + u(10)) - w / 2, r.position.y + u(30), w, u(126))
			_card(c, id)
			buttons.append([c, func(): answer(id)])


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
	var line := "%d felled, and %d flask%s to spare." % [sim.slain, sim.flasks, "" if sim.flasks == 1 else "s"]
	if not won:
		line = "%s got them %s." % [sim.ended.by, sim.ended.how]
	var y := r.position.y + u(50)
	_para(Vector2(x, y), w, line, 15, INK, HORIZONTAL_ALIGNMENT_CENTER)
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
	if mode == "walk":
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
		f.store_string(JSON.stringify({"walks": walks, "fires": fires, "orient": orient, "style": style, "arm": arm}))


func _load() -> void:
	if not keep or not FileAccess.file_exists(SAVE):
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	if typeof(d) != TYPE_DICTIONARY:
		return
	walks = int(d.get("walks", 0))
	fires = int(d.get("fires", 0))
	if d.get("orient", "") in ORIENTS:
		orient = d.orient
	if d.get("style", "") in ["cards", "run"]:
		style = d.style
	if d.get("arm", "") in Sim.RUN_WEAPONS:
		arm = d.arm
