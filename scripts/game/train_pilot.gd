class_name TrainPilot
extends RefCounted
## The reference player: a plain, sensible way to play, used by the tests (can
## the whole game be finished from here?), the balance report and autoplay. It
## only does what a player could, through the same Train actions, and waits
## when there is nothing useful to do.

static func next_action(t: Train) -> Dictionary:
	if t.travelling():
		return {"do": "wait"}
	var here := t.at_station()
	# 1. trays: collect what is worth collecting (when there is room)
	for w in t.wagons():
		var n := int(w["tray"])
		if n <= 0:
			continue
		if str(w["type"]) == "home" or (t.hold_room() > 0 and (n >= 3 or n >= t.tray_cap(w))):
			return {"do": "collect", "id": int(w["id"])}
	# 2. deliver towards this station's contract when the hold has anything it wants
	var c: Dictionary = t.station(here)["contract"]
	if not t.contract_done(str(c["id"])):
		var have := t.delivered(str(c["id"]))
		for item in c["wants"]:
			if t.amount(str(item)) > 0 and int(have.get(item, 0)) < int(c["wants"][item]):
				return {"do": "deliver"}
	# 3. supplies: coal for the next journey, water for the farms
	var sh := t.shed(here)
	if (t.amount("coal") < t.coal_cap() and float(sh.get("coal", 0.0)) >= 1.0) or (t.amount("water") < 4 and float(sh.get("water", 0.0)) >= 1.0 and t.hold_room() > 0):
		return {"do": "load"}
	# 4. grow the train: a home first (fares), then more farms and bakeries, a cargo car when the hold is tight
	var plan := ["home", "farm", "cargo", "bakery", "home", "farm"]
	var wanted := {}
	for type in plan:
		wanted[type] = int(wanted.get(type, 0)) + 1
		if t.count_of(str(type)) < int(wanted[type]) + (1 if str(type) in ["farm", "bakery"] else 0):
			var check := t.build_check(str(type))
			if bool(check["ok"]) and t.coins() >= int(check["cost"]) + 5:
				return {"do": "build", "type": str(type)}
			break
	# 5. travel: on to an open station whose contract is not done, once this one is done
	if t.contract_done(str(c["id"])):
		for sid in t.station_ids():
			var oc: Dictionary = t.station(sid)["contract"]
			if sid != here and t.is_open(sid) and not t.contract_done(str(oc["id"])):
				if bool(t.depart_check(sid)["ok"]):
					return {"do": "depart", "to": sid}
	return {"do": "wait"}


static func perform(t: Train, action: Dictionary) -> Dictionary:
	match str(action.get("do", "wait")):
		"collect":
			return t.collect(int(action["id"]))
		"deliver":
			return t.deliver()
		"load":
			return t.load_supplies()
		"build":
			return t.build(str(action["type"]))
		"depart":
			return t.depart(str(action["to"]))
	return {"ok": false, "why": "wait"}


static func act(t: Train) -> bool:
	var a := next_action(t)
	if str(a["do"]) == "wait":
		return false
	return bool(perform(t, a).get("ok", false))
