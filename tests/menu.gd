extends "res://tests/suite.gd"
## The menu: it starts, settings open and close.
##   python tools/test.py menu


func _initialize() -> void:
	start(30.0)
	_go.call_deferred()


func _go() -> void:
	await process_frame
	await run_sections("menu", ["menu"])


func _menu() -> void:
	var g = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	await frames(3)
	check(g.mode == "menu" and g.buttons.size() >= 1, "the menu, with its buttons")
	g.settings = true
	await frames(2)
	check(g.buttons.size() >= 5, "settings")
