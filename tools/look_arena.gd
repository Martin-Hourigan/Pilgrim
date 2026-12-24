extends SceneTree
## Pictures of the arena:
##   godot --path . --resolution WxH --script res://tools/look_arena.gd -- prefix
var g
var pre := ""


func _initialize() -> void:
	_go.call_deferred()


func snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://shots/%s_%s.png" % [pre, n])


func _go() -> void:
	pre = OS.get_cmdline_user_args()[0]
	seed(5)
	g = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	g.keep = false
	for i in 10:
		await process_frame
	await snap("0menu")
	g.fight()
	# wait till a mark is half lit
	var t := 0
	while t < 600:
		t += 1
		await process_frame
		var lit := false
		for f in g.arena.foes.values():
			if not f.marks.is_empty() and f.t < 0.6:
				lit = true
		if lit and g.arena.time > 2.5:
			break
	await snap("1marks")
	# a blow landing
	t = 0
	while t < 900:
		t += 1
		await process_frame
		var near := false
		for f in g.arena.foes.values():
			if not f.marks.is_empty() and f.t < 0.03:
				near = true
		if near:
			break
	for i in 4:
		await process_frame
	await snap("2later")
	quit()
