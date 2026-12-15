extends SceneTree
## Pictures of the moments worth looking at:
##   godot --path . --resolution WxH --script res://tools/look.gd -- prefix left|right
const Sim = preload("res://scripts/sim.gd")
var g
var pre := ""
var got := {}


func _initialize() -> void:
	_go.call_deferred()


func snap(n: String) -> void:
	got[n] = true
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://shots/%s_%s.png" % [pre, n])


func card(id: String) -> Dictionary:
	return {"id": id, "parts": [id]}


func hold(i: int, at: Vector2) -> void:
	g.drag = i
	g.finger = 0
	g.drag_at = at


func _go() -> void:
	var a := OS.get_cmdline_user_args()
	pre = a[0]
	await process_frame
	seed(4)
	g = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	g.keep = false
	for i in 4:
		await process_frame
	await snap("0fire")
	g.set_out()
	g.sim.hand = [card("wood"), card("steel"), card("fire"), card("ice"), card("lightning")]
	for i in 50:
		await process_frame
	hold(2, g.card_rect(3).get_center())
	await process_frame
	await snap("1mix")
	if a.size() > 2 and a[2] == "run":
		g.back()
		g.style = "run"
		g.arm = "spear"
		g._fresh()
		for i in 3:
			await process_frame
		await snap("r0fire")
		g.set_out()
		for i in 20:
			await process_frame
		await snap("r1pick")
		g.answer("0")
		g.sim.dodge.el = "wood"
		g.sim.spell.el = "steel"
		Engine.time_scale = 2.0
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 60000 and g.mode == "walk":
			await process_frame
			g.sim.hero.hp = maxf(g.sim.hero.hp, 50.0)
			if not g.sim.pending.is_empty():
				if g.sim.pending.kind == "pick" and not got.has("r3pick"):
					await snap("r3pick")
				g.answer("1" if g.sim.pending.kind == "pick" else "left")
			if g.sim.fighting().size() >= 2 and not got.has("r2cast"):
				Engine.time_scale = 1.0
				g.sim.cast()
				g._see()
				for i in 5:
					await process_frame
				await snap("r2cast")
				Engine.time_scale = 2.0
			if got.has("r3pick") and got.has("r2cast"):
				break
		quit()
		return
	var five: Array = g.sim.hand
	g.sim.hand = [{"id": "sword", "parts": ["wood", "steel"]}, card("steel"), {"id": "daggers", "parts": ["steel", "steel"]}, {"id": "greatsword", "parts": ["wood", "steel", "steel"]}, {"id": "bow", "parts": ["wood", "wood"]}]
	hold(0, g.card_rect(1).get_center())
	await process_frame
	await snap("1make")
	if a.size() > 2 and a[2] != "run":
		quit()
		return
	g.sim.hand = five
	hold(0, g.slot_rect("weapon").get_center())
	await process_frame
	await snap("2drop")
	g._let_go()
	var began := Time.get_ticks_msec()
	var plan := ["fire", "ice", "lightning", "water", "explosion", "storm", "steel", "wood", "fire2"]
	var n := 0
	Engine.time_scale = 2.0
	while g.mode != "end" and Time.get_ticks_msec() - began < 100000:
		await process_frame
		g.sim.hero.hp = maxf(g.sim.hero.hp, 50.0)
		if not g.sim.pending.is_empty():
			var k: String = g.sim.pending.kind
			if not got.has("3" + k):
				for i in 30:
					await process_frame
				await snap("3" + k)
			g.answer(a[1] if k == "fork" else g.sim.pending.of[0])
		if not g.sim.fighting().is_empty() and g.sim.ticks % 30 == 0 and g.sim.hand.size() > 0:
			var id: String = plan[n % plan.size()]
			var slot: String = ["spell", "weapon", "shield", "dodge"][(n / 2) % 4]
			g.sim.hand[0] = card(id)
			n += 1
			if g.sim.play(0, slot):
				g.slides.pop_front()
				g._see()
				if not got.has("4%s_%s" % [slot, id]) and got.size() < 17:
					Engine.time_scale = 1.0
					for i in 7:
						await process_frame
					await snap("4%s_%s" % [slot, id])
					Engine.time_scale = 2.0
		if g.sim.foes[0].awake and not got.has("5boss") and g.sim.foes[0].hp < 500:
			await snap("5boss")
	Engine.time_scale = 1.0
	for i in 110:
		await process_frame
	await snap("6end")
	quit()
