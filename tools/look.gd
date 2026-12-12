extends SceneTree
## Pictures of the moments worth looking at:
##   godot --path . --resolution WxH --script res://tools/look.gd -- prefix way
var g
var pre := ""
func _initialize() -> void:
	_go.call_deferred()
func snap(n: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://shots/%s_%s.png" % [pre, n])
func _go() -> void:
	var a := OS.get_cmdline_user_args()
	pre = a[0]
	await process_frame
	g = load("res://scenes/main.tscn").instantiate()
	g.keep = false
	root.add_child(g)
	g.keep = false
	g.known = ["sword", "spear", "greatsword", "daggers"]
	await snap("fire")
	g.set_out()
	var got := {}
	var began := Time.get_ticks_msec()
	while g.mode != "end" and Time.get_ticks_msec() - began < 90000:
		await process_frame
		if not g.sim.pending.is_empty():
			var k: String = g.sim.pending.kind
			if not got.has(k):
				got[k] = true
				for i in 30:
					await process_frame
				await snap(k)
			g.answer(a[1] if k == "fork" else "take")
		Engine.time_scale = 3.0
		for f in g.sim.fighting():
			if f.state == "wind" and f.t < 6 and not got.has(f.kind):
				got[f.kind] = true
				Engine.time_scale = 1.0
				await snap("foe_" + f.kind)
	Engine.time_scale = 1.0
	for i in 110:
		await process_frame
	await snap("end")
	quit()
