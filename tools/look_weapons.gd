extends SceneTree
## A picture of every foe's weapon held over its mark:
##   godot --path . --resolution WxH --script res://tools/look_weapons.gd -- prefix
var g


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var pre: String = OS.get_cmdline_user_args()[0]
	g = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	g.keep = false
	await process_frame
	g.fight()
	var a = g.arena
	a.lull = 999.0
	var kinds := {Vector2i(0, 0): "r", Vector2i(1, 1): "r", Vector2i(2, 2): "s", Vector2i(3, 1): "a", Vector2i(4, 3): "b"}
	for p in kinds:
		var f = a.foe(kinds[p])
		f.t = 0.05
		f.hp = 9999.0
		a.foes[p] = f
	a.foes[Vector2i(1, 1)].blows = 1  # (scratches this time)
	for i in 12:
		await process_frame
	for f in a.foes.values():
		f.t = 99.0
	for i in 20:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://shots/%s_weapons.png" % pre)
	quit()
