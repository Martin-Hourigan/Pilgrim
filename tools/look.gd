extends SceneTree
## Pictures of the crawl:
##   godot --path . --resolution WxH --script res://tools/look.gd -- prefix
const Sim = preload("res://scripts/sim.gd")
var g
var pre := ""


func _initialize() -> void:
	_go.call_deferred()


func snap(n: String) -> void:
	for i in 20:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://shots/%s_%s.png" % [pre, n])


## A step toward the cell wanted, round walls.
func toward(goal: Vector2i) -> void:
	var s = g.sim
	var far: Dictionary = s.floor_.steps_from(goal)
	var best := -1
	for k in 4:
		var q: Vector2i = s.trail[0] + Sim.DIRS[k]
		if far.has(q) and not s.army_cells().has(q) and (best < 0 or far[q] < far[s.trail[0] + Sim.DIRS[best]]):
			best = k
	if best < 0:
		g.act("wait")
		return
	while s.dir != best:
		g.act("right")
	g.act("forward")


func _go() -> void:
	pre = OS.get_cmdline_user_args()[0]
	seed(3)
	g = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	g.keep = false
	await snap("0menu")
	g.set_out()
	await snap("1start")
	for i in 6:
		toward(g.sim.floor_.stairs)
		for k in 6:
			await process_frame
	await snap("2walk")
	# to the nearest foe, and fight it
	var steps := 0
	while steps < 80 and not g.sim.over:
		steps += 1
		var near = null
		for f in g.sim.foes:
			if near == null or (f.pos - g.sim.trail[0]).length() < (near.pos - g.sim.trail[0]).length():
				near = f
		if near == null:
			break
		var fighting := false
		for e in []:
			pass
		if (near.pos - g.sim.trail[0]).length() <= 1.5:
			g.act("wait")
			fighting = true
		else:
			toward(near.pos)
		for k in 6:
			await process_frame
		if fighting:
			await snap("3fight")
			break
	quit()
