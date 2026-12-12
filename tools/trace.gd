extends SceneTree
## One walk, tick by tick near its end: -- weapon way take,take from_tick
const Sim = preload("res://scripts/sim.gd")
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var s = Sim.new(a[0])
	var from := int(a[3])
	while s.over == "" and s.ticks < from + 120:
		if not s.pending.is_empty():
			s.choose(a[1] if s.pending.kind == "fork" else ("take" if s.pending.id in a[2].split(",") else "keep"))
		s.step()
		if s.ticks >= from:
			var line := "%d hero %s %s %s%d st%d hp%d" % [s.ticks, s.hero.pos, s.hero.dir, s.hero.state, s.hero.t, s.stam, s.hero.hp]
			for f in s.fighting():
				line += " | %s %s %s %s%d hp%d w%d" % [f.kind, f.pos, f.dir, f.state, f.t, f.hp, f.wait]
			print(line)
	quit()
