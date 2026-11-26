extends TestCase
## The train rules: the blueprint tests (T01-T05; T06 is a timed bot check and
## a manual test) and the everyday rules around them - supplies, collecting,
## contracts, journeys and coal, building, liveries, time away, save repair.

const T0 := TrainFixtures.T0


func _run(t: Train, seconds: float, step: float = 1.0) -> void:
	var now := float(t.s["clock"]) if float(t.s["clock"]) > 0.0 else T0
	if float(t.s["clock"]) <= 0.0:
		t.advance(now)
	var end := now + seconds
	while now < end - 0.0001:
		now = minf(end, now + step)
		t.advance(now)


func test_the_content_matches_the_blueprint() -> void:
	var db := GameData.db()
	eq((db["wagons"]["wagons"] as Array).size(), 4, "four carriage types")
	eq((db["stations"] as Array).size(), 3, "three stations")
	var recipes := 0
	for w in db["wagons"]["wagons"]:
		if w.has("makes"):
			recipes += 1
	eq(recipes, 2, "two item recipes (wheat, bread)")
	var contracts := 0
	for st in db["stations"]:
		if st.has("contract"):
			contracts += 1
	eq(contracts, 3, "three contracts")
	ok((db["liveries"] as Array).size() >= 2, "a choice of decoration")
	eq(db["wagons"]["start"], ["farm", "bakery"], "engine, farm and bakery to start")


func test_a_new_train() -> void:
	var t := TrainFixtures.fresh()
	eq(t.wagons().size(), 2, "two carriages behind the engine")
	eq(t.at_station(), "meadow", "standing at Meadow Halt")
	eq(t.coins(), int(GameData.tuning()["start_coins"]), "starting coins")
	eq(t.amount("water"), 0, "no water yet")
	eq(t.goal(), "Tap Load to take water from the shed", "the first goal")
	eq(TrainFixtures.broken(t), "", "a new train is sound")


# ---- T01 ----------------------------------------------------------------------------------
func test_t01_production_requires_actual_input() -> void:
	var t := TrainFixtures.fresh()
	var farm := t.wagon(TrainFixtures.of(t, "farm"))
	var bakery := t.wagon(TrainFixtures.of(t, "bakery"))
	_run(t, 600.0)
	eq(int(farm["tray"]), 0, "a farm with no water makes nothing in ten minutes")
	eq(int(bakery["tray"]), 0, "a bakery with no wheat makes nothing")
	ok(str(t.status(farm)["text"]).contains("water"), "and the farm says what it needs: %s" % str(t.status(farm)["text"]))
	ok(bool(t.load_supplies()["ok"]), "load water")
	var water := t.amount("water")
	_run(t, 3.0)
	eq(int(farm["tray"]), 1, "with water the first wheat comes quickly")
	eq(t.amount("water"), water - 1, "one water taken from the hold for it")
	_run(t, 600.0)
	var batches := int(t.s["counts"]["wheat"]) + (1 if bool(farm["busy"]) else 0)
	eq(batches, water - t.amount("water"), "every water taken became one wheat (or is becoming one), no more")
	eq(int(bakery["tray"]), 0, "the bakery still has no wheat: it only uses what is in the hold")
	t.collect(int(farm["id"]))
	_run(t, 30.0)
	ok(int(bakery["tray"]) >= 1, "once wheat is in the hold the bakery bakes")


# ---- T02 ----------------------------------------------------------------------------------
func test_t02_disconnect_and_reorder_keep_wagon_ids() -> void:
	var t := TrainFixtures.rich()
	t.build("home")
	t.build("cargo")
	var ids := t.wagon_ids()
	var farm_id := TrainFixtures.of(t, "farm")
	t.wagon(farm_id)["tray"] = 4
	ok(bool(t.move(farm_id, 1)["ok"]), "the farm moves one place back")
	eq(t.wagon_ids()[1], farm_id, "it is second now")
	var sorted_before := ids.duplicate()
	sorted_before.sort()
	var sorted_after := t.wagon_ids()
	sorted_after.sort()
	eq(sorted_after, sorted_before, "the same ids, only in another order")
	eq(str(t.move(t.wagon_ids()[0], -1)["why"]), "end", "the first carriage cannot go before the engine")
	ok(bool(t.uncouple(farm_id)["ok"]), "the farm is uncoupled into the siding")
	no(t.wagon_ids().has(farm_id), "it is off the train")
	eq(int(t.wagon(farm_id)["tray"]), 4, "with its tray still on it")
	t.s["hold"]["water"] = 5
	_run(t, 120.0)
	eq(int(t.wagon(farm_id)["tray"]), 4, "a carriage in the siding does nothing")
	ok(bool(t.recouple(farm_id)["ok"]), "and is coupled again")
	ok(t.wagon_ids().has(farm_id), "with the same id")
	eq(int(t.wagon(farm_id)["tray"]), 4, "and the same tray")
	var json := JSON.stringify(t.s)
	var again := Train.new(GameData.db(), JSON.parse_string(json))
	eq(again.wagon_ids(), t.wagon_ids(), "ids and order survive a save and reload")
	t.s["coal"] = 5
	t.s["open"].append("mill")
	t.depart("mill")
	eq(str(t.uncouple(TrainFixtures.of(t, "home"))["why"]), "travelling", "nothing is uncoupled on the move")


# ---- T03 ----------------------------------------------------------------------------------
func test_t03_capacity_caps_never_lose_items() -> void:
	var t := TrainFixtures.fresh()
	var farm := t.wagon(TrainFixtures.of(t, "farm"))
	t.s["hold"]["water"] = 12
	_run(t, 3600.0)
	eq(int(farm["tray"]), t.tray_cap(farm), "a farm stops when its tray is full (%d)" % t.tray_cap(farm))
	var made := int(t.s["counts"]["wheat"])
	eq(made, t.tray_cap(farm), "it made no more than the tray holds")
	no(bool(farm["busy"]), "with a full tray it does not start another batch")
	eq(t.amount("water"), 12 - made, "so it took no more water than it used")
	# a hold with little room: collecting takes what fits, the rest stays on the tray
	t.s["hold"]["water"] = t.hold_cap() - 2 - t.amount("wheat") - t.amount("bread")
	var r := t.collect(int(farm["id"]))
	eq(int(r["n"]), 2, "two fit in the hold")
	eq(int(farm["tray"]), t.tray_cap(farm) - 2, "the rest stay on the tray")
	eq(t.hold_room(), 0, "the hold is exactly full")
	r = t.collect(int(farm["id"]))
	eq(str(r["why"]), "hold_full", "collecting into a full hold is refused")
	ok(str(r["text"]).contains("Cargo"), "and says what helps: %s" % str(r["text"]))
	eq(int(farm["tray"]), t.tray_cap(farm) - 2, "nothing was lost")
	# loading water into a full hold is refused too, and the shed keeps it
	var shed := float(t.shed("meadow")["water"])
	t.s["coal"] = t.coal_cap()
	eq(str(t.load_supplies()["why"]), "full", "a full hold and tender load nothing")
	eq(float(t.shed("meadow")["water"]), shed, "the shed keeps its water")


func test_goods_are_conserved_under_random_play() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1010
	var t := TrainFixtures.fresh()
	var now := T0
	t.advance(now)
	for i in 5000:
		now += rng.randf_range(0.0, 20.0)
		t.advance(now)
		var ids := t.wagon_ids()
		match rng.randi_range(0, 9):
			0, 1:
				t.load_supplies()
			2, 3:
				if not ids.is_empty():
					t.collect(int(ids[rng.randi_range(0, ids.size() - 1)]))
			4:
				t.deliver()
			5:
				t.build(str(t.type_ids()[rng.randi_range(0, 3)]))
			6:
				if not ids.is_empty():
					t.move(int(ids[rng.randi_range(0, ids.size() - 1)]), rng.randi_range(0, 1) * 2 - 1)
			7:
				if rng.randf() < 0.3 and not ids.is_empty():
					t.uncouple(int(ids[rng.randi_range(0, ids.size() - 1)]))
				elif not t.siding().is_empty():
					t.recouple(int(t.siding()[0]["id"]))
			8:
				var dest := t.station_ids()[rng.randi_range(0, 2)]
				t.depart(dest)
			9:
				t.collect_all()
		var wrong := TrainFixtures.broken(t)
		if not wrong.is_empty():
			fail("after step %d: %s" % [i, wrong])
			return
		# wheat is never lost: made = in the hold + on trays + delivered + baked into bread (2 each) + taken by a bakery mid-batch
		var g := TrainFixtures.goods(t)
		var used := 2 * int(t.s["counts"]["bread"])
		for w in t.wagons() + t.siding():
			if str(w["type"]) == "bakery" and bool(w["busy"]):
				used += 2
		if int(g.get("wheat", 0)) + used != int(t.s["counts"]["wheat"]):
			fail("after step %d: %d wheat made but %d accounted for" % [i, int(t.s["counts"]["wheat"]), int(g.get("wheat", 0)) + used])
			return
	ok(true, "5000 random actions: never broken, no wheat lost or made from nothing")
	var left := TrainFixtures.play_through(t, now, 6.0 * 3600.0)
	ok(left >= 0.0, "and the reference player finishes from there (%.0f s)" % left)


# ---- T04 ----------------------------------------------------------------------------------
func test_t04_offline_production_is_capped() -> void:
	var t := TrainFixtures.rich()
	t.build("cargo")
	t.build("cargo")
	t.s["hold"]["water"] = 30
	t.advance(T0)
	var out := t.advance(T0 + 12.0 * 3600.0)
	ok(bool(out["capped"]), "twelve hours away is capped")
	near(float(out["counted"]), float(GameData.tuning()["away_cap_hours"]) * 3600.0, 0.001, "to the cap")
	var farm := t.wagon(TrainFixtures.of(t, "farm"))
	ok(int(farm["tray"]) <= t.tray_cap(farm), "and still nothing beyond the tray")
	# the clock set back: nothing lost, nothing gained
	var before := JSON.stringify(t.s["hold"]) + str(farm["tray"])
	t.advance(T0)
	eq(JSON.stringify(t.s["hold"]) + str(farm["tray"]), before, "a clock set back changes nothing")


# ---- T05 ----------------------------------------------------------------------------------
func test_t05_station_delivery_is_idempotent() -> void:
	var t := TrainFixtures.fresh()
	t.s["hold"]["wheat"] = 4
	var r := t.deliver()
	ok(bool(r["ok"]) and not bool(r["complete"]), "four wheat delivered towards the six wanted")
	eq(t.delivered("c1"), {"wheat": 4}, "the contract remembers it")
	eq(t.amount("wheat"), 0, "and they left the hold")
	eq(str(t.deliver()["why"]), "nothing", "delivering with nothing it wants is refused")
	t.s["hold"]["wheat"] = 5
	var coins := t.coins()
	r = t.deliver()
	ok(bool(r["complete"]), "two more complete it")
	eq(t.amount("wheat"), 3, "only the two it still wanted were taken")
	eq(t.coins(), coins + 30, "the reward is paid")
	ok(t.is_open("mill"), "Mill Town opens")
	ok((t.s["liveries"] as Array).has("mint"), "and the Mint livery")
	r = t.deliver()
	eq(str(r["why"]), "done", "delivering again is refused")
	eq(t.coins(), coins + 30, "and pays nothing")
	eq(t.amount("wheat"), 3, "and takes nothing")
	t._complete(t.station("meadow")["contract"])
	eq(t.coins(), coins + 30, "completing it twice in one frame pays once")


# ---- journeys -------------------------------------------------------------------------------
func test_journeys_need_coal_and_arrive_even_while_closed() -> void:
	var t := TrainFixtures.fresh()
	eq(str(t.depart("mill")["why"]), "locked", "Mill Town is closed until the first contract")
	t.s["open"].append("mill")
	t.s["coal"] = 0
	var r := t.depart("mill")
	eq(str(r["why"]), "coal", "no coal, no journey")
	ok(str(r["text"]).contains("Load coal"), "and the text says how to get some")
	t.load_supplies()
	ok(t.amount("coal") >= 1, "the shed gives coal")
	t.advance(T0)
	ok(bool(t.depart("mill")["ok"]), "away to Mill Town")
	ok(t.travelling(), "on the way")
	eq(str(t.load_supplies()["why"]), "travelling", "nothing is loaded between stations")
	eq(str(t.deliver()["why"]), "travelling", "or delivered")
	t.advance(T0 + 3600.0)
	eq(t.at_station(), "mill", "the train has arrived, even an hour later in one step")
	ok((t.s["postcards"] as Array).has("mill"), "and a postcard of Mill Town is kept")
	# a train that spent its coal can always get some more at the shed
	t.s["coal"] = 0
	t.advance(T0 + 3600.0 + 60.0)
	ok(bool(t.load_supplies()["ok"]) and t.amount("coal") >= 1, "the shed always has coal again after a while")


func test_building_costs_coins_once() -> void:
	var t := TrainFixtures.fresh()
	t.s["coins"] = 10
	var r := t.build("farm")
	eq(str(r["why"]), "coins", "a farm for 20 with 10 is refused")
	eq(t.coins(), 10, "nothing was spent")
	t.s["coins"] = 1000
	for i in 10:
		t.build("cargo")
	eq(t.wagons().size(), int(GameData.db()["wagons"]["max_wagons"]), "the train stops growing at its longest")
	ok(t.hold_cap() > 12, "cargo cars add hold space (%d)" % t.hold_cap())


func test_homes_pay_fares_for_bread() -> void:
	var t := TrainFixtures.rich(100)
	t.build("home")
	var home := t.wagon(TrainFixtures.of(t, "home"))
	_run(t, 120.0)
	eq(int(home["tray"]), 0, "no bread, no fares")
	t.s["hold"]["bread"] = 2
	_run(t, 61.0)
	eq(int(home["tray"]), 12, "two loaves eaten, two fares of 6")
	var coins := t.coins()
	t.collect(int(home["id"]))
	eq(t.coins(), coins + 12, "collected into the wallet")


func test_liveries_are_a_choice_once_earned() -> void:
	var t := TrainFixtures.fresh()
	eq(str(t.set_livery("brass")["why"]), "locked", "an unearned livery cannot be chosen")
	t.s["liveries"].append("brass")
	ok(bool(t.set_livery("brass")["ok"]), "an earned one can")
	eq(str(t.s["livery"]), "brass", "and is used")


func test_the_reference_player_finishes_the_game() -> void:
	var t := TrainFixtures.fresh()
	var took := TrainFixtures.play_through(t, T0, 3.0 * 3600.0)
	ok(took >= 0.0, "every contract complete (in %.0f s of game time)" % took)
	ok(took > 300.0, "and it is not over in five minutes")
	eq(TrainFixtures.broken(t), "", "the train is sound at the end")


func test_the_same_time_gives_the_same_train_at_any_step() -> void:
	var results: Array = []
	for step in [1.0 / 60.0, 1.0 / 30.0, 0.5, 7.0, 600.0]:
		var t := TrainFixtures.rich()
		t.build("cargo")
		t.s["hold"]["water"] = 20
		t.s["hold"]["wheat"] = 6
		_run(t, 600.0, float(step))
		results.append([int(t.s["counts"]["wheat"]), int(t.s["counts"]["bread"]), t.amount("water"), t.amount("wheat")])
	for r in results:
		eq(r, results[0], "the same production at every step size")


func test_repair_leaves_a_sound_train_alone() -> void:
	var t := TrainFixtures.fresh()
	TrainFixtures.play_through(t, T0, 400.0)
	var before := JSON.stringify(t.s)
	var wagons: Array = t.s["wagons"]
	t.repair()
	eq(JSON.stringify(t.s), before, "repair changes nothing in a sound train")
	ok(is_same(t.s["wagons"], wagons), "not even the objects")


func test_broken_save_data_is_repaired() -> void:
	var state: Dictionary = (Progress.DEFAULTS["train"] as Dictionary).duplicate(true)
	state["started"] = true
	state["coins"] = -50
	state["wagons"] = [
		{"id": 3, "type": "farm", "tray": 99, "busy": "yes", "progress": 1.0},
		{"id": 3, "type": "bakery", "tray": 1, "busy": false, "progress": 0.0},
		{"id": 9, "type": "rocket"},
		"wagon",
	]
	state["hold"] = {"water": 500, "wheat": -4, "gold": 3}
	state["coal"] = 99
	state["at"] = "nowhere"
	state["open"] = ["pier"]
	state["done"] = ["c1", "c1", "zz"]
	state["contracts"] = {"c2": {"bread": 99, "fish": 2}, "c9": {}}
	state["trip"] = {"from": "meadow", "to": "atlantis", "left": 3.0}
	var t := Train.new(GameData.db(), state)
	eq(t.coins(), 0, "negative coins become zero")
	eq(t.wagons().size(), 2, "the farm and the bakery are kept, the rest dropped")
	ne(int(t.wagons()[0]["id"]), int(t.wagons()[1]["id"]), "ids are made unique")
	eq(int(t.wagons()[0]["tray"]), t.tray_cap(t.wagons()[0]), "the tray is capped")
	eq(t.amount("wheat"), 0, "negative wheat becomes zero")
	ok(t.hold_used() <= t.hold_cap(), "the hold is within its capacity")
	eq(t.amount("coal"), t.coal_cap(), "coal is capped")
	eq(t.s["done"], ["c1"], "only real contracts, once")
	ok(t.is_open("meadow") and t.is_open("mill") and t.is_open("pier"), "Meadow Halt is always open, Mill Town because c1 is done, and the saved Pier")
	eq(t.s["contracts"], {"c2": {"bread": 6}}, "progress is capped at what is wanted, unknown things dropped")
	no(t.travelling(), "a journey to nowhere is cancelled")
	eq(t.at_station(), "meadow", "and the train stands at an open station")
	eq(TrainFixtures.broken(t), "", "the repaired train is sound")
