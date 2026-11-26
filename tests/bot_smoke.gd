extends Bot
## Play-test bot: starts the real game and plays it with real touch events -
## the three guided touches (timed: T06), refusals, a full tray and a full
## hold, a new carriage, reordering and uncoupling, a contract delivered (and
## delivered again: T05), the livery, a journey, the app sent to the
## background, time away, and the whole line finished by the reference player.
##   tools/run_bot.sh bot_smoke.gd <shots dir> 390x844


func _train() -> Train:
	return App.current.get("train")


func _view() -> TrainView:
	return App.current.get("view")


func _text(node_name: String) -> String:
	var n := find(node_name)
	if n is Label:
		return (n as Label).text
	if n is Button:
		return (n as Button).text
	return ""


func _disk() -> Dictionary:
	var store := SaveStore.new(Save.store.path, Save.store.defaults, Progress.SAVE_VERSION)
	store.sanitize_fn = Progress.sanitize
	store.load_data()
	return store.data


## Game time passes while the game is open (in steps under the welcome-back threshold).
func _pass(seconds: float) -> void:
	var left := seconds
	while left > 0.0:
		App.clock.travel(minf(45.0, left))
		left -= 45.0
		await wait_frames(2)


func _tap_car(id: int) -> void:
	var i := _view().index_of(id)
	_view().show_index(i)
	await wait(0.2)
	await tap(_view().car_rect(i).get_center() + Vector2(0, _view().car_h() * 0.1))
	await wait(0.4)


func _tap_bubble(id: int) -> void:
	var i := _view().index_of(id)
	_view().show_index(i)
	await wait(0.2)
	await tap(_view().bubble_center(i))
	await wait(0.3)


func _close_sheet() -> void:
	if find("SheetCloseButton") != null:
		await tap_node("SheetCloseButton")
		await wait(0.3)


func run() -> void:
	step("cold start: home screen")
	await wait_state("HOME")
	await wait(0.8)
	audit_layout()
	await shot("home")
	expect(_text("PlayButton") == "PLAY", "a new player is offered PLAY")

	step("settings from home")
	await tap_node("SettingsButton")
	await wait_for("SettingsModal")
	await wait(0.4)
	audit_layout()
	await tap_node("ReducedMotionToggle")
	expect(bool(Save.setting("reduced_motion")), "reduce-motion toggle switches on")
	await tap_node("ReducedMotionToggle")
	expect(not bool(Save.setting("reduced_motion")), "and off again")
	var slider := await wait_for("SfxSlider")
	if slider != null:
		var r := slider.get_global_rect()
		await drag(Vector2(r.position.x + r.size.x * 0.9, r.get_center().y), Vector2(r.position.x + r.size.x * 0.3, r.get_center().y), 0.2)
		expect(float(Save.setting("sfx")) < 0.6, "dragging the SFX slider lowers the volume (now %.2f)" % float(Save.setting("sfx")))
	await tap_node("DoneButton")
	await wait(0.3)

	# ---- T06: the first three touches, timed -----------------------------------------------------
	step("the first visit: three guided touches, well inside 15 seconds (T06)")
	await tap_node("PlayButton")
	await wait_screen("train")
	var started := App.clock.now()
	await wait(0.8)
	audit_layout()
	await shot("tutorial_start")
	var t := _train()
	expect(App.state == "TUTORIAL", "a first visit starts in TUTORIAL state")
	var coach: Array = App.current.find_children("*", "Coach", true, false)
	expect(not coach.is_empty() and (coach[0] as Coach).is_showing() and (coach[0] as Coach).text.contains("Load"), "within a second the guide points at Load")
	await tap_node("DeliverButton")
	await wait(0.3)
	expect(_text("NoteLabel").contains("None of it is in the hold"), "Deliver with an empty hold says why: %s" % _text("NoteLabel"))
	await tap_node("LoadButton")
	await wait(0.3)
	expect(t.amount("water") > 0 and t.amount("coal") == t.coal_cap(), "touch 1: Load fills the hold with water and the tender with coal")
	var farm := TrainFixtures.of(t, "farm")
	await wait_until(func() -> bool: return int(t.wagon(farm)["tray"]) > 0, 6.0)
	await shot("first_wheat")
	expect((coach[0] as Coach).text.contains("Tap it"), "the guide points at the wheat: %s" % (coach[0] as Coach).text)
	await _tap_bubble(farm)
	expect(t.amount("wheat") >= 1, "touch 2: tapping the bubble collects the wheat")
	await tap_node("DeliverButton")
	await wait(0.4)
	expect(int(t.delivered("c1").get("wheat", 0)) >= 1, "touch 3: Deliver hands it over")
	expect(App.state == "PLAYING", "the tutorial is over")
	var took := App.clock.now() - started
	expect(took < 15.0, "from PLAY to the first delivery in %.1f s of play (under 15)" % took)
	expect(bool(_disk()["tutorial_complete"]), "tutorial completion is saved")
	audit_layout()
	await shot("tutorial_done")

	# ---- looking inside ------------------------------------------------------------------------
	step("tap a carriage: what it is doing")
	await _tap_car(TrainFixtures.of(t, "bakery"))
	expect(find("SheetStatus") != null and _text("SheetStatus").contains("wheat"), "the bakery's sheet says what it needs: %s" % _text("SheetStatus"))
	audit_layout()
	await shot("bakery_sheet")
	await _close_sheet()

	# ---- T03 -------------------------------------------------------------------------------------
	step("a full tray stops the farm; a full hold keeps the rest on the tray (T03)")
	t.s["hold"]["water"] = 8
	await _pass(120.0)
	var fw := t.wagon(farm)
	expect(int(fw["tray"]) == t.tray_cap(fw), "two minutes later the farm's tray is full (%d)" % int(fw["tray"]))
	var water := t.amount("water")
	await _pass(60.0)
	expect(t.amount("water") == water, "and it takes no more water while it is full")
	await shot("tray_full")
	# the bot fills the hold with bread (nothing on this train eats it yet), leaving room for two;
	# with no water or wheat in the hold, nothing starts a batch and frees room meanwhile
	t.s["hold"]["water"] = 0
	t.s["hold"]["wheat"] = 0
	t.s["hold"]["bread"] = t.hold_room() - 2
	var tray := int(fw["tray"])
	await _tap_bubble(farm)
	expect(int(fw["tray"]) == tray - 2, "only two fit: the rest stay on the tray (%d left)" % int(fw["tray"]))
	expect(_text("NoteLabel").contains("stayed on the tray"), "and the note says so: %s" % _text("NoteLabel"))
	t.s["hold"]["wheat"] = 0
	t.s["hold"]["bread"] = int(t.s["hold"]["bread"]) + t.hold_room()
	await _tap_bubble(farm)
	expect(_text("NoteLabel").contains("hold is full") and int(fw["tray"]) == tray - 2, "a full hold refuses, and nothing is lost (tray %d, was %d): %s" % [int(fw["tray"]), tray - 2, _text("NoteLabel")])
	t.s["hold"]["bread"] = 0
	t.s["hold"]["water"] = 2

	# ---- a new carriage --------------------------------------------------------------------------
	step("tap the connector: a new carriage clicks into place")
	t.s["coins"] = 300   # the bot is given coins so it need not wait for them
	_view().show_index(t.wagons().size())
	await wait(0.3)
	await tap(_view().add_rect().get_center())
	await wait(0.4)
	audit_layout()
	await shot("build_sheet")
	await tap_node("BuildHomeButton")
	await wait(0.2)
	var home := TrainFixtures.of(t, "home")
	expect(home > 0 and t.wagons().size() == 3, "a Home Car is coupled")
	await wait(0.8)
	await shot("home_coupled")
	t.s["hold"]["bread"] = 2
	await _pass(31.0)
	expect(int(t.wagon(home)["tray"]) > 0, "its passengers eat a loaf and pay a fare")
	var coins := t.coins()
	await _tap_bubble(home)
	expect(t.coins() > coins, "tapping the fare bubble puts the coins in the wallet")

	# ---- T02 ---------------------------------------------------------------------------------------
	step("reorder and uncouple: every carriage keeps its id (T02)")
	var ids := t.wagon_ids()
	await _tap_car(farm)
	await tap_node("MoveBackButton")
	await wait(0.3)
	expect(t.wagon_ids()[1] == farm, "the farm moves one place back")
	var sorted_ids := ids.duplicate()
	sorted_ids.sort()
	var now_ids := t.wagon_ids()
	now_ids.sort()
	expect(now_ids == sorted_ids, "the same ids, in a new order")
	tray = int(t.wagon(farm)["tray"])
	await tap_node("UncoupleButton")
	await wait(0.4)
	expect(not t.wagon_ids().has(farm) and t.siding().size() == 1, "uncoupled into the siding")
	_view().show_index(t.wagons().size())
	await wait(0.3)
	await tap(_view().add_rect().get_center())
	await wait(0.4)
	await tap_node("Recouple%dButton" % farm)
	await wait(0.4)
	expect(t.wagon_ids().has(farm) and int(t.wagon(farm)["tray"]) == tray, "coupled again: same id, same tray")

	# ---- T05 -------------------------------------------------------------------------------------
	step("a contract completed once, and only once (T05)")
	t.s["hold"]["wheat"] = 12
	coins = t.coins()
	await tap_node("GoalButton")
	await wait_for("ContractModal")
	await wait(0.3)
	audit_layout()
	await shot("contract_board")
	await tap_node("HandOverButton")
	expect(await wait_for("ContractDoneModal") != null, "the contract is complete")
	expect(t.coins() == coins + 30, "and pays 30")
	await wait(0.4)
	audit_layout()
	await shot("contract_done")
	await tap_node("OkButton")
	await wait(0.3)
	var wheat := t.amount("wheat")
	await tap_node("DeliverButton")
	await wait(0.3)
	expect(t.coins() == coins + 30 and t.amount("wheat") == wheat, "delivering again pays nothing and takes nothing")
	expect(_text("NoteLabel").contains("already complete"), "and says so: %s" % _text("NoteLabel"))

	step("the new paint")
	_view().show_index(-1)
	await wait(0.2)
	await tap(_view().car_rect(-1).get_center())
	await wait(0.4)
	await tap_node("LiveryMintButton")
	await wait(0.3)
	expect(str(t.s["livery"]) == "mint", "the train is painted mint")
	await shot("livery")
	await _close_sheet()

	# ---- travel ----------------------------------------------------------------------------------------
	step("a journey to Mill Town")
	await tap_node("TravelButton")
	await wait_for("TravelModal")
	await wait(0.3)
	audit_layout()
	await shot("travel")
	var coal := t.amount("coal")
	await tap_node("GoMillButton")
	await wait(0.6)
	expect(t.travelling() and t.amount("coal") == coal - 1, "away, burning one coal")
	expect(find("JourneyLabel") != null and _text("JourneyLabel").contains("Mill Town"), "the bar says where to: %s" % _text("JourneyLabel"))
	var view := _view()
	await drag(Vector2(320, view.area.get_center().y), Vector2(60, view.area.get_center().y), 0.4)
	await wait(0.3)
	expect(view.pan > 50.0, "a swipe pans along the train (%.0f px)" % view.pan)
	await shot("journey")
	await _pass(25.0)
	await wait(0.5)
	expect(t.at_station() == "mill", "arrived at Mill Town")
	await shot("mill_town")

	# ---- interruptions -------------------------------------------------------------------------------
	await tap_node("CollectButton")
	await wait(0.3)
	t.s["hold"]["water"] = mini(6, t.hold_room())
	step("app sent to the background: paused and saved")
	App.notification(NOTIFICATION_APPLICATION_PAUSED)
	Save.notification(NOTIFICATION_APPLICATION_PAUSED)
	await wait_frames(4)
	expect(App.state == "PAUSED", "backgrounding the app pauses the train")
	var saved := _disk()
	var disk_ids: Array = []
	for w in saved["train"]["wagons"]:
		disk_ids.append(int(w["id"]))
	expect(disk_ids == t.wagon_ids(), "save is flushed on background, carriage ids and all (T02)")

	step("back after five hours: production counts for three (T04)")
	t.s["hold"]["water"] = 6
	App.clock.travel(5.0 * 3600.0)
	await tap_node("ResumeButton")
	await wait(0.6)
	expect(await wait_for("AwayModal") != null, "a welcome-back note says what the carriages made")
	expect(find("AwayCapNote") != null, "and that time away counts for up to three hours")
	audit_layout()
	await shot("welcome_back")
	await tap_node("OkButton")
	await wait(0.3)

	# ---- the rest of the line -----------------------------------------------------------------------------
	step("the reference player finishes the line")
	App.current.set("autoplay", true)
	var guard := 0
	while not t.complete() and guard < 400:
		guard += 1
		await _pass(10.0)
		await wait(0.1)
		if find("OkButton") != null and guard % 3 == 0:
			await tap_node("OkButton")
	App.current.set("autoplay", false)
	expect(t.complete(), "every contract on the line is complete")
	await wait(0.6)
	if find("OkButton") != null:
		await tap_node("OkButton")
		await wait(0.3)
	expect(t.wagons().size() >= 5, "the train has grown to %d carriages" % t.wagons().size())
	audit_layout()
	await shot("line_complete")

	step("the back button: pause, then home")
	while App.modal_count() > 0:
		App.handle_back()
		await wait(0.3)
	App.handle_back()
	await wait_state("PAUSED")
	await tap_node("PauseHomeButton")
	await wait_screen("home")
	await wait(0.6)
	audit_layout()
	await shot("home_end")
	expect(_text("PlayButton") == "CONTINUE", "home offers CONTINUE")
	expect(_text("ProgressLine").contains("Every contract"), "and says the line is done: %s" % _text("ProgressLine"))
	expect((_disk()["train"]["done"] as Array).size() == 3, "all three contracts are in the save file")
	audit_touch_targets()
