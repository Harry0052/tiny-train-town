extends Screen
## Home: the title, one big PLAY / CONTINUE button, how far the line has come,
## and the settings. The player's own train steams by behind it.

var _view: TrainView
var _train: Train


func _enter() -> void:
	App.set_state("HOME")
	Audio.play_music("theme")
	_train = Progress.train(Save.data)
	_view = TrainView.new()
	_view.name = "HomeTrain"
	_view.train = _train
	_view.show_station = false
	add_child(_view)

	var safe := UI.safe_area(20.0, 520.0)
	add_child(safe)
	var col := UI.vbox(8)
	safe.add_child(col)
	var top := UI.hbox(8)
	col.add_child(top)
	var badge := UI.card(0.0, Draw.alpha(Pal.LINEN, 0.95), false)
	badge.name = "CoinBadge"
	var bsb := badge.get_theme_stylebox("panel") as StyleBoxFlat
	bsb.set_corner_radius_all(26)
	bsb.content_margin_left = 12
	bsb.content_margin_right = 16
	bsb.content_margin_top = 8
	bsb.content_margin_bottom = 8
	var brow := UI.hbox(6)
	brow.add_child(Glyph.new("item", 22.0, {"id": "coins"}))
	var count := UI.label("%d coins" % _train.coins(), 16, Pal.INK, true)
	count.name = "CoinCount"
	brow.add_child(count)
	badge.add_child(brow)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(badge)
	top.add_child(UI.spacer(true))
	var settings := UI.icon_button("gear", 52.0, "secondary")
	settings.name = "SettingsButton"
	settings.pressed.connect(func() -> void: Panels.open_settings())
	top.add_child(settings)

	var logo := UI.vbox(0)
	logo.name = "Logo"
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(logo)
	var t1 := UI.fit(UI.title("TINY TRAIN", 54.0 / UI.text_scale, Pal.STEEL))
	logo.add_child(UI.snug(t1, 0.8))
	var t2 := UI.fit(UI.title("TOWN", 64.0 / UI.text_scale, Pal.BRASS_DEEP))
	logo.add_child(UI.snug(t2, 0.8))
	var tag := UI.label("A little town on rails, one carriage at a time.", 16, Pal.INK, true)
	tag.name = "Tagline"
	tag.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(tag)
	col.add_child(UI.spacer(true))

	var next := UI.card(10.0, Draw.alpha(Pal.LINEN, 0.95), false)
	next.name = "NextCard"
	var nrow := UI.hbox(8)
	nrow.add_child(KitIcon.new("flag", Pal.STEEL, 22))
	var goal := UI.label(_progress_line(), 15, Pal.INK, true, HORIZONTAL_ALIGNMENT_LEFT)
	goal.name = "ProgressLine"
	goal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nrow.add_child(goal)
	next.add_child(nrow)
	col.add_child(next)
	var play := UI.button("CONTINUE" if Progress.has_played(Save.data) else "PLAY", "primary", "play")
	play.name = "PlayButton"
	play.custom_minimum_size.y = 68
	play.pressed.connect(func() -> void: App.go("train", {}))
	col.add_child(play)
	Fx.rise_in(play, 0.05)


func _progress_line() -> String:
	if not Progress.has_played(Save.data):
		return "The engine is waiting at Meadow Halt with a farm and a bakery."
	if _train.complete():
		return "Every contract on the line is complete. %d carriages strong!" % _train.wagons().size()
	return "%d of %d contracts done, %d carriages. %s." % [(_train.s["done"] as Array).size(), _train.station_ids().size(), _train.wagons().size(), _train.goal()]


func _process(_delta: float) -> void:
	var vp := App.viewport_size()
	var tag := find_child("Tagline", true, false) as Control
	var next := find_child("NextCard", true, false) as Control
	if tag == null or next == null:
		return
	var top := tag.get_global_rect().end.y + 4.0
	var bottom := next.get_global_rect().position.y - 4.0
	_view.area = Rect2(0.0, top, vp.x, maxf(120.0, bottom - top))


func on_back() -> bool:
	return false
