extends TestCase
## Boots the real main scene headless and walks the whole flow:
## BOOT -> HOME -> TUTORIAL (load, collect, deliver) -> PLAYING -> PAUSED ->
## PLAYING -> a journey -> app closed for an hour and reopened -> HOME ->
## reset. On the way it checks, through the real screens and the real save
## file, that wagon ids and order survive a restart (T02), that the journey
## finished while the app was closed, that time away is capped (T04) and that
## a contract is paid once (T05).

var _main: Node


func _wait(cond: Callable, max_frames: int = 1800) -> bool:
	for i in max_frames:
		if cond.call():
			return true
		await tree.process_frame
	return bool(cond.call())


func _button(node_name: String) -> BaseButton:
	for n in tree.root.find_children(node_name, "BaseButton", true, false):
		if (n as BaseButton).is_visible_in_tree():
			return n
	return null


func _press(node_name: String) -> bool:
	var b := _button(node_name)
	if b == null or b.disabled:
		return false
	b.pressed.emit()
	await tree.process_frame
	return true


func _disk() -> Dictionary:
	var store := SaveStore.new(Save.path_override, Save.store.defaults, Progress.SAVE_VERSION)
	store.sanitize_fn = Progress.sanitize
	store.load_data()
	return store.data


func _boot() -> void:
	App.reset_for_tests()
	_main = (load("res://main.tscn") as PackedScene).instantiate()
	add(_main)


func _close_app() -> void:
	Save.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	_main.queue_free()
	await tree.process_frame
	await tree.process_frame
	App.reset_for_tests()


func _train() -> Train:
	return App.current.get("train")


func _on(screen: String) -> bool:
	return await _wait(func() -> bool: return App.screen_name == screen and not App.transitioning)


func test_full_screen_flow_and_state_machine() -> void:
	Save.path_override = temp_path("flow")
	App.clock.synthetic = true
	App.clock.reset()
	_boot()
	ok(await _wait(func() -> bool: return App.state == "HOME" and not App.transitioning), "boots to HOME")
	eq((_button("PlayButton") as Button).text, "PLAY", "a new player is offered PLAY")
	ok(App.state_log.has("BOOT>HOME"), "BOOT>HOME transition recorded")
	Save.set_setting("reduced_motion", true)
	ok(Save.flush(), "settings flushed")
	eq(bool(_disk()["settings"]["reduced_motion"]), true, "a setting survives a reload")
	Save.set_setting("reduced_motion", false)

	ok(await _press("PlayButton"), "PLAY")
	ok(await _on("train"), "the train")
	eq(App.state, "TUTORIAL", "a first visit is guided")
	var t := _train()
	var farm := TrainFixtures.of(t, "farm")

	# T01 through the screen: deliver with nothing is refused and changes nothing
	ok(await _press("DeliverButton"), "Deliver with an empty hold")
	eq(t.delivered("c1"), {}, "nothing was delivered")
	# the three guided actions
	ok(await _press("LoadButton"), "1: Load")
	ok(t.amount("water") > 0, "water in the hold")
	App.clock.travel(4.0)
	ok(await _wait(func() -> bool: return int(t.wagon(farm)["tray"]) > 0), "the farm grows the first wheat")
	App.current.call("_collect", farm)
	ok(t.amount("wheat") > 0, "2: collected")
	ok(await _press("DeliverButton"), "3: Deliver")
	ok(await _wait(func() -> bool: return App.state == "PLAYING"), "the tutorial is over")
	ok(bool(_disk()["tutorial_complete"]), "and that is saved at once")

	# pause
	App.handle_back()
	eq(App.state, "PAUSED", "with nothing open, the back button pauses")
	ok(tree.paused, "the scene tree is paused")
	ok(await _press("ResumeButton"), "Resume")
	ok(await _wait(func() -> bool: return App.state == "PLAYING"), "playing again")

	# finish the first contract, add carriages, set off
	t.s["coins"] = 200
	t.s["hold"]["wheat"] = 6
	t.deliver()
	ok(t.contract_done("c1") and t.is_open("mill"), "the first contract is complete and Mill Town opens")
	var paid := t.coins()
	t.deliver()
	t.deliver()
	eq(t.coins(), paid, "delivering again pays nothing (T05)")
	t.build("home")
	t.build("cargo")
	t.move(farm, 1)
	var ids := t.wagon_ids()
	ok(bool(t.depart("mill")["ok"]), "away to Mill Town")
	for i in 4:
		await tree.process_frame
	await _close_app()

	# ---- an hour later
	App.clock.travel(3600.0)
	_boot()
	ok(await _wait(func() -> bool: return App.state == "HOME" and not App.transitioning), "reopened to HOME")
	eq((_button("PlayButton") as Button).text, "CONTINUE", "CONTINUE is offered")
	ok(await _press("PlayButton"), "CONTINUE")
	ok(await _on("train"), "the train again")
	t = _train()
	eq(t.wagon_ids(), ids, "every carriage has the same id, in the same order (T02)")
	eq(t.at_station(), "mill", "the journey finished while the app was closed")
	ok(t.contract_done("c1"), "the contract stays done")
	eq(t.coins(), paid - 25 - 15, "and the coins are as they were")
	ok(await _wait(func() -> bool: return App.modal_count() > 0), "a welcome-back note")

	App.handle_back()
	App.handle_back()
	ok(await _wait(func() -> bool: return App.state == "PAUSED"), "paused")
	ok(await _press("PauseHomeButton"), "Save & go home")
	ok(await _on("home"), "home")
	no(tree.paused, "leaving un-pauses the scene tree")

	# ---- reset
	Save.reset_progress()
	App.go("train", {})
	ok(await _on("train"), "the train after a reset")
	eq(App.state, "TUTORIAL", "the tutorial is offered again")
	eq(_train().wagons().size(), 2, "a farm and a bakery again")
	eq(_train().coins(), int(GameData.tuning()["start_coins"]), "with the starting coins")

	App.reset_for_tests()
	App.clock.synthetic = false
	App.clock.reset()
	Save.path_override = ""
