extends SceneTree
## Pictures of SHADOW:
##   godot --path . --resolution 1152x648 --script res://tools/look.gd -- prefix
var g
var pre := ""


func _initialize() -> void:
	_go.call_deferred()


func snap(n: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://shots/%s_%s.png" % [pre, n])


func run(n: int) -> void:
	for i in n:
		g.sim.step()
		g._see()
	g.view.t = 1.0


func _go() -> void:
	pre = OS.get_cmdline_user_args()[0]
	seed(2)
	g = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	g.keep = false
	await process_frame
	await snap("0menu")
	g.play()
	await snap("1start")
	var s = g.sim
	# up to the first soldier, as it winds up
	s.hold = 1
	for i in 60:
		run(1)
		var f = s.foes[0]
		if f.cur.get("k", "") == "swing" and int(f.cur.s) >= 3:
			break
	s.hold = 0
	await snap("2warning")
	run(8)
	s.attack(s.foes[0].mid() + Vector2(0, -6))
	run(5)
	await snap("3swing")
	# the archer's ledge
	s.hero.pos = Vector2(60 * 8, 24 * 8)
	s.hero.was = s.hero.pos
	s.hero.hp = s.hero.most
	s.hand = ["fire", "bolt", "heavy", "shield"]
	s.play(0)
	run(4)
	s.jump()
	run(6)
	await snap("4jump")
	# the knight
	s.hero.pos = Vector2(118 * 8, 25 * 8)
	s.hero.was = s.hero.pos
	s.hero.hp = s.hero.most
	run(2)
	var b = s.boss()
	b.pos = s.hero.pos + Vector2(36, 0)
	b.was = b.pos
	for i in 40:
		run(1)
		if b.cur.get("k", "") == "swing" and int(b.cur.s) >= 4:
			break
	await snap("5knight")
	quit()
