class_name TrainArt
extends RefCounted
## Every carriage, item and bit of scenery, drawn with plain shapes into any
## CanvasItem, in side view. `r` is the carriage's body rectangle; things are
## drawn relative to it so the same art works on the track, on a card and in
## a sheet.

## A carriage body with its livery, roof, underframe and wheels.
static func body(ci: CanvasItem, r: Rect2, livery: Dictionary, spin: float, dim: bool = false) -> void:
	var col := Color(str(livery.get("body", "F6EAD7")))
	var trim := Color(str(livery.get("trim", "3B5166")))
	if dim:
		col = col.lerp(Pal.STEEL_PALE, 0.5)
		trim = trim.lerp(Pal.STEEL_PALE, 0.5)
	var u := r.size.y
	# underframe and wheels
	ci.draw_rect(Rect2(r.position.x + u * 0.08, r.end.y - u * 0.02, r.size.x - u * 0.16, u * 0.09), Pal.STEEL_DEEP)
	for k in 2:
		var cx := r.position.x + (r.size.x * 0.22 if k == 0 else r.size.x * 0.78)
		wheel(ci, Vector2(cx, r.end.y + u * 0.12), u * 0.14, spin)
	# the body, a roof with an overhang, and a trim line
	Draw.rounded_rect(ci, Rect2(r.position + Vector2(0, u * 0.1), Vector2(r.size.x, u * 0.9)), col, u * 0.08)
	Draw.rounded_rect(ci, Rect2(r.position.x - u * 0.04, r.position.y, r.size.x + u * 0.08, u * 0.14), trim, u * 0.07)
	ci.draw_rect(Rect2(r.position.x, r.end.y - u * 0.16, r.size.x, u * 0.05), trim)


static func wheel(ci: CanvasItem, c: Vector2, rad: float, spin: float) -> void:
	ci.draw_circle(c, rad, Pal.STEEL_DEEP)
	ci.draw_circle(c, rad * 0.72, Pal.STEEL)
	for k in 3:
		var a := spin + float(k) * PI / 3.0
		ci.draw_line(c + Vector2(cos(a), sin(a)) * rad * 0.7, c - Vector2(cos(a), sin(a)) * rad * 0.7, Pal.STEEL_DEEP, maxf(1.0, rad * 0.16), true)
	ci.draw_circle(c, rad * 0.2, Pal.BRASS)


## The cut-away window that shows what goes on inside a carriage.
static func interior(ci: CanvasItem, r: Rect2, type: String, t: float, look: Dictionary) -> void:
	var u := r.size.y
	var win := Rect2(r.position.x + u * 0.12, r.position.y + u * 0.24, r.size.x - u * 0.24, u * 0.5)
	var calm := bool(look.get("calm", false))
	var working := bool(look.get("working", false))
	var progress := float(look.get("progress", 0.0))
	Draw.rounded_rect(ci, win, Color("FFF7E8"), u * 0.05)
	match type:
		"farm":
			# soil and rows of wheat that grow with the batch
			ci.draw_rect(Rect2(win.position.x, win.end.y - u * 0.12, win.size.x, u * 0.12), Color("8C6A4A"))
			var rows := int(win.size.x / (u * 0.12))
			for k in rows:
				var x := win.position.x + (float(k) + 0.5) * win.size.x / float(rows)
				var h := u * (0.06 + 0.24 * (progress if working else 0.15))
				var sway := 0.0 if calm else sin(t * 2.0 + float(k)) * u * 0.015
				ci.draw_line(Vector2(x, win.end.y - u * 0.1), Vector2(x + sway, win.end.y - u * 0.1 - h), Pal.GRASS_DEEP, maxf(1.2, u * 0.025), true)
				if working and progress > 0.5:
					Draw.ellipse(ci, Vector2(x + sway, win.end.y - u * 0.1 - h), Vector2(u * 0.025, u * 0.05), Pal.item("wheat"), 8)
			# a sprinkler, when there is water
			if working and not calm:
				for d in 3:
					var p := fposmod(t * 1.5 + float(d) * 0.33, 1.0)
					ci.draw_circle(Vector2(win.position.x + win.size.x * (0.25 + 0.25 * float(d)), win.position.y + u * 0.08 + p * u * 0.2), u * 0.018, Draw.alpha(Pal.item("water"), 1.0 - p))
		"bakery":
			# an oven that glows while baking, and loaves on a shelf
			var oven := Rect2(win.position.x + win.size.x * 0.08, win.position.y + win.size.y * 0.3, win.size.x * 0.36, win.size.y * 0.62)
			Draw.rounded_rect(ci, oven, Color("9A6A4A"), u * 0.04)
			var glow := 0.35 + (0.4 + (0.0 if calm else 0.15 * sin(t * 6.0)) if working else 0.0)
			Draw.rounded_rect(ci, oven.grow(-u * 0.04), Color(1.0, 0.55, 0.2, glow), u * 0.03)
			ci.draw_rect(Rect2(win.position.x + win.size.x * 0.52, win.position.y + win.size.y * 0.42, win.size.x * 0.42, u * 0.025), Pal.WOOD_DEEP)
			for k in mini(3, int(look.get("tray", 0))):
				loaf(ci, Vector2(win.position.x + win.size.x * (0.6 + 0.12 * float(k)), win.position.y + win.size.y * 0.36), u * 0.06)
			# the baker
			person(ci, Vector2(win.position.x + win.size.x * 0.75, win.end.y - u * 0.02), u * 0.3, 1, t, calm, "work")
		"home":
			# two little rooms; the passengers go about their day
			ci.draw_line(Vector2(win.get_center().x, win.position.y), Vector2(win.get_center().x, win.end.y), Pal.LINEN_DEEP, maxf(1.5, u * 0.03))
			Draw.rounded_rect(ci, Rect2(win.position.x + u * 0.05, win.end.y - u * 0.12, win.size.x * 0.3, u * 0.09), Pal.CORAL, u * 0.03)  # a bed
			ci.draw_rect(Rect2(win.end.x - win.size.x * 0.3, win.end.y - u * 0.15, win.size.x * 0.2, u * 0.03), Pal.WOOD)  # a table
			var n := int(look.get("residents", 4))
			for k in n:
				var routine: String = ["walk", "sit", "walk", "wave"][k % 4]
				var phase := t * 0.35 + float(k) * 1.7
				var x := win.position.x + win.size.x * (0.15 + 0.7 * (0.5 + 0.5 * sin(phase)) if routine == "walk" and not calm else 0.18 + 0.22 * float(k))
				person(ci, Vector2(x, win.end.y - u * 0.02), u * 0.3, k, t + float(k), calm, routine)
		"cargo":
			for k in 3:
				var w := win.size.x * 0.26
				var box := Rect2(win.position.x + win.size.x * 0.06 + float(k) * (w + win.size.x * 0.05), win.end.y - w * 0.7, w, w * 0.7)
				Draw.rounded_rect(ci, box, Pal.WOOD, u * 0.02)
				ci.draw_line(box.position, box.end, Pal.WOOD_DEEP, maxf(1.0, u * 0.02), true)
				ci.draw_line(Vector2(box.end.x, box.position.y), Vector2(box.position.x, box.end.y), Pal.WOOD_DEEP, maxf(1.0, u * 0.02), true)
	# window frame
	Draw.rounded_outline(ci, win, Pal.STEEL_DEEP, u * 0.05, maxf(1.5, u * 0.03))


## A little passenger. `routine`: walk / sit / wave / work.
static func person(ci: CanvasItem, feet: Vector2, h: float, k: int, t: float, calm: bool, routine: String) -> void:
	var coats := [Pal.CORAL, Pal.MINT_DEEP, Pal.BRASS_DEEP, Pal.STEEL]
	var coat: Color = coats[posmod(k, coats.size())]
	var bob := 0.0 if calm else absf(sin(t * 4.0)) * h * 0.04
	var hip := feet + Vector2(0, -h * 0.4 - bob)
	if routine == "sit":
		hip = feet + Vector2(0, -h * 0.3)
	ci.draw_line(feet + Vector2(-h * 0.06, 0), hip, Pal.STEEL_DEEP, maxf(1.2, h * 0.08), true)
	ci.draw_line(feet + Vector2(h * 0.06, 0), hip, Pal.STEEL_DEEP, maxf(1.2, h * 0.08), true)
	Draw.rounded_rect(ci, Rect2(hip + Vector2(-h * 0.11, -h * 0.38), Vector2(h * 0.22, h * 0.4)), coat, h * 0.06)
	ci.draw_circle(hip + Vector2(0, -h * 0.5), h * 0.11, Color("F3D2B3"))
	if routine == "wave" and not calm:
		var a := -1.2 + sin(t * 5.0) * 0.5
		ci.draw_line(hip + Vector2(h * 0.1, -h * 0.32), hip + Vector2(h * 0.1, -h * 0.32) + Vector2(cos(a), sin(a)) * h * 0.25, coat, maxf(1.2, h * 0.07), true)


static func engine(ci: CanvasItem, r: Rect2, livery: Dictionary, spin: float, t: float, steaming: bool, calm: bool) -> void:
	var col := Color(str(livery.get("body", "F6EAD7")))
	var trim := Color(str(livery.get("trim", "3B5166")))
	var u := r.size.y
	ci.draw_rect(Rect2(r.position.x + u * 0.05, r.end.y - u * 0.02, r.size.x - u * 0.1, u * 0.09), Pal.STEEL_DEEP)
	for k in 3:
		wheel(ci, Vector2(r.position.x + r.size.x * (0.2 + 0.28 * float(k)), r.end.y + u * 0.12), u * (0.17 if k < 2 else 0.14), spin)
	# boiler, chimney, dome, cab
	var boiler := Rect2(r.position.x + r.size.x * 0.06, r.position.y + u * 0.38, r.size.x * 0.6, u * 0.52)
	Draw.rounded_rect(ci, boiler, trim, u * 0.24)
	for k in 3:
		ci.draw_rect(Rect2(boiler.position.x + boiler.size.x * (0.25 + 0.25 * float(k)), boiler.position.y, u * 0.04, boiler.size.y), Pal.BRASS)
	ci.draw_rect(Rect2(r.position.x + r.size.x * 0.13, r.position.y + u * 0.12, u * 0.16, u * 0.3), Pal.STEEL_DEEP)
	ci.draw_rect(Rect2(r.position.x + r.size.x * 0.1, r.position.y + u * 0.08, u * 0.24, u * 0.07), Pal.STEEL_DEEP)
	Draw.ellipse(ci, Vector2(r.position.x + r.size.x * 0.42, boiler.position.y), Vector2(u * 0.1, u * 0.08), Pal.BRASS, 12)
	var cab := Rect2(r.position.x + r.size.x * 0.62, r.position.y + u * 0.1, r.size.x * 0.36, u * 0.8)
	Draw.rounded_rect(ci, cab, col, u * 0.06)
	Draw.rounded_rect(ci, Rect2(cab.position.x - u * 0.04, cab.position.y - u * 0.04, cab.size.x + u * 0.08, u * 0.12), trim, u * 0.06)
	Draw.rounded_rect(ci, Rect2(cab.position.x + cab.size.x * 0.2, cab.position.y + u * 0.18, cab.size.x * 0.6, u * 0.28), Color("FFF7E8"), u * 0.04)
	person(ci, Vector2(cab.get_center().x, cab.position.y + u * 0.46), u * 0.28, 3, t, calm, "work")
	ci.draw_circle(Vector2(r.position.x + u * 0.02, boiler.get_center().y), u * 0.07, Pal.BRASS)  # the lamp
	# smoke while under way
	if steaming:
		for k in 5:
			var p := fposmod(t * 0.8 + float(k) * 0.2, 1.0) if not calm else float(k) * 0.2
			var c := Vector2(r.position.x + r.size.x * 0.21 + p * u * 1.2, r.position.y + u * 0.05 - p * u * 0.6)
			ci.draw_circle(c, u * (0.07 + 0.12 * p), Draw.alpha(Color("F4F1EA"), 0.8 * (1.0 - p)))


## The item symbols: shape first, colour second.
static func item(ci: CanvasItem, c: Vector2, r: float, id: String) -> void:
	match id:
		"water":
			ci.draw_circle(c + Vector2(0, r * 0.25), r * 0.62, Pal.item("water"))
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.58, r * 0.1), c + Vector2(0, -r), c + Vector2(r * 0.58, r * 0.1)]), Pal.item("water"))
			ci.draw_circle(c + Vector2(-r * 0.2, r * 0.25), r * 0.14, Draw.alpha(Color.WHITE, 0.7))
		"coal":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.8, r * 0.3), c + Vector2(-r * 0.5, -r * 0.5), c + Vector2(r * 0.2, -r * 0.7), c + Vector2(r * 0.85, -r * 0.1), c + Vector2(r * 0.6, r * 0.6), c + Vector2(-r * 0.3, r * 0.7)]), Pal.item("coal"))
			ci.draw_line(c + Vector2(-r * 0.3, -r * 0.3), c + Vector2(r * 0.2, -r * 0.45), Draw.alpha(Color.WHITE, 0.35), maxf(1.0, r * 0.15), true)
		"wheat":
			for k in 3:
				var a := -0.35 + 0.35 * float(k)
				var tip := c + Vector2(sin(a), -cos(a)) * r
				ci.draw_line(c + Vector2(0, r * 0.8), tip, Pal.BRASS_DEEP, maxf(1.0, r * 0.14), true)
				Draw.ellipse(ci, tip, Vector2(r * 0.18, r * 0.36), Pal.item("wheat"), 8)
			ci.draw_line(c + Vector2(-r * 0.3, r * 0.3), c + Vector2(r * 0.3, r * 0.3), Pal.CORAL, maxf(1.0, r * 0.16), true)
		"bread":
			loaf(ci, c, r)
		"coins":
			ci.draw_circle(c, r * 0.8, Pal.GOLD)
			Draw.ring(ci, c, r * 0.55, Pal.BRASS_DEEP, maxf(1.0, r * 0.14))


static func loaf(ci: CanvasItem, c: Vector2, r: float) -> void:
	Draw.ellipse(ci, c, Vector2(r * 0.95, r * 0.6), Pal.item("bread"), 16)
	Draw.ellipse(ci, c + Vector2(0, -r * 0.12), Vector2(r * 0.8, r * 0.4), Color("D9934F"), 16)
	for k in 3:
		var x := -r * 0.4 + r * 0.4 * float(k)
		ci.draw_line(c + Vector2(x - r * 0.1, -r * 0.3), c + Vector2(x + r * 0.1, r * 0.05), Color("F2C48A"), maxf(1.0, r * 0.12), true)


## A tray bubble over a carriage: what is ready, how many.
static func bubble(ci: CanvasItem, c: Vector2, r: float, id: String, n: int, font: Font, px: int, full: bool) -> void:
	Draw.shadow(ci, Rect2(c - Vector2(r, r), Vector2(r * 2.0, r * 2.0)), r, Vector2(0, 2), 4.0, 0.2)
	ci.draw_circle(c, r, Pal.WHITE)
	Draw.ring(ci, c, r, Pal.CORAL if full else Pal.BRASS_DEEP, maxf(2.0, r * 0.12))
	item(ci, c + Vector2(-r * 0.3, 0), r * 0.42, id)
	if font != null:
		var text := str(n)
		ci.draw_string(font, Vector2(c.x + r * 0.05, c.y + font.get_ascent(px) * 0.38), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Pal.INK)


## The land the train runs through: sky, two layers of hills (or the sea), the line.
static func scenery(ci: CanvasItem, rect: Rect2, biome: String, scroll: float, rail_y: float) -> void:
	Draw.v_gradient(ci, rect, [Pal.SKY, Pal.SKY_LOW])
	var far := Pal.MINT.lerp(Pal.SKY, 0.45)
	var near := Pal.GRASS
	if biome == "hills":
		far = Color("B9C9B0")
		near = Color("9CC07F")
	elif biome == "coast":
		far = Pal.SEA
		near = Color("E8D8B0")
	for layer in 2:
		var base := rail_y - (60.0 if layer == 0 else 18.0)
		var amp := 34.0 if layer == 0 else 16.0
		var speed := 0.25 if layer == 0 else 0.6
		var pts := PackedVector2Array([Vector2(rect.position.x, rect.end.y)])
		var x := rect.position.x
		while x <= rect.end.x + 8.0:
			var w := (x + scroll * speed) * (0.012 if layer == 0 else 0.02)
			var y := base - amp * (0.5 + 0.5 * sin(w)) * (0.6 + 0.4 * sin(w * 0.37 + 1.3))
			if biome == "coast" and layer == 0:
				y = base + 6.0 + sin(w * 3.0) * 2.0
			pts.append(Vector2(x, y))
			x += 8.0
		pts.append(Vector2(rect.end.x, rect.end.y))
		ci.draw_colored_polygon(pts, far if layer == 0 else near)
	# trees or posts along the line, passing by
	var spacing := 90.0
	var off := fposmod(scroll, spacing)
	var x2 := rect.position.x - off
	while x2 < rect.end.x + spacing:
		var k := int(floor((x2 + scroll) / spacing))
		if posmod(k * 7, 5) < 3:
			var base_pt := Vector2(x2, rail_y - 14.0)
			if biome == "coast":
				ci.draw_line(base_pt, base_pt + Vector2(0, -26), Pal.WOOD, 3.0, true)
				ci.draw_circle(base_pt + Vector2(0, -28), 4.0, Pal.CORAL)
			else:
				ci.draw_line(base_pt, base_pt + Vector2(0, -16), Pal.WOOD_DEEP, 3.0, true)
				ci.draw_circle(base_pt + Vector2(0, -24), 12.0, Pal.GRASS_DEEP)
		x2 += spacing
	# the ground and the line
	ci.draw_rect(Rect2(rect.position.x, rail_y, rect.size.x, rect.end.y - rail_y), Color("C8B48F"))
	var sleeper := 22.0
	var so := fposmod(scroll, sleeper)
	var xs := rect.position.x - so
	while xs < rect.end.x:
		ci.draw_rect(Rect2(xs, rail_y + 6.0, 12.0, 6.0), Pal.WOOD_DEEP)
		xs += sleeper
	ci.draw_line(Vector2(rect.position.x, rail_y + 6.0), Vector2(rect.end.x, rail_y + 6.0), Pal.STEEL, 3.0)
