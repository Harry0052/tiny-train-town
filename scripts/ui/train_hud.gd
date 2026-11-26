class_name TrainHud
extends Control
## The train's fixed controls. Top: coins, the hold (tap for the inventory),
## coal, pause, and the goal line (tap for the station's contract). Bottom,
## under the thumbs: what can be done here - load supplies, deliver, collect
## everything, travel - or, on the move, how far the journey has come.

signal pause_pressed
signal goal_pressed
signal hold_pressed
signal action(what: String)

var _top: Control
var _bottom: Control
var _coins: Label
var _hold: Label
var _coal: Label
var _goal_label: Label
var _station_row: Control
var _journey_row: Control
var _journey_label: Label
var _journey_bar: KitBar
var _buttons: Dictionary = {}
var _float_host: Control
var _recent: Array[Dictionary] = []
var _clock: float = 0.0
var _banner_at: float = -100.0
var _banner_slot: int = 0
var _shown: Dictionary = {}


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_float_host = Control.new()
	_float_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_float_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_float_host)
	var safe := UI.safe_area(10.0, 560.0)
	add_child(safe)
	var col := UI.vbox(6)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe.add_child(col)

	_top = UI.vbox(6)
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_top)
	var row := UI.hbox(6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top.add_child(row)
	_coins = _chip(row, "CoinsChip", "coins", Callable())
	_hold = _chip(row, "HoldButton", "hold", func() -> void: hold_pressed.emit())
	_coal = _chip(row, "CoalChip", "coal", func() -> void: hold_pressed.emit())
	var pause := UI.icon_button("pause", 52.0, "secondary")
	pause.name = "PauseButton"
	pause.pressed.connect(func() -> void: pause_pressed.emit())
	row.add_child(pause)
	var goal := UI.button(" ", "secondary", "flag")
	goal.name = "GoalButton"
	goal.custom_minimum_size.y = 52.0 + 8.0 * (UI.text_scale - 1.0) / 0.15
	goal.pressed.connect(func() -> void: goal_pressed.emit())
	_top.add_child(goal)
	_goal_label = UI.label("", 15, Pal.INK, true, HORIZONTAL_ALIGNMENT_LEFT)
	_goal_label.name = "GoalLabel"
	_goal_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_goal_label.max_lines_visible = 2
	_goal_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_goal_label.offset_left = 50
	_goal_label.offset_right = -12
	_goal_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	goal.add_child(_goal_label)

	col.add_child(UI.spacer(true))

	_bottom = UI.vbox(8)
	_bottom.name = "BottomBar"
	_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_bottom)
	_journey_row = UI.vbox(4)
	_journey_row.name = "JourneyRow"
	_journey_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom.add_child(_journey_row)
	_journey_label = UI.label("", 16, Pal.INK, true)
	_journey_label.name = "JourneyLabel"
	_journey_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_journey_row.add_child(_journey_label)
	_journey_bar = KitBar.new()
	_journey_bar.name = "JourneyBar"
	_journey_bar.custom_minimum_size = Vector2(0, 14)
	_journey_row.add_child(_journey_bar)
	_station_row = UI.hbox(8)
	_station_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom.add_child(_station_row)
	for entry in [["load", "Load", "secondary", "plus"], ["deliver", "Deliver", "secondary", "flag"]]:
		_station_row.add_child(_action_button(entry))
	var row2 := UI.hbox(8)
	row2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom.add_child(row2)
	for entry in [["collect", "Collect all", "secondary", "check"], ["travel", "Travel", "primary", "map"]]:
		row2.add_child(_action_button(entry))


func _action_button(entry: Array) -> KitButton:
	var b := UI.button(str(entry[1]), str(entry[2]), str(entry[3]))
	b.name = "%sButton" % str(entry[0]).to_pascal_case()
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = 56
	var what := str(entry[0])
	b.pressed.connect(func() -> void: action.emit(what))
	_buttons[what] = b
	return b


func _chip(row: HBoxContainer, node_name: String, icon: String, on_press: Callable) -> Label:
	var b := UI.button(" ", "secondary")
	b.name = node_name
	b.custom_minimum_size = Vector2(0, 52.0)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if on_press.is_valid():
		b.pressed.connect(on_press)
	else:
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(b)
	var ic := Control.new()
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.position = Vector2(8, 12)
	ic.size = Vector2(28, 28)
	ic.draw.connect(func() -> void:
		if icon == "hold":
			Draw.rounded_rect(ic, Rect2(4, 8, 20, 16), Pal.WOOD, 3.0)
			ic.draw_line(Vector2(4, 13), Vector2(24, 13), Pal.WOOD_DEEP, 2.0)
		else:
			TrainArt.item(ic, Vector2(14, 14), 10.0, icon))
	b.add_child(ic)
	var l := UI.label("", 17, Pal.INK, true, HORIZONTAL_ALIGNMENT_LEFT)
	l.name = node_name.replace("Button", "").replace("Chip", "") + "Count"
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.offset_left = 38
	l.offset_right = -4
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UI.fit(l, 11)
	b.add_child(l)
	return l


func _process(delta: float) -> void:
	_clock += delta


func top_reserved() -> float:
	return _top.get_global_rect().end.y + 4.0 if _top != null else 130.0


func bottom_reserved() -> float:
	if _bottom != null and _bottom.visible:
		return _bottom.get_global_rect().position.y - 4.0
	return App.viewport_size().y - float(App.safe_margins()["bottom"]) - 10.0


func set_bottom_visible(on: bool) -> void:
	if _bottom != null and _bottom.visible != on:
		_bottom.visible = on


func goal_text() -> String:
	return _goal_label.text if _goal_label != null else ""


func chip_pos(what: String) -> Vector2:
	var l := {"coins": _coins, "hold": _hold, "coal": _coal}.get(what) as Label
	return l.get_global_rect().get_center() if l != null else Vector2.ZERO


func refresh(t: Train) -> void:
	_show(_coins, "coins", str(t.coins()))
	_show(_hold, "hold", "%d/%d" % [t.hold_used(), t.hold_cap()])
	_show(_coal, "coal", "%d/%d" % [t.amount("coal"), t.coal_cap()])
	var goal := t.goal()
	if _goal_label.text != goal:
		_goal_label.text = goal
	var moving := t.travelling()
	_journey_row.visible = moving
	_station_row.visible = not moving
	(_buttons["travel"] as KitButton).visible = not moving
	if moving:
		var trip: Dictionary = t.s["trip"]
		var text := "On the way to %s: %d s" % [t.station_name(str(trip["to"])), int(ceil(float(trip["left"])))]
		if _journey_label.text != text:
			_journey_label.text = text
		_journey_bar.value = t.journey_progress()


func _show(l: Label, key: String, text: String) -> void:
	if str(_shown.get(key, "")) == text:
		return
	var first := not _shown.has(key)
	_shown[key] = text
	l.text = text
	UI.refit(l)
	if not first:
		Fx.punch(l.get_parent() as Control, 0.1, 0.2)


func pop(screen_pos: Vector2, text: String, color: Color, size_px: float = 20.0) -> void:
	var sz := App.viewport_size()
	var p := Vector2(clampf(screen_pos.x, 60.0, sz.x - 60.0), clampf(screen_pos.y, top_reserved() + 20.0, sz.y - 120.0))
	_recent = _recent.filter(func(r: Dictionary) -> bool: return _clock - float(r["at"]) < 0.7)
	var moved := true
	while moved:
		moved = false
		for r in _recent:
			var other: Vector2 = r["pos"]
			if absf(other.x - p.x) < 120.0 and absf(other.y - p.y) < 26.0:
				p.y = other.y - 26.0
				moved = true
	p.y = maxf(p.y, top_reserved() + 20.0)
	_recent.append({"pos": p, "at": _clock})
	Fx.float_text(_float_host, p, text, color, size_px, 46.0, Pal.LINEN)


func banner(text: String, color: Color, size_px: float = 24.0) -> void:
	var sz := App.viewport_size()
	_banner_slot = (_banner_slot + 1) % 3 if _clock - _banner_at < 1.3 else 0
	_banner_at = _clock
	Fx.float_text(_float_host, Vector2(sz.x * 0.5, top_reserved() + 36.0 + 36.0 * float(_banner_slot)), text, color, size_px, 24.0, Pal.LINEN)
