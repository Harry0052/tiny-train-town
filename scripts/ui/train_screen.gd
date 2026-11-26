extends Screen
## The train: Tiny Train Town's game screen. It tells the rules what time it
## is, turns touches into actions, shows what happened and keeps the save
## current. All the rules live in Train.
##
## Touches: swipe sideways to pan along the train; tap a tray bubble to
## collect it; tap a carriage (or the engine) to look inside; tap the empty
## connector to add a carriage; the buttons below load, deliver, collect and
## travel.

const DRAG_START := 12.0
const TAP_SLOP := 20.0

var train: Train
## The rules again, under the name the shared soak bot looks for.
var sim: Train
var view: TrainView
var hud: TrainHud
var sheet: TrainSheet
var autoplay: bool = false

var _coach: Coach
var _burst: Burst
var _note: PanelContainer
var _note_label: Label
var _note_left: float = 0.0
var _sheet_kind: String = ""
var _sheet_id: int = 0
var _live: Array[Callable] = []
var _status: Label
var _status_left: float = 0.0
var _press: Dictionary = {}
var _pilot_wait: float = 0.0
var _save_wait: float = 0.0
var _pending_away: Dictionary = {}
var _leaving: bool = false


func _enter() -> void:
	train = Progress.train(Save.data)
	sim = train
	view = TrainView.new()
	view.name = "TrainView"
	view.train = train
	add_child(view)
	_burst = Burst.new()
	add_child(_burst)
	hud = TrainHud.new()
	hud.name = "Hud"
	add_child(hud)
	hud.pause_pressed.connect(func() -> void: App.pause())
	hud.goal_pressed.connect(_open_contract)
	hud.hold_pressed.connect(_open_hold)
	hud.action.connect(_on_action)
	sheet = TrainSheet.new()
	sheet.name = "SheetLayer"
	add_child(sheet)
	sheet.closed.connect(_on_sheet_closed)
	_build_note()
	_coach = Coach.new()
	_coach.max_width = 260.0
	_coach.font_size = 16.0
	add_child(_coach)

	var in_tutorial := not bool(Save.data["tutorial_complete"])
	App.set_state("TUTORIAL" if in_tutorial else "PLAYING")
	Audio.play_music("theme")
	var away := train.advance(App.clock.now())
	train.events.clear()
	_layout()
	hud.refresh.call_deferred(train)
	if float(away["counted"]) >= float(train.tuning()["away_notice"]) and not in_tutorial:
		_pending_away = away
	Save.commit()


# ---- every frame --------------------------------------------------------------------------
func _process(delta: float) -> void:
	if _leaving:
		return
	var passed := train.advance(App.clock.now())
	if float(passed["counted"]) >= float(train.tuning()["away_notice"]) and App.state == "PLAYING":
		_pending_away = passed
	if not _pending_away.is_empty() and App.state == "PLAYING" and App.modal_count() == 0:
		var away := _pending_away
		_pending_away = {}
		_welcome_back(away)
	if autoplay and App.state == "PLAYING":
		_pilot_wait -= delta
		if _pilot_wait <= 0.0:
			_pilot_wait = 0.3
			for i in 4:
				if not TrainPilot.act(train):
					break
			_after_action()
	for e in train.events:
		_on_event(e)
	train.events.clear()
	_layout()
	hud.refresh(train)
	for fn in _live:
		fn.call()
	if _status_left > 0.0:
		_status_left -= delta
	_update_note(delta)
	_update_tutorial()
	_save_wait -= delta
	if _save_wait <= 0.0:
		_save_wait = 15.0
		Save.commit()


func _layout() -> void:
	var vp := App.viewport_size()
	hud.set_bottom_visible(not sheet.showing)
	var top := hud.top_reserved()
	var bottom := minf(hud.bottom_reserved(), sheet.top_y() - 6.0)
	view.area = Rect2(0.0, top, vp.x, maxf(160.0, bottom - top))
	view.clamp_pan()
	view.selected_id = _sheet_id if _sheet_kind == "wagon" else 0
	view.selected_engine = _sheet_kind == "engine"


# ---- touches ------------------------------------------------------------------------------
func _unhandled_input(event: InputEvent) -> void:
	if _leaving or App.state == "PAUSED":
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if _press.is_empty() and view.area.has_point(touch.position):
				_press = {"index": touch.index, "from": touch.position, "pan0": view.pan, "dragging": false}
		elif not _press.is_empty() and touch.index == int(_press["index"]):
			var press := _press
			_press = {}
			if not bool(press["dragging"]) and touch.position.distance_to(press["from"]) <= TAP_SLOP:
				_tap(view.pick(touch.position))
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if _press.is_empty() or drag.index != int(_press["index"]):
			return
		if not bool(_press["dragging"]) and absf(drag.position.x - (_press["from"] as Vector2).x) > DRAG_START:
			_press["dragging"] = true
		if bool(_press["dragging"]):
			view.pan = float(_press["pan0"]) - (drag.position.x - (_press["from"] as Vector2).x)
			view.clamp_pan()


func _cancel_touch() -> void:
	_press = {}


func _tap(hit: Dictionary) -> void:
	match str(hit["kind"]):
		"bubble":
			_collect(int(hit["id"]))
		"wagon":
			var w := train.wagon(int(hit["id"]))
			if App.state == "TUTORIAL" and int(w["tray"]) > 0:
				_collect(int(hit["id"]))
			else:
				_open_wagon(int(hit["id"]))
		"engine":
			_open_engine()
		"add":
			_open_build()
		_:
			if sheet.showing:
				Audio.play("back")
				sheet.close_sheet()


func _on_action(what: String) -> void:
	match what:
		"load":
			var r := train.load_supplies()
			if not bool(r["ok"]):
				_refuse(str(r["text"]))
		"deliver":
			var r := train.deliver()
			if not bool(r["ok"]):
				_refuse(str(r["text"]))
		"collect":
			var r := train.collect_all()
			if not bool(r["ok"]):
				_refuse(str(r["text"]))
		"travel":
			_open_travel()
	_after_action()


func _collect(id: int) -> void:
	var r := train.collect(id)
	if not bool(r["ok"]):
		_refuse(str(r["text"]))
		return
	_after_action()


func _after_action() -> void:
	_save_wait = minf(_save_wait, 0.4)


func _refuse(text: String) -> void:
	Audio.play("nope")
	App.haptic(20)
	if sheet.showing and _status != null and is_instance_valid(_status):
		_status_left = 3.0
		_status.text = text
		_status.add_theme_color_override("font_color", Pal.CORAL)
		Fx.punch(_status, 0.06, 0.2)
	else:
		say(text, false)


func say(text: String, with_sound: bool = true) -> void:
	if with_sound:
		Audio.play("nope")
	_note_label.text = text
	_note_left = 3.4
	_note.visible = true
	_note.modulate.a = 1.0


# ---- what the rules report ---------------------------------------------------------------------
func _on_event(e: Dictionary) -> void:
	match str(e["type"]):
		"collect":
			var i := view.index_of(int(e["id"]))
			var at := view.bubble_center(i) if i >= 0 else App.viewport_size() * 0.5
			Audio.play("coin" if str(e["item"]) == "coins" else "collect")
			App.haptic(10)
			_burst.sparkle(at, Pal.item(str(e["item"])), 8)
			hud.pop(at + Vector2(0, -30.0), "+%d %s" % [int(e["n"]), "coins" if str(e["item"]) == "coins" else train.item_name(str(e["item"])).to_lower()], Pal.INK, 18.0)
			if int(e.get("left", 0)) > 0:
				say("The hold is full: %d stayed on the tray." % int(e["left"]), false)
		"load":
			Audio.play("load")
			App.haptic(10)
			var got: Dictionary = e["got"]
			var parts: PackedStringArray = []
			for item in got:
				parts.append("+%d %s" % [int(got[item]), train.item_name(str(item)).to_lower()])
			hud.pop(Vector2(App.viewport_size().x * 0.5, hud.top_reserved() + 40.0), ", ".join(parts), Pal.INK, 18.0)
		"deliver":
			Audio.play("deliver")
			App.haptic(15)
			var moved: Dictionary = e["moved"]
			var parts: PackedStringArray = []
			for item in moved:
				parts.append("%d %s" % [int(moved[item]), train.item_name(str(item)).to_lower()])
			hud.banner("Delivered %s" % ", ".join(parts), Pal.MINT_DEEP, 20.0)
		"contract":
			_contract_done(e)
		"coupled":
			Audio.play("couple")
			App.haptic(25)
			view.coupled(int(e["id"]))
			view.show_index(view.index_of(int(e["id"])))
			var i := view.index_of(int(e["id"]))
			if i >= 0:
				_burst.dust(view.car_rect(i).get_center() + Vector2(-view.car_w() * 0.5, view.car_h() * 0.3), Pal.LINEN_DEEP, 10)
			hud.banner("%s coupled!" % train.type_name(str(e["wagon"])), Pal.STEEL, 22.0)
		"uncoupled", "moved":
			Audio.play("clunk")
		"depart":
			Audio.play("whistle")
			App.haptic(20)
			view.pan = 0.0
			hud.banner("Off to %s!" % train.station_name(str(e["to"])), Pal.STEEL, 22.0)
		"arrive":
			Audio.play("arrive")
			App.haptic(20)
			hud.banner("Arrived at %s" % train.station_name(str(e["station"])), Pal.STEEL, 22.0)
		"livery":
			Audio.play("tap")
		"made":
			pass


func _contract_done(e: Dictionary) -> void:
	Audio.play("contract")
	App.haptic(40)
	_burst.confetti(Vector2(App.viewport_size().x * 0.5, App.viewport_size().y * 0.35), [Pal.MINT, Pal.BRASS, Pal.CORAL, Pal.STEEL], 50)
	_cancel_touch()
	var m := KitModal.new("Contract complete!", true, 340.0)
	m.name = "ContractDoneModal"
	var text := "%s: +%d coins." % [str(e["title"]), int(e["coins"])]
	if not str(e["opened"]).is_empty():
		text += " %s is open: the line goes on!" % train.station_name(str(e["opened"]))
	if not str(e["livery"]).is_empty():
		text += " New livery: %s (tap the engine to paint the train)." % str(train.livery(str(e["livery"])).get("name", ""))
	if train.complete():
		text += " Every contract on the line is complete."
	m.add_text(text)
	m.add_button("Wonderful", "primary", "ok")
	App.push_modal(m)


# ---- the tutorial: three touches -------------------------------------------------------------
func _update_tutorial() -> void:
	if App.state != "TUTORIAL":
		_coach.hide_hint()
		return
	if int(train.s["counts"]["delivered"]) > 0:
		_finish_tutorial()
		return
	if not _press.is_empty() or sheet.showing:
		_coach.hide_hint()
		return
	var buttons := {"load": find_child("LoadButton", true, false), "deliver": find_child("DeliverButton", true, false)}
	if train.amount("water") == 0 and int(train.s["counts"]["wheat"]) == 0 and int(train.s["counts"]["collected"]) == 0:
		var b := buttons["load"] as Control
		if b != null:
			_coach.gap = 60.0
			_coach.show_hint("Tap Load to fill up with water from the shed", b.get_global_rect().get_center(), "tap", "above")
		return
	if int(train.s["counts"]["collected"]) == 0:
		var farm := -1
		for i in train.wagons().size():
			if str(train.wagons()[i]["type"]) == "farm":
				farm = i
		if farm < 0:
			_coach.hide_hint()
			return
		var w: Dictionary = train.wagons()[farm]
		view.show_index(farm)
		if int(w["tray"]) > 0:
			_coach.gap = 60.0
			_coach.show_hint("The farm grew wheat! Tap it to collect", view.bubble_center(farm), "tap", "below")
		else:
			_coach.gap = 70.0
			_coach.show_hint("The farm is growing wheat with the water...", view.car_rect(farm).get_center(), "none", "above")
		return
	var d := buttons["deliver"] as Control
	if d != null:
		_coach.gap = 60.0
		_coach.show_hint("Tap Deliver to hand the wheat over", d.get_global_rect().get_center(), "tap", "above")


func _finish_tutorial() -> void:
	_coach.hide_hint()
	Save.data["tutorial_complete"] = true
	App.set_state("PLAYING")
	Save.flush()
	hud.banner("All aboard! The town is yours.", Pal.MINT_DEEP, 24.0)


# ---- sheets -----------------------------------------------------------------------------------
func _start_sheet(kind: String, id: int, title: String, subtitle: String, icon: Control) -> VBoxContainer:
	_sheet_kind = kind
	_sheet_id = id
	_live.clear()
	_status = null
	_status_left = 0.0
	return sheet.begin(title, subtitle, icon)


func _on_sheet_closed() -> void:
	_sheet_kind = ""
	_sheet_id = 0
	_live.clear()
	_status = null


func _add_status(body: VBoxContainer, text: String) -> Label:
	_status = UI.label(text, 15, Pal.INK_SOFT, false, HORIZONTAL_ALIGNMENT_LEFT)
	_status.name = "SheetStatus"
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.y = UI.fs(15) * 2.4
	body.add_child(_status)
	return _status


func _set_status(text: String) -> void:
	if _status == null or not is_instance_valid(_status) or _status_left > 0.0:
		return
	if _status.text != text:
		_status.text = text
		_status.add_theme_color_override("font_color", Pal.INK_SOFT)


func _open_wagon(id: int) -> void:
	var w := train.wagon(id)
	if w.is_empty():
		return
	var type := str(w["type"])
	var def := train.type_def(type)
	var body := _start_sheet("wagon", id, train.type_name(type), "Carriage no. %d. %s" % [id, str(def.get("blurb", ""))], Glyph.new("wagon", 60.0, {"type": type}))
	_add_status(body, "")
	_live.append(func() -> void:
		var ww := train.wagon(id)
		if ww.is_empty():
			return
		var st := train.status(ww)
		var tray := ""
		if def.has("seconds"):
			tray = " On its tray: %d of %d." % [int(ww["tray"]), train.tray_cap(ww)]
		_set_status(str(st["text"]) + "." + tray))
	var row := UI.hbox(8)
	body.add_child(row)
	if def.has("seconds"):
		var collect := UI.button("Collect", "primary", "check")
		collect.name = "CollectButton"
		collect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		collect.pressed.connect(func() -> void: _collect(id))
		row.add_child(collect)
	var moves := UI.hbox(8)
	body.add_child(moves)
	for entry in [["MoveForwardButton", "back", -1], ["MoveBackButton", "forward", 1]]:
		var b := UI.icon_button(str(entry[1]), 52.0, "secondary")
		b.name = str(entry[0])
		var dir := int(entry[2])
		b.pressed.connect(func() -> void:
			var r := train.move(id, dir)
			if not bool(r["ok"]):
				_refuse(str(r["text"]))
			else:
				view.show_index(view.index_of(id))
				_after_action())
		moves.add_child(b)
	var unc := UI.button("Uncouple", "ghost", "close")
	unc.name = "UncoupleButton"
	unc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	unc.pressed.connect(func() -> void:
		var r := train.uncouple(id)
		if not bool(r["ok"]):
			_refuse(str(r["text"]))
		else:
			sheet.close_sheet()
			say("%s waits in the siding, tray and all. Tap the connector to couple it again." % train.type_name(type), false)
			_after_action())
	moves.add_child(unc)


func _open_engine() -> void:
	var body := _start_sheet("engine", 0, "Engine", "Pulls the train. Burns %d coal a journey." % int(train.tuning()["coal_per_journey"]), Glyph.new("engine", 60.0))
	_add_status(body, "")
	_live.append(func() -> void:
		_set_status("Coal %d of %d. Hold %d of %d." % [train.amount("coal"), train.coal_cap(), train.hold_used(), train.hold_cap()]))
	body.add_child(UI.label("PAINT THE TRAIN", 13, Pal.INK_SOFT, true, HORIZONTAL_ALIGNMENT_LEFT))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	body.add_child(grid)
	for l in train.liveries():
		var lid := str(l["id"])
		var owned := (train.s["liveries"] as Array).has(lid)
		var b := UI.button(str(l["name"]) if owned else "Locked", "accent" if str(train.s["livery"]) == lid else "secondary")
		b.name = "Livery%sButton" % lid.to_pascal_case()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void:
			var r := train.set_livery(lid)
			if not bool(r["ok"]):
				_refuse("That paint comes with a contract further down the line.")
			else:
				_open_engine())
		grid.add_child(b)


func _open_build() -> void:
	var body := _start_sheet("build", 0, "Add a carriage", "It couples at the back of the train. %d of %d carriages." % [train.wagons().size(), int(GameData.db()["wagons"]["max_wagons"])], null)
	var grid := GridContainer.new()
	grid.name = "BuildGrid"
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	body.add_child(grid)
	for type in train.type_ids():
		var def := train.type_def(type)
		var b := UI.button("%s  %d" % [str(def["name"]).replace(" Car", ""), int(def["cost"])], "primary" if train.coins() >= int(def["cost"]) else "secondary")
		b.name = "Build%sButton" % type.to_pascal_case()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var t := type
		b.pressed.connect(func() -> void:
			var r := train.build(t)
			if not bool(r["ok"]):
				_refuse(str(r["text"]))
			else:
				sheet.close_sheet()
				_after_action())
		grid.add_child(b)
	_add_status(body, "Farm: water into wheat. Bakery: wheat into bread. Home: passengers who pay a fare for each loaf. Cargo: room in the hold.")
	if not train.siding().is_empty():
		body.add_child(UI.label("IN THE SIDING", 13, Pal.INK_SOFT, true, HORIZONTAL_ALIGNMENT_LEFT))
		for w in train.siding():
			var id := int(w["id"])
			var b := UI.button("Couple %s no. %d" % [train.type_name(str(w["type"])), id], "accent")
			b.name = "Recouple%dButton" % id
			b.pressed.connect(func() -> void:
				var r := train.recouple(id)
				if not bool(r["ok"]):
					_refuse(str(r["text"]))
				else:
					sheet.close_sheet()
					_after_action())
			body.add_child(b)


# ---- panels ------------------------------------------------------------------------------------
func _open_contract() -> void:
	_cancel_touch()
	var m := TrainPanels.contract(train)
	m.closed.connect(func(result: String) -> void:
		if result == "hand_over":
			_on_action("deliver"))
	App.push_modal(m)


func _open_hold() -> void:
	_cancel_touch()
	App.push_modal(TrainPanels.hold(train))


func _open_travel() -> void:
	_cancel_touch()
	if train.travelling():
		return
	var m := TrainPanels.travel(train)
	m.closed.connect(func(result: String) -> void:
		if result.begins_with("go_"):
			var r := train.depart(result.substr(3))
			if not bool(r["ok"]):
				_refuse(str(r["text"]))
			else:
				if sheet.showing:
					sheet.close_sheet()
				_after_action())
	App.push_modal(m)


func _welcome_back(away: Dictionary) -> void:
	if App.state != "PLAYING" or App.modal_count() > 0:
		return
	var made: Dictionary = away["made"]
	if made.is_empty() and str(away["arrived"]).is_empty():
		return
	_cancel_touch()
	var m := KitModal.new("Welcome back", true, 340.0)
	m.name = "AwayModal"
	var parts: PackedStringArray = []
	for item in made:
		parts.append("%d %s" % [int(made[item]), "coins in fares" if str(item) == "coins" else train.item_name(str(item)).to_lower()])
	var text := "You were away for %s." % _time_text(float(away["raw"]))
	if not str(away["arrived"]).is_empty():
		text += " The train arrived at %s." % train.station_name(str(away["arrived"]))
	if not parts.is_empty():
		text += " Your carriages made %s, waiting on their trays." % ", ".join(parts)
	m.add_text(text)
	if bool(away["capped"]):
		var note := UI.label("Time away counts for up to %d hours." % int(train.tuning()["away_cap_hours"]), 14, Pal.INK_SOFT)
		note.name = "AwayCapNote"
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		m.add(note)
	m.add_button("All aboard", "primary", "ok")
	App.push_modal(m)


static func _time_text(seconds: float) -> String:
	var minutes := int(seconds / 60.0)
	if minutes < 60:
		return "%d minute%s" % [minutes, "" if minutes == 1 else "s"]
	var hours := minutes / 60
	return "%d hour%s %d min" % [hours, "" if hours == 1 else "s", minutes % 60]


# ---- the note above the buttons -----------------------------------------------------------------
func _build_note() -> void:
	_note = UI.card(12.0, Pal.LINEN)
	_note.name = "Note"
	_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_note.visible = false
	_note_label = UI.label("", 15, Pal.INK, true)
	_note_label.name = "NoteLabel"
	_note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.add_child(_note_label)
	add_child(_note)


func _update_note(delta: float) -> void:
	if not _note.visible:
		return
	_note_left -= delta
	if _note_left <= 0.0:
		_note.visible = false
		return
	_note.modulate.a = clampf(_note_left / 0.4, 0.0, 1.0)
	var vp := App.viewport_size()
	var w := minf(vp.x - 40.0, 340.0)
	_note.custom_minimum_size.x = w
	_note.size = Vector2(w, 0.0)
	_note.reset_size()
	var floor_y := minf(hud.bottom_reserved(), sheet.top_y() - 6.0)
	if _coach.is_showing():
		floor_y -= 64.0
	_note.position = Vector2((vp.x - _note.size.x) * 0.5, floor_y - _note.size.y - 6.0)


# ---- leaving ---------------------------------------------------------------------------------------
func leave_to(screen: String) -> void:
	if _leaving:
		return
	_leaving = true
	_cancel_touch()
	Save.flush()
	App.go(screen, {})


func leave_to_home() -> void:
	leave_to("home")


func on_back() -> bool:
	if sheet.showing:
		Audio.play("back")
		sheet.close_sheet()
		return true
	return false


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_cancel_touch()
