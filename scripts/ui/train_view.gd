class_name TrainView
extends Control
## The train, side on, running through the land (or standing at a station),
## with the engine at the left and an empty connector after the last carriage.
## Swipe to pan along it. It draws what the rules say, and it owns the one
## mapping between carriages and the screen (car_rect / pick).

const GAP := 16.0

var train: Train
## Where the scene goes (this control's coordinates).
var area: Rect2 = Rect2(0, 120, 390, 380)
## How far the train is panned to the left, in pixels (0 = the engine at the left edge).
var pan: float = 0.0
## The carriage being looked at (drawn with a ring), and new ones clicking into place.
var selected_id: int = 0
var selected_engine: bool = false
## False on the home screen: no station house over the title.
var show_station: bool = true
var _couple: Dictionary = {}     # wagon id -> seconds of its coupling animation left
var _t: float = 0.0
var _scroll: float = 0.0
var _spin: float = 0.0
var _speed: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	_t += delta
	var target := 140.0 if train != null and train.travelling() else 0.0
	_speed = move_toward(_speed, target, delta * 90.0)
	if not App.reduced_motion() or target > 0.0:
		_scroll += _speed * delta
		_spin += _speed * delta / 14.0
	for k in _couple.keys():
		_couple[k] = float(_couple[k]) - delta
		if float(_couple[k]) <= 0.0:
			_couple.erase(k)
	queue_redraw()


# ---- geometry ------------------------------------------------------------------------------
func car_w() -> float:
	# big enough to see inside: about one and a half carriages across a phone, never too tall for the scene
	return clampf(minf(area.size.x * 0.62, area.size.y * 0.62 / 0.6 / 1.6), 140.0, 300.0)


func car_h() -> float:
	return car_w() * 0.6


func rail_y() -> float:
	return area.position.y + area.size.y * 0.8


func _left() -> float:
	return area.position.x + 14.0 - pan


## The body rectangle of the engine (index -1) or of carriage `index`.
func car_rect(index: int) -> Rect2:
	var w := car_w()
	var h := car_h()
	var y := rail_y() - h * 1.27
	if index < 0:
		return Rect2(_left(), y, w * 0.86, h)
	var x := _left() + w * 0.86 + GAP + float(index) * (w + GAP)
	return Rect2(x, y, w, h)


## Where the empty connector (add a carriage) is, if the train can grow.
func add_rect() -> Rect2:
	var n := train.wagons().size()
	var r := car_rect(n)
	return Rect2(r.position.x, r.position.y + r.size.y * 0.15, r.size.y * 0.9, r.size.y * 0.8)


func can_add() -> bool:
	return train.wagons().size() < int(GameData.db()["wagons"]["max_wagons"])


func train_length() -> float:
	var n := train.wagons().size() + (1 if can_add() else 0)
	return car_w() * 0.86 + GAP + float(n) * (car_w() + GAP) + 28.0


func clamp_pan() -> void:
	pan = clampf(pan, 0.0, maxf(0.0, train_length() - area.size.x))


## Pans so a carriage (or the connector, index = number of carriages) is in view.
func show_index(index: int) -> void:
	var r := car_rect(index)
	if r.position.x < area.position.x + 8.0:
		pan -= area.position.x + 8.0 - r.position.x
	elif r.end.x > area.end.x - 8.0:
		pan += r.end.x - (area.end.x - 8.0)
	clamp_pan()


func index_of(id: int) -> int:
	var ids := train.wagon_ids()
	return ids.find(id)


func bubble_center(index: int) -> Vector2:
	var r := car_rect(index)
	return Vector2(r.get_center().x, r.position.y - car_h() * 0.22)


## What is under a finger: a tray bubble, a carriage, the engine, the connector, or nothing.
func pick(screen: Vector2) -> Dictionary:
	var list := train.wagons()
	for i in list.size():
		var w: Dictionary = list[i]
		if int(w["tray"]) > 0 and bubble_center(i).distance_to(screen) <= maxf(26.0, car_h() * 0.24):
			return {"kind": "bubble", "id": int(w["id"])}
	for i in list.size():
		if car_rect(i).grow(GAP * 0.5).has_point(screen):
			return {"kind": "wagon", "id": int(list[i]["id"])}
	if car_rect(-1).grow(GAP * 0.5).has_point(screen):
		return {"kind": "engine"}
	if can_add() and add_rect().grow(16.0).has_point(screen):
		return {"kind": "add"}
	return {"kind": "none"}


func coupled(id: int) -> void:
	_couple[id] = 0.6


# ---- drawing --------------------------------------------------------------------------------
func _draw() -> void:
	if train == null:
		return
	var calm := App.reduced_motion()
	var here := train.at_station()
	var biome := str(train.station(here).get("biome", "meadow")) if not here.is_empty() else _trip_biome()
	TrainArt.scenery(self, Rect2(0, area.position.y, size.x, area.size.y), biome, _scroll, rail_y())
	if not here.is_empty() and show_station:
		_draw_station(here)
	var livery := train.livery(str(train.s["livery"]))
	var steaming := train.travelling() or _speed > 1.0
	var bounce := 0.0 if calm or not steaming else sin(_t * 9.0) * 1.2
	# couplings first, then the cars
	var list := train.wagons()
	var last := list.size() - 1
	for i in range(-1, last):
		var a := car_rect(i)
		var b := car_rect(i + 1)
		draw_line(Vector2(a.end.x - 2.0, a.end.y - car_h() * 0.12), Vector2(b.position.x + 2.0, b.end.y - car_h() * 0.12), Pal.STEEL_DEEP, 4.0)
	TrainArt.engine(self, car_rect(-1).grow(0.0) if bounce == 0.0 else Rect2(car_rect(-1).position + Vector2(0, bounce), car_rect(-1).size), livery, _spin, _t, steaming, calm)
	if selected_engine:
		Draw.rounded_outline(self, car_rect(-1).grow(6.0), Pal.MINT_DEEP, 10.0, 3.0)
	for i in list.size():
		var w: Dictionary = list[i]
		var r := car_rect(i)
		var id := int(w["id"])
		if _couple.has(id):
			var k := clampf(float(_couple[id]) / 0.6, 0.0, 1.0)
			r.position.x += (0.0 if calm else k * k * car_w() * 0.6)
		r.position.y += bounce * (0.6 if i % 2 == 0 else -0.6)
		if r.end.x < -20.0 or r.position.x > size.x + 20.0:
			continue
		TrainArt.body(self, r, livery, _spin)
		var st := train.status(w)
		var def := train.type_def(str(w["type"]))
		TrainArt.interior(self, r, str(w["type"]), _t + float(id), {"calm": calm, "working": str(st["state"]) == "busy", "progress": float(st.get("progress", 0.0)), "tray": int(w["tray"]), "residents": int(def.get("residents", 4))})
		_status_strip(r, st)
		if id == selected_id:
			Draw.rounded_outline(self, r.grow(6.0), Pal.MINT_DEEP, 10.0, 3.0)
	# the connector for a new carriage
	if can_add():
		var ar := add_rect()
		var pulse := 0.5 if calm else 0.5 + 0.5 * sin(_t * 3.0)
		Draw.rounded_rect(self, ar, Draw.alpha(Pal.LINEN, 0.85), 14.0)
		var pts := Draw.rounded_points(ar.grow(-2.0), 12.0)
		for i in pts.size():
			if i % 2 == 0:
				draw_line(pts[i], pts[(i + 1) % pts.size()], Pal.BRASS_DEEP.lerp(Pal.STEEL, pulse * 0.4), 2.5, true)
		var c := ar.get_center()
		draw_line(c + Vector2(-12, 0), c + Vector2(12, 0), Pal.STEEL, 4.0, true)
		draw_line(c + Vector2(0, -12), c + Vector2(0, 12), Pal.STEEL, 4.0, true)
	# tray bubbles on top
	var font := UI.font_bold
	var px := maxi(13, int(car_h() * 0.15))
	for i in list.size():
		var w: Dictionary = list[i]
		var n := int(w["tray"])
		if n <= 0:
			continue
		var item := "coins" if str(w["type"]) == "home" else str(train.type_def(str(w["type"])).get("makes", ""))
		var bob := 0.0 if calm else sin(_t * 3.0 + float(i)) * 3.0
		TrainArt.bubble(self, bubble_center(i) + Vector2(0, bob), maxf(22.0, car_h() * 0.2), item, n, font, px, n >= train.tray_cap(w))


func _trip_biome() -> String:
	var trip: Dictionary = train.s["trip"]
	if trip.is_empty():
		return "meadow"
	var to := str(train.station(str(trip["to"])).get("biome", "meadow"))
	return to if train.journey_progress() > 0.5 else str(train.station(str(trip["from"])).get("biome", "meadow"))


## A little status bar under each carriage: what it is doing, as a fill and a symbol.
func _status_strip(r: Rect2, st: Dictionary) -> void:
	var bar := Rect2(r.position.x + r.size.x * 0.15, r.end.y - r.size.y * 0.3, r.size.x * 0.7, maxf(7.0, r.size.y * 0.07))
	match str(st["state"]):
		"busy":
			Draw.rounded_rect(self, bar, Draw.alpha(Pal.STEEL_DEEP, 0.25), bar.size.y * 0.5)
			var w := maxf(bar.size.y, bar.size.x * float(st.get("progress", 0.0)))
			Draw.rounded_rect(self, Rect2(bar.position, Vector2(w, bar.size.y)), Pal.MINT_DEEP, bar.size.y * 0.5)
		"idle":
			# waiting for its input: a small warning mark and the bar empty
			Draw.rounded_rect(self, bar, Draw.alpha(Pal.CORAL, 0.25), bar.size.y * 0.5)
			var c := Vector2(bar.end.x + bar.size.y * 1.4, bar.get_center().y)
			draw_circle(c, bar.size.y * 1.1, Pal.CORAL)
			draw_line(c + Vector2(0, -bar.size.y * 0.55), c + Vector2(0, bar.size.y * 0.15), Pal.WHITE, maxf(1.5, bar.size.y * 0.25), true)
			draw_circle(c + Vector2(0, bar.size.y * 0.5), bar.size.y * 0.14, Pal.WHITE)
		"full":
			Draw.rounded_rect(self, bar, Pal.BRASS, bar.size.y * 0.5)


func _draw_station(sid: String) -> void:
	# a platform along the line and the station house behind the train
	var y := rail_y()
	draw_rect(Rect2(0, y - 10.0, size.x, 10.0), Color("D7C7A6"))
	draw_rect(Rect2(0, y - 12.0, size.x, 3.0), Color("B49F7A"))
	var house_x := _left() + car_w() * 0.4 - 30.0
	var hr := Rect2(house_x, y - car_h() * 2.05, car_w() * 1.3, car_h() * 0.78)
	Draw.rounded_rect(self, hr, Color("E9D9BE"), 6.0)
	draw_colored_polygon(PackedVector2Array([hr.position + Vector2(-10, 0), Vector2(hr.end.x + 10, hr.position.y), Vector2(hr.get_center().x, hr.position.y - car_h() * 0.32)]), Pal.CORAL)
	for k in 3:
		Draw.rounded_rect(self, Rect2(hr.position.x + hr.size.x * (0.12 + 0.3 * float(k)), hr.position.y + hr.size.y * 0.25, hr.size.x * 0.16, hr.size.y * 0.4), Pal.STEEL_PALE, 3.0)
	if UI.font_bold != null:
		var title := train.station_name(sid)
		var px := UI.fs(13)
		var w := UI.font_bold.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 16.0
		var plate := Rect2(hr.get_center().x - w * 0.5, hr.position.y - car_h() * 0.62, w, px + 10.0)
		Draw.rounded_rect(self, plate, Pal.STEEL, 5.0)
		draw_string(UI.font_bold, Vector2(plate.position.x + 8.0, plate.position.y + px * 0.98), title, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Pal.LINEN)
