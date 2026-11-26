extends Bot
## Captures the store-listing screenshots at full device resolution.
##   tools/run_bot.sh bot_store_shots.gd store/screenshots 430x932
## The train is played by the reference player through the real screen; the
## clock is moved on in small steps so it need not wait.

const SIZE := Vector2i(1290, 2796)


func _train() -> Train:
	return App.current.get("train")


func _view() -> TrainView:
	return App.current.get("view")


func _pass(seconds: float) -> void:
	var left := seconds
	while left > 0.0:
		App.clock.travel(minf(45.0, left))
		left -= 45.0
		await wait_frames(2)


func _quiet() -> void:
	for i in 3:
		for b in ["OkButton", "SheetCloseButton"]:
			if find(b) != null:
				await tap_node(b)
				await wait(0.3)
	await wait(3.0)


func _play_until(cond: Callable, limit: int = 300) -> void:
	App.current.set("autoplay", true)
	var guard := 0
	while not cond.call() and guard < limit:
		guard += 1
		await _pass(8.0)
		await wait(0.1)
		if find("OkButton") != null and guard % 3 == 0:
			await tap_node("OkButton")
	App.current.set("autoplay", false)


func run() -> void:
	await wait_state("HOME")
	await wait(1.5)
	await shot_hires("01_home", SIZE)

	step("the first wheat")
	await tap_node("PlayButton")
	await wait_screen("train")
	await wait(0.5)
	var t := _train()
	await tap_node("LoadButton")
	await wait_until(func() -> bool: return int(t.wagons()[0]["tray"]) > 0, 6.0)
	await wait(0.6)
	await shot_hires("02_first_wheat", SIZE)
	await tap(_view().bubble_center(0))
	await tap_node("DeliverButton")
	await wait(0.5)

	step("a home car full of passengers")
	await _play_until(func() -> bool: return t.count_of("home") >= 1)
	await _quiet()
	var home := TrainFixtures.of(t, "home")
	_view().show_index(_view().index_of(home))
	await wait(1.0)
	await shot_hires("03_passengers", SIZE)

	step("the contract board")
	await tap_node("GoalButton")
	await wait(1.0)
	await shot_hires("04_contract_board", SIZE)
	await tap_node("CloseButton")
	await wait(0.4)

	step("adding a carriage")
	_view().show_index(t.wagons().size())
	await wait(0.3)
	await tap(_view().add_rect().get_center())
	await wait(1.0)
	await shot_hires("05_add_a_carriage", SIZE)
	await tap_node("SheetCloseButton")
	await wait(0.3)

	step("on the move")
	await _play_until(func() -> bool: return t.travelling())
	_view().pan = 0.0
	await wait(1.6)
	await shot_hires("06_on_the_move", SIZE)

	step("Mill Town and the bakery at work")
	await _play_until(func() -> bool: return t.at_station() == "mill")
	await _quiet()
	var bakery := TrainFixtures.of(t, "bakery")
	_view().show_index(_view().index_of(bakery))
	await wait(1.0)
	await shot_hires("07_mill_town", SIZE)

	step("the whole line, in new paint")
	await _play_until(func() -> bool: return t.complete(), 500)
	await _quiet()
	t.set_livery("night")
	_view().pan = 0.0
	await wait(1.2)
	await shot_hires("08_night_express", SIZE)
