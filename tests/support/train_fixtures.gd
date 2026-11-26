class_name TrainFixtures
extends RefCounted
## Shared set-ups for the train tests.

const T0 := 1900000000.0


static func fresh() -> Train:
	return Train.new(GameData.db(), (Progress.DEFAULTS["train"] as Dictionary).duplicate(true))


static func rich(coins: int = 1000) -> Train:
	var t := fresh()
	t.s["coins"] = coins
	return t


static func of(t: Train, type: String) -> int:
	for w in t.wagons():
		if str(w["type"]) == type:
			return int(w["id"])
	return 0


## What is wrong with a train, or "" when it is sound.
static func broken(t: Train) -> String:
	if t.coins() < 0:
		return "negative coins"
	if t.hold_used() > t.hold_cap():
		return "hold over capacity (%d of %d)" % [t.hold_used(), t.hold_cap()]
	for item in Train.HOLD_ITEMS:
		if t.amount(item) < 0:
			return "negative %s" % item
	if t.amount("coal") < 0 or t.amount("coal") > t.coal_cap():
		return "coal out of range"
	var ids := {}
	for w in t.wagons() + t.siding():
		if ids.has(int(w["id"])):
			return "wagon id %d twice" % int(w["id"])
		ids[int(w["id"])] = true
		if int(w["tray"]) < 0 or int(w["tray"]) > t.tray_cap(w):
			return "tray out of range on %d" % int(w["id"])
	if t.travelling() == (t.s["trip"] as Dictionary).is_empty():
		return "neither at a station nor on a journey"
	return ""


## Everything the train holds, counted: hold + trays + delivered (things are never lost).
static func goods(t: Train) -> Dictionary:
	var out := {"wheat": t.amount("wheat"), "bread": t.amount("bread")}
	for w in t.wagons() + t.siding():
		var def := t.type_def(str(w["type"]))
		if def.has("makes"):
			out[str(def["makes"])] = int(out.get(str(def["makes"]), 0)) + int(w["tray"])
	for cid in t.s["contracts"]:
		for item in t.s["contracts"][cid]:
			out[str(item)] = int(out.get(str(item), 0)) + int(t.s["contracts"][cid][item])
	return out


## Lets the reference player play until every contract is done or `limit` seconds pass.
static func play_through(t: Train, start: float, limit: float = 7200.0, step: float = 2.0) -> float:
	var now := start
	t.advance(now)
	while now - start < limit:
		var guard := 0
		while TrainPilot.act(t) and guard < 40:
			guard += 1
		if t.complete():
			return now - start
		now += step
		t.advance(now)
	return -1.0
