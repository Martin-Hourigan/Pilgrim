extends RefCounted
## Everyone's looks, painted as letters. Legs, weapons and shields are drawn
## on by the view. Each has a front and a side (facing right); the back is the
## front with its face covered.

const PAL := {
	"k": Color("14121c"), "K": Color("262433"),
	"r": Color("a8323a"), "R": Color("d9534a"),
	"c": Color("5b6478"), "C": Color("8390a3"), "l": Color("c3cdd6"),
	"b": Color("4a352c"), "B": Color("74503a"), "t": Color("a77b52"),
	"s": Color("d8a77c"), "g": Color("4b5a46"), "G": Color("6f8061"), "h": Color("9aa783"),
	"p": Color("43344f"), "P": Color("67507a"),
	"o": Color("e8923a"), "y": Color("ffd873"), "e": Color("15121a"), "w": Color("f1ead9"),
	"n": Color("5a3f35"), "N": Color("84604a"), "x": Color("ff5a3c"),
	"i": Color("3a4252"), "I": Color("566175"), "j": Color("7c8aa0"),
}
## What covers the face from behind.
const FACES := {"hero": {"s": "C", "e": "c"}, "s": {"h": "g", "x": "g"}, "a": {"e": "p", "x": "p"}, "k": {"e": "j", "x": "j"}, "B": {"o": "I", "y": "I", "e": "I"}}

const FRONT := {
	"hero": [
		"....kkkk....",
		"...kCClCk...",
		"..kCCCClCk..",
		"..kCssssCk..",
		"..kCesseCk..",
		"..kcssssck..",
		"..kRrRRRrk..",
		".kcrRRRrrck.",
		".kcCcCCcCck.",
		".kccCCCCcck.",
		".kkbBBBBbkk.",
		"..kccCCcck..",
		"..kkccccR...",
		"....kkkk....",
	],
	"s": [
		"............",
		"....kkkk....",
		"...kGhhGk...",
		"..kGhhhhGk..",
		"..kGxhhxGk..",
		"..kghhhhgk..",
		"...kghhgk...",
		"..kgbGGbgk..",
		".kGgbBBbgGk.",
		".kGkbBbbkGk.",
		".khkbbBbkhk.",
		"..k.bBbb.k..",
		"....b.bb....",
		"....k..k....",
	],
	"a": [
		"....kkk.....",
		"...kPPPk....",
		"..kPPPPPk...",
		"..kPpppPPk..",
		"..kpeeeepk..",
		"..kpxeexpk..",
		"..kppeeppk..",
		"...kPppPk...",
		"..kPPppPPk..",
		"..kPbbbbPk..",
		"..kpPppPpk..",
		"..kpPppPpk..",
		"...kpppPk...",
		"....kkkk....",
	],
	"k": [
		"....krrk....",
		"...kjrrjk...",
		"..kjjjjjjk..",
		"..kjjjjjjk..",
		"..keexxeek..",
		"..kjjeejjk..",
		"..kIjeejIk..",
		".kIIIjjIIIk.",
		".kjIjIIjIjk.",
		".kjIIjjIIjk.",
		".kikbBBbkik.",
		"..kIiIIiIk..",
		"..kiiIIiik..",
		"...kkkkkk...",
	],
	"h": [
		"............",
		"............",
		"............",
		"............",
		"..k......k..",
		"..kn....nk..",
		"..knNNNNnk..",
		"..kNxNNxNk..",
		"..knNNNNnk..",
		"...kNkkNk...",
		"...knwwnk...",
		"...knNNnk...",
		"..knnnnnnk..",
		"...kkkkkk...",
	],
	"B": [
		"..k......................k..",
		".kjk......kkkkkkkk......kjk.",
		".kjjk...kkIIjjjjIIkk...kjjk.",
		"..kjjkkkIIjjjjjjjjIIkkkjjk..",
		"...kkjjIIjjjjjjjjjjIIjjkk...",
		".....kkIIjjjjjjjjjjIIkk.....",
		".......kIjeeeeeeeejIk.......",
		".......kIeooeeeeooeIk.......",
		".......kIeyyeeeeyyeIk.......",
		".......kIjeeejjeeejIk.......",
		"...kkkkkIIjeejjeejIIkkkkk...",
		"..kjjIIkkIIjjjjjjIIkkIIjjk..",
		".kjjIIIIkkkIIIIIIkkkIIIIjjk.",
		".kjIIIIiikrrrrrrrrkiiIIIIjk.",
		".kIIIiiIIkkrRRRRrkkIIiiIIIk.",
		".kkIiiIIjjIkrRRrkIjjIIiiIkk.",
		".kIkkIIjjIIIkrrkIIIjjIIkkIk.",
		".kIIkIIjIIiIkRrkIiIIjIIkIIk.",
		".kiIkiIIIiiIkrrkIiiIIIikIik.",
		".kiikiIIIiIIkrRkIIiIIIikiik.",
		"..kk.kbbbbbbkrrkbbbbbbk.kk..",
		".....kBBttBBkrrkBBttBBk.....",
		".....kiIIIIikrRkiIIIIik.....",
		".....kiiIIiikrrkiiIIiik.....",
		".....kkiiiikkrrkkiiiikk.....",
		".......kkkk.krrk.kkkk.......",
	],
}
const SIDE := {
	"hero": [
		"....kkkk....",
		"...kCClCk...",
		"..kCCCClCk..",
		"..kCCCsssk..",
		"..kcCCsesk..",
		"..kccCsssk..",
		"..kRrRRRk...",
		".RkrRRRck...",
		"RRkcCCcCk...",
		"R.kcCCCCk...",
		"..kbBBBbk...",
		"..kccCCck...",
		"..kkccckk...",
		"....kkk.....",
	],
	"s": [
		"............",
		".....kkkk...",
		"....kGhhGk..",
		"...kGGhhhhk.",
		"...kgGhhxhk.",
		"...kggghhhk.",
		"..kggkkhhk..",
		"..kgGbbkk...",
		".kgGGbBbGhk.",
		".kgGbBBbGGhk",
		".kkgbbBbkkk.",
		"...kbBbbk...",
		"....b.bb....",
		"....k..k....",
	],
	"a": [
		"...kkkk.....",
		"..kPPPPk....",
		".kPPPPPPk...",
		".kpPPPpppk..",
		"..kpPPeeek..",
		"..kppPeexk..",
		"..kpppeepk..",
		"...kPPppk...",
		"..kPPPPpk...",
		"..kPbbbbk...",
		"..kpPPppk...",
		"..kpPPppk...",
		"...kpPpk....",
		"....kkk.....",
	],
	"k": [
		"..krrk......",
		".krrrjjk....",
		"..kjjjjjk...",
		"..kjjjjjjk..",
		"..kjjjxeek..",
		"..kIjjjejk..",
		"..kIIjjejk..",
		"..kIIIjjk...",
		".kIjjIIIjk..",
		".kIjjjIIjk..",
		"..kibBBbk...",
		"..kiIIIIk...",
		"..kiiIIik...",
		"...kkkkk....",
	],
	"h": [
		"................",
		"................",
		"................",
		"................",
		"...........k.k..",
		"...........nkNk.",
		"k.........kNNNNk",
		"nk.kkkkkkkkNNxNN",
		".nkNNNNNNNNNNNkk",
		"..kNNnNNnNNNwwk.",
		"..knNNnNNNnnkk..",
		"..knnkkkknnnk...",
		"................",
		"................",
	],
	"B": [
		"....k.......................",
		"....kjk...kkkkkkkk..........",
		"....kjjkkkIIIjjjjjkk........",
		".....kjjjjkIIjjjjjjjk.......",
		"......kkkkIIIjjjjjjjjk......",
		".........kIIIIjjjjjjjk......",
		".........kIIIIjjeeeeeek.....",
		".........kiIIIjeeooeeek.....",
		".........kiIIIjeeyyeeek.....",
		".........kiiIIIjeeejjk......",
		"....kkkkkkkiIIIIjeejjk......",
		"...krrkjjIIkkIIIIjjjk.......",
		"..krRrkjjjIIIkkkkkkkk.......",
		"..krRkjjjIIIIIikrrrrk.......",
		".krRrkjjIIIIIIikrRRrk.......",
		".krRrkjIIIIIIiikjIIIk.......",
		".krRrkkIIIIIiikjjIIIk.......",
		".krRrrkIIIIiikIjjIIiik......",
		"krRRrrkiIIIiikIIIIIiik......",
		"krRRrrkiiiiikIIIIIiiik......",
		"krRRrrrkkkkkbbbbbbbbk.......",
		"krRrrrrrkBBBttBBBBBBk.......",
		"krrrrrrrkiIIIIIIIIIik.......",
		".krrrrrrkiiIIIIIIiiik.......",
		"..kkrrrrkkiiiiiiiikk........",
		"....kkkk..kkkkkkkk..........",
	],
}


## {who: {front, side, back}} and a white copy of each (for a hit).
static func make() -> Dictionary:
	var out := {}
	for who in FRONT:
		var looks := {"front": _paint(FRONT[who], {}), "side": _paint(SIDE[who], {}), "back": _paint(FRONT[who], FACES.get(who, {"x": "N", "w": "n"}))}
		out[who] = {}
		for k in looks:
			var img: Image = looks[k]
			out[who][k] = ImageTexture.create_from_image(img)
			var white := img.duplicate() as Image
			for y in white.get_height():
				for x in white.get_width():
					if white.get_pixel(x, y).a > 0.0:
						white.set_pixel(x, y, Color("fff4e0"))
			out[who][k + "!"] = ImageTexture.create_from_image(white)
	return out


static func _paint(rows: Array, swap: Dictionary) -> Image:
	var wide := 0
	for r in rows:
		wide = maxi(wide, (r as String).length())
	var img := Image.create(wide, rows.size(), false, Image.FORMAT_RGBA8)
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var ch: String = swap.get(row[x], row[x])
			if PAL.has(ch):
				img.set_pixel(x, y, PAL[ch])
	return img


## The ground, walls and all, as one picture (16 pixels a tile).
static func ground(map: Array, hall_rows: int) -> Image:
	const T := 16
	var w: int = (map[0] as String).length()
	var img := Image.create(w * T, map.size() * T, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var shut := func(x: int, y: int) -> bool:
		return y < 0 or x < 0 or y >= map.size() or x >= w or (map[y] as String)[x] == "#"
	for y in map.size():
		for x in w:
			var o := Vector2i(x, y) * T
			if shut.call(x, y):
				if not shut.call(x, y + 1):  # the face of a wall
					img.fill_rect(Rect2i(o, Vector2i(T, T)), Color("2b2c3d"))
					for row in 4:
						for b in range(-1, 3):
							var bx := b * 8 + (4 if row % 2 else 0)
							var c := Color("43455c").lerp(Color("55586f"), rng.randf())
							_rect(img, o, bx, 2 + row * 3 + row / 2, 7, 3, c)
					img.fill_rect(Rect2i(o, Vector2i(T, 2)), Color("7b7f95"))
					img.fill_rect(Rect2i(o + Vector2i(0, T - 1), Vector2i(T, 1)), Color("17161f"))
				else:
					img.fill_rect(Rect2i(o, Vector2i(T, T)), Color("11111a"))
					for i in 3:
						_rect(img, o, rng.randi() % 14, rng.randi() % 15, 2, 1, Color("191a26"))
					var edge := Color("3a3c50")
					if not shut.call(x - 1, y):
						img.fill_rect(Rect2i(o, Vector2i(1, T)), edge)
					if not shut.call(x + 1, y):
						img.fill_rect(Rect2i(o + Vector2i(T - 1, 0), Vector2i(1, T)), edge)
					if not shut.call(x, y - 1):
						img.fill_rect(Rect2i(o, Vector2i(T, 1)), edge)
				continue
			var hall := y < hall_rows  # (the warden's hall: laid stone; outside: dirt and old paving)
			var road: bool = absi(x - 7) <= 1
			var base := Color("3d3f4b") if hall else (Color("4a453f") if road else Color("37392f"))
			img.fill_rect(Rect2i(o, Vector2i(T, T)), base)
			if hall or road or rng.randf() < 0.16:
				var c := base.lerp(Color("6d6a66"), 0.1 + rng.randf() * 0.2)
				_rect(img, o, 0, 0, 15, 15, c.darkened(0.12))
				_rect(img, o, 0, 0, 15, 14, c)
				_rect(img, o, 1, 0, 13, 1, c.lightened(0.1))
				if rng.randf() < 0.3:  # a crack
					var p := Vector2i(3 + rng.randi() % 8, 2 + rng.randi() % 5)
					for i in 6:
						_rect(img, o, p.x, p.y, 1, 1, c.darkened(0.35))
						p += Vector2i(rng.randi() % 2, 1 if i % 2 else 0)
			else:
				for i in 5:
					_rect(img, o, rng.randi() % 15, rng.randi() % 15, 2, 1, base.lerp(Color("5c6044"), rng.randf() * 0.6))
				if rng.randf() < 0.35:  # grass
					var g := Vector2i(2 + rng.randi() % 10, 5 + rng.randi() % 8)
					for b in [Vector2i(0, 0), Vector2i(2, -1), Vector2i(4, 0)]:
						_rect(img, o, g.x + b.x, g.y + b.y - 2, 1, 3, Color("6c7550"))
			if shut.call(x, y - 1):  # the wall's shadow
				for i in 5:
					for px in T:
						img.set_pixel(o.x + px, o.y + i, img.get_pixel(o.x + px, o.y + i).darkened(0.5 - i * 0.09))
			if (map[y] as String)[x] == "T":  # a broken pillar
				_rect(img, o, 1, 11, 14, 5, Color("1c1c27"))
				_rect(img, o, 2, 0, 12, 13, Color("4f5268"))
				_rect(img, o, 2, 0, 12, 5, Color("868aa0"))
				_rect(img, o, 4, 1, 8, 3, Color("6d7188"))
				_rect(img, o, 4, 6, 1, 6, Color("3a3c50"))
				_rect(img, o, 8, 6, 1, 6, Color("3a3c50"))
				_rect(img, o, 11, 6, 1, 6, Color("3a3c50"))
	return img


static func _rect(img: Image, o: Vector2i, x: int, y: int, w: int, h: int, c: Color) -> void:
	img.fill_rect(Rect2i(o, Vector2i(16, 16)).intersection(Rect2i(o + Vector2i(x, y), Vector2i(w, h))), c)


const EL := {
	"fire": [Color("e0622a"), Color("ffc44f")], "ice": [Color("5aa9d6"), Color("d8f4ff")], "lightning": [Color("e8c93a"), Color("fff9c9")],
	"water": [Color("2f6fc4"), Color("8cc6ff")], "explosion": [Color("c43a2a"), Color("ffe08a")], "storm": [Color("6a55b0"), Color("c9b8ff")],
	"wood": [Color("5f7a3a"), Color("a8c46a")], "steel": [Color("6f7a8c"), Color("eef2f6")],
}
const IPAL := {
	"k": Color("14121c"), "b": Color("5a3d2c"), "B": Color("8a6040"), "t": Color("c0935f"), "c": Color("566175"), "C": Color("8d98ab"), "l": Color("dbe3ea"),
	"r": Color("c43a2a"), "o": Color("e8822a"), "y": Color("ffd34f"), "w": Color("fff9e6"), "i": Color("3f86b8"), "I": Color("7cc7ea"), "j": Color("d8f4ff"),
	"u": Color("2456a0"), "U": Color("4a90dd"), "v": Color("4b3d80"), "V": Color("8a77cc"), "g": Color("4f7a4a"), "G": Color("7fae6c"),
}
const ICONS := {
	"wood": [
		"............",
		"........kkk.",
		".......ktttk",
		"......kBtBtk",
		".....kBBtttk",
		"....kBbBBkk.",
		"...kBBBbBk..",
		"..kBbBBBk...",
		".kBBBbBk....",
		".kbBBBk.....",
		"..kkkk......",
		"............"],
	"steel": [
		"............",
		"............",
		"....kkkkkk..",
		"...kllllllk.",
		"..kllllllCk.",
		".kCCCCCCkCk.",
		".kCCCCCCkck.",
		".kCCcCCCkk..",
		".kccccckk...",
		"..kkkkk.....",
		"............",
		"............"],
	"fire": [
		".....k......",
		"....kok.....",
		"....kook....",
		"...kooook...",
		"..koooooko..",
		"..kooyookok.",
		".kooyyyoook.",
		".kooyyyyook.",
		".kooywwyook.",
		".kroywwyork.",
		"..kroyyork..",
		"...kkkkkk..."],
	"ice": [
		".....kk.....",
		"....kjIk....",
		"....kjIk....",
		".kk.kjIk.kk.",
		".kjkkjIkkIk.",
		".kjIkjIkjIk.",
		"..kIkjIkIk..",
		"..kIjjIIIk..",
		"..kiIjIIik..",
		"...kiIIik...",
		"....kiik....",
		".....kk....."],
	"lightning": [
		"......kkkk..",
		".....kyywk..",
		"....kyywk...",
		"...kyywk....",
		"..kyywkkk...",
		".kyyyywwk...",
		".kkkkyyk....",
		"....kywk....",
		"...kyyk.....",
		"...kyk......",
		"..kyk.......",
		"..kk........"],
	"water": [
		".....kk.....",
		"....kUUk....",
		"....kUUk....",
		"...kUUUUk...",
		"..kUUUUUUk..",
		"..kUjUUUUk..",
		".kUjUUUUUUk.",
		".kUjUUUUUuk.",
		".kUjjUUUUuk.",
		".kuUUUUUuuk.",
		"..kuuuuuuk..",
		"...kkkkkk..."],
	"explosion": [
		".k...kk...k.",
		"krk.kook.krk",
		".krkkookkrk.",
		"..kroyyork..",
		".kkoywwyokk.",
		"kooywwwwyook",
		"kooywwwwyook",
		".kkoywwyokk.",
		"..kroyyork..",
		".krkkookkrk.",
		"krk.kook.krk",
		".k...kk...k."],
	"storm": [
		"....kkkk....",
		"..kkVVVVkk..",
		".kVVVVVVVVk.",
		"kVVVVVVVVVVk",
		"kvVVVVVVVVvk",
		"kvvvvvvvvvvk",
		".kkkykkkykk.",
		"..kyyk.kyk..",
		"..kyk.kyyk..",
		".kyyk.kyk...",
		".kyk..kk....",
		"..k........."],
	"shield": [
		".kkkkkkkkkk.",
		".kBBBBBBBBk.",
		".kBBBllBBBk.",
		".kBBBllBBBk.",
		".kBllllllBk.",
		".kBllllllBk.",
		".kBBBllBBBk.",
		".kbBBllBBbk.",
		"..kbBllBbk..",
		"...kbBBbk...",
		"....kbbk....",
		".....kk....."],
	"dodge": [
		"............",
		"....kkkk....",
		"...kGGGk.kk.",
		"...kGGGk....",
		"...kGGk.kkk.",
		"...kGGk.....",
		"..kkGGkk.kk.",
		".kGGGGGGk...",
		"kGGGGGGGGk..",
		"kggggggggk..",
		".kkkkkkkk...",
		"............"],
	"spell": [
		"............",
		".....kk.....",
		"....kVVk....",
		"....kwVk....",
		".kkkVwVVkkk.",
		"kVVVwwwVVVVk",
		".kVwwwwwVVk.",
		"..kVwwwVVk..",
		"..kVVwVVVk..",
		".kVVVkkVVVk.",
		".kVkk..kkVk.",
		"..k......k.."],
	"flask": [
		"............",
		"....kkkk....",
		"....kttk....",
		"....kllk....",
		"...kllllk...",
		"..klyyyylk..",
		".klyyyyyylk.",
		".kyywyyyyyk.",
		".koywyyyyok.",
		".kooyyyyook.",
		"..kooooook..",
		"...kkkkkk..."],
}


## Pictures for the cards and the places to put them; weapons drawn slantwise.
static func icons() -> Dictionary:
	var out := {}
	for id in ICONS:
		out[id] = ImageTexture.create_from_image(_letters(ICONS[id]))
	var k := IPAL.k as Color
	var l := IPAL.l as Color
	var c := IPAL.C as Color
	var b := IPAL.B as Color
	var t := IPAL.t as Color
	var made := {  # [from, to, width, color] on 16 x 16
		"plain": [[2, 13, 4, 11, 1, b], [4, 8, 8, 12, 1, b], [6, 9, 12, 3, 2, Color("8f8577")], [6, 9, 12, 3, 1, Color("b3a78f")]],
		"club": [[2, 13, 7, 8, 2, b], [7, 8, 12, 3, 4, b], [8, 6, 12, 2, 2, t]],
		"knife": [[4, 11, 6, 9, 2, b], [7, 8, 12, 3, 2, c], [8, 7, 12, 3, 1, l]],
		"sword": [[2, 13, 4, 11, 1, b], [3, 8, 7, 12, 1, t], [5, 10, 13, 2, 2, c], [6, 9, 13, 2, 1, l]],
		"bow": [[3, 2, 10, 3, 2, b], [10, 3, 13, 6, 2, t], [13, 6, 13, 12, 2, b], [3, 2, 13, 13, 1, l], [3, 12, 10, 6, 1, t]],
		"daggers": [[2, 11, 4, 9, 2, b], [5, 8, 9, 3, 2, l], [7, 14, 9, 12, 2, b], [10, 11, 14, 6, 2, l]],
		"spear": [[1, 14, 11, 4, 1, t], [11, 4, 14, 1, 2, l], [10, 2, 13, 5, 1, c]],
		"greatsword": [[1, 14, 3, 12, 2, b], [2, 8, 7, 13, 1, t], [4, 10, 12, 2, 4, c], [5, 10, 13, 2, 2, l]],
	}
	for id in made:
		var img := Image.create(18, 18, false, Image.FORMAT_RGBA8)
		for pass_ in 2:  # (the outline, then the thing)
			for m in made[id]:
				var n := maxi(absi(m[2] - m[0]), absi(m[3] - m[1]))
				for i in n + 1:
					var p := Vector2i(Vector2(m[0], m[1]).lerp(Vector2(m[2], m[3]), i / float(n)).round()) + Vector2i.ONE
					var r := Rect2i(p - Vector2i.ONE * (int(m[4]) / 2), Vector2i.ONE * int(m[4]))
					img.fill_rect((r.grow(1) if pass_ == 0 else r).intersection(Rect2i(0, 0, 18, 18)), k if pass_ == 0 else m[5])
		out[id] = ImageTexture.create_from_image(img)
	return out


static func _letters(rows: Array) -> Image:
	var img := Image.create(12, 12, false, Image.FORMAT_RGBA8)
	for y in 12:
		var row: String = rows[y]
		for x in mini(12, row.length()):
			if IPAL.has(row[x]):
				img.set_pixel(x, y, IPAL[row[x]])
	return img
