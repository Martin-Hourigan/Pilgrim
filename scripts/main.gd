extends Node
## The menu and settings, with the phone update. The game itself isn't built
## yet (see PLAN.md).

const Update = preload("res://scripts/update.gd")
const Updater = preload("res://scripts/updater.gd")
const SAVE := "user://game.json"
const ORIENTS := ["auto", "portrait", "landscape"]
const TITLE := "NEW GAME"  # (placeholder until it has a name)

const INK := Color("f1ead9")
const DIM := Color("a39c98")
const GOLD := Color("ffc766")
const PANEL := Color(0.07, 0.065, 0.1, 0.9)
const EDGE := Color("6a5f66")

var mode := "menu"
var orient := "auto"
var settings := false
var keep := true  # (off in tests: nothing saved)

var ui: Control
var updater: Node
var font: Font
var buttons: Array = []  # [rect, callable], as last drawn


func _ready() -> void:
	keep = DisplayServer.get_name() != "headless"
	_load()
	_turn()
	RenderingServer.set_default_clear_color(Color("0b0a10"))
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = Control.new()
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui)
	ui.draw.connect(_paint)
	font = ThemeDB.fallback_font
	updater = Updater.new()
	add_child(updater)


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
	return r.grow(-u(10))


func _turn() -> void:
	if OS.has_feature("mobile"):
		DisplayServer.screen_set_orientation({"auto": DisplayServer.SCREEN_SENSOR, "portrait": DisplayServer.SCREEN_SENSOR_PORTRAIT,
			"landscape": DisplayServer.SCREEN_SENSOR_LANDSCAPE}[orient])


func _process(_dt: float) -> void:
	ui.queue_redraw()


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ESCAPE:
		settings = not settings
		return
	if not e is InputEventScreenTouch or not e.pressed:
		return
	for i in range(buttons.size() - 1, -1, -1):
		if (buttons[i][0] as Rect2).has_point(e.position):
			(buttons[i][1] as Callable).call()
			return


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		settings = not settings


func _paint() -> void:
	buttons.clear()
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
	_panel(r, GOLD if loud else EDGE, Color(0.36, 0.17, 0.1, 0.97) if loud else PANEL)
	_text(Vector2(r.position.x, r.get_center().y - u(size) * 0.45), t, size, INK if not loud else Color("fff3d6"), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	buttons.append([r, do])


func _menu_page() -> void:
	var s := safe()
	_text(s.position, TITLE, 30, GOLD)
	_text(s.position + Vector2(0, u(34)), "v" + Update.current(), 11, DIM)
	_button(Rect2(s.end.x - u(88), s.position.y, u(88), u(30)), "SETTINGS", func(): settings = true, false, 12)
	if updater.state in ["new", "downloading", "ready", "download_failed"]:
		_button(Rect2(s.end.x - u(150), s.position.y + u(36), u(150), u(30)), updater.label(), updater.tap, true, 12)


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
