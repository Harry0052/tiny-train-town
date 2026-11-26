class_name Train
extends RefCounted
## The rules of Tiny Train Town: plain data in, plain data out. No nodes, no
## autoloads and no clock of its own - whoever owns a Train tells it what time
## it is (advance) and what the player did (load, collect, deliver, depart,
## build ...).
##
## `s` is the saved train (Save.data["train"]) and is changed in place. Every
## action returns a Dictionary with at least {"ok": bool}; a refused action
## changes nothing and carries "why" (a short code) and "text" (what to tell
## the player). Nothing is ever thrown away: a tray that is full stops its
## wagon, and what does not fit in the hold stays where it was.

const ITEMS: PackedStringArray = ["water", "coal", "wheat", "bread"]
const HOLD_ITEMS: PackedStringArray = ["water", "wheat", "bread"]

var db: Dictionary
var s: Dictionary
## Things that just happened, for whoever draws and plays sounds. Drain it every frame.
var events: Array[Dictionary] = []
## advance() calls so far (watchdogs).
var tick: int = 0

var _types: Dictionary = {}
var _type_ids: PackedStringArray = []
var _stations: Dictionary = {}
var _station_ids: PackedStringArray = []
var _liveries: Dictionary = {}


func _init(p_db: Dictionary, state: Dictionary) -> void:
	db = p_db
	s = state
	for w in db["wagons"]["wagons"]:
		_types[str(w["id"])] = w
		_type_ids.append(str(w["id"]))
	for st in db["stations"]:
		_stations[str(st["id"])] = st
		_station_ids.append(str(st["id"]))
	for l in db["liveries"]:
		_liveries[str(l["id"])] = l
	repair()
	events.clear()


# ---- content -------------------------------------------------------------------------
func tuning() -> Dictionary:
	return db["tuning"]


func type_def(type: String) -> Dictionary:
	return _types.get(type, {})


func type_ids() -> PackedStringArray:
	return _type_ids


func type_name(type: String) -> String:
	return "Engine" if type == "engine" else str(type_def(type).get("name", type))


func station(id: String) -> Dictionary:
	return _stations.get(id, {})


func station_ids() -> PackedStringArray:
	return _station_ids


func station_name(id: String) -> String:
	return str(station(id).get("name", id))


func liveries() -> Array:
	return db["liveries"]


func livery(id: String) -> Dictionary:
	return _liveries.get(id, {})


func item_name(item: String) -> String:
	for i in db["wagons"]["items"]:
		if str(i["id"]) == item:
			return str(i["name"])
	return item


# ---- state ---------------------------------------------------------------------------
func coins() -> int:
	return int(s["coins"])


func wagons() -> Array:
	return s["wagons"]


func siding() -> Array:
	return s["siding"]


func wagon(id: int) -> Dictionary:
	for w in s["wagons"]:
		if int(w["id"]) == id:
			return w
	for w in s["siding"]:
		if int(w["id"]) == id:
			return w
	return {}


func wagon_ids() -> Array:
	var out: Array = []
	for w in s["wagons"]:
		out.append(int(w["id"]))
	return out


func count_of(type: String) -> int:
	var n := 0
	for w in s["wagons"]:
		if str(w["type"]) == type:
			n += 1
	return n


func amount(item: String) -> int:
	if item == "coal":
		return int(s["coal"])
	return int(s["hold"].get(item, 0))


func hold_cap() -> int:
	var cap := int(db["wagons"]["engine"]["hold"])
	for w in s["wagons"]:
		cap += int(type_def(str(w["type"])).get("hold", 0))
	return cap


func hold_used() -> int:
	var n := 0
	for item in HOLD_ITEMS:
		n += amount(item)
	return n


func hold_room() -> int:
	return maxi(0, hold_cap() - hold_used())


func coal_cap() -> int:
	return int(db["wagons"]["engine"]["coal_cap"])


func at_station() -> String:
	return str(s["at"])


func travelling() -> bool:
	return str(s["at"]).is_empty()


func is_open(station_id: String) -> bool:
	return (s["open"] as Array).has(station_id)


func contract_done(cid: String) -> bool:
	return (s["done"] as Array).has(cid)


## How much of a contract has been delivered: {item: n}.
func delivered(cid: String) -> Dictionary:
	return (s["contracts"] as Dictionary).get(cid, {})


func shed(station_id: String) -> Dictionary:
	return (s["sheds"] as Dictionary).get(station_id, {})


# ---- production ------------------------------------------------------------------------
func batch_seconds(w: Dictionary) -> float:
	var def := type_def(str(w["type"]))
	if str(w["type"]) == "farm" and int(s["counts"]["wheat"]) == 0:
		return float(tuning()["first_wheat_seconds"])
	return float(def.get("seconds", 0.0))


func tray_cap(w: Dictionary) -> int:
	var def := type_def(str(w["type"]))
	if str(w["type"]) == "home":
		return int(def["fare"]) * 5
	return int(def.get("tray", 0))


func _inputs(w: Dictionary) -> Dictionary:
	var def := type_def(str(w["type"]))
	if def.has("needs"):
		return def["needs"]
	if def.has("eats"):
		return {str(def["eats"]): 1}
	return {}


func _has_inputs(need: Dictionary) -> bool:
	for item in need:
		if amount(str(item)) < int(need[item]):
			return false
	return true


## What a wagon is doing, in a few words (also why it is not doing anything).
func status(w: Dictionary) -> Dictionary:
	var type := str(w["type"])
	var def := type_def(type)
	if (s["siding"] as Array).has(w):
		return {"state": "siding", "text": "Waiting in the siding"}
	if not def.has("seconds"):
		return {"state": "storage", "text": "Holds %d more in the hold" % int(def.get("hold", 0))}
	if int(w["tray"]) >= tray_cap(w):
		return {"state": "full", "text": "Tray full: tap Collect"}
	if bool(w["busy"]):
		var left := maxf(0.0, batch_seconds(w) - float(w["progress"]))
		var verb := "Eating" if type == "home" else ("Growing" if type == "farm" else "Baking")
		return {"state": "busy", "text": "%s: %d s" % [verb, int(ceil(left))], "progress": float(w["progress"]) / maxf(0.01, batch_seconds(w))}
	var need := _inputs(w)
	var missing: PackedStringArray = []
	for item in need:
		if amount(str(item)) < int(need[item]):
			missing.append("%d %s" % [int(need[item]), item_name(str(item)).to_lower()])
	return {"state": "idle", "text": "Needs %s in the hold" % " and ".join(missing)}


## Tells the train what time it is. Production and journeys move on by the time since the last
## call, but a long absence counts for at most away_cap_hours. A clock set back loses nothing.
func advance(now: float) -> Dictionary:
	tick += 1
	var out := {"raw": 0.0, "counted": 0.0, "capped": false, "made": {}, "arrived": ""}
	var last := float(s["clock"])
	if last <= 0.0 or now <= last:
		s["clock"] = maxf(now, 0.0)
		return out
	var raw := now - last
	var cap := float(tuning()["away_cap_hours"]) * 3600.0
	var dt := minf(raw, cap)
	out["raw"] = raw
	out["counted"] = dt
	out["capped"] = raw > cap
	s["clock"] = now
	# the journey (it ends even while the app is closed)
	if not (s["trip"] as Dictionary).is_empty():
		var trip: Dictionary = s["trip"]
		trip["left"] = maxf(0.0, float(trip["left"]) - dt)
		if float(trip["left"]) <= 0.0:
			_arrive(str(trip["to"]))
			out["arrived"] = str(s["at"])
	# the sheds refill
	for sid in _station_ids:
		var st := station(sid)
		var stock: Dictionary = s["sheds"][sid]
		for item in st["supplies"]:
			var most := float(st["supplies"][item])
			stock[item] = minf(most, float(stock.get(item, 0.0)) + dt / float(st["refill_seconds"]))
	# the wagons work, in train order (each takes from the hold when it starts a batch)
	var made: Dictionary = out["made"]
	for w in s["wagons"]:
		var n := _work(w, dt)
		if n > 0:
			var what := "coins" if str(w["type"]) == "home" else str(type_def(str(w["type"])).get("makes", ""))
			made[what] = int(made.get(what, 0)) + n
	return out


## Runs one wagon for dt seconds. Returns how many things (or coins) it put on its tray.
func _work(w: Dictionary, dt: float) -> int:
	var def := type_def(str(w["type"]))
	if not def.has("seconds"):
		return 0
	var t := dt
	var made := 0
	var guard := 0
	while t > 0.0 and guard < 10000:
		guard += 1
		if not bool(w["busy"]):
			if int(w["tray"]) >= tray_cap(w):
				break
			var need := _inputs(w)
			if not _has_inputs(need):
				break
			for item in need:
				s["hold"][item] = amount(str(item)) - int(need[item])
			w["busy"] = true
			w["progress"] = 0.0
		var length := batch_seconds(w)
		var left := length - float(w["progress"])
		if t < left:
			w["progress"] = float(w["progress"]) + t
			t = 0.0
			break
		t -= left
		w["progress"] = length
		# the batch is done: onto the tray if there is room, else it waits finished (never lost)
		if int(w["tray"]) >= tray_cap(w):
			break
		made += _land(w)
	# a finished batch that was waiting for tray room goes on as soon as there is room
	if bool(w["busy"]) and float(w["progress"]) >= batch_seconds(w) and int(w["tray"]) < tray_cap(w):
		made += _land(w)
	return made


## A finished batch goes onto the tray (there is room: the callers check). Returns what it added.
func _land(w: Dictionary) -> int:
	var gain := int(type_def(str(w["type"]))["fare"]) if str(w["type"]) == "home" else 1
	w["tray"] = mini(tray_cap(w), int(w["tray"]) + gain)
	w["busy"] = false
	w["progress"] = 0.0
	if str(w["type"]) == "farm":
		s["counts"]["wheat"] = int(s["counts"]["wheat"]) + 1
	elif str(w["type"]) == "bakery":
		s["counts"]["bread"] = int(s["counts"]["bread"]) + 1
	events.append({"type": "made", "id": int(w["id"]), "wagon": str(w["type"])})
	return gain


# ---- the player's actions ------------------------------------------------------------------
## Takes what is on a wagon's tray: things into the hold (as many as fit - the rest stay on
## the tray), fares into the wallet.
func collect(id: int) -> Dictionary:
	var w := wagon(id)
	if w.is_empty() or (s["siding"] as Array).has(w):
		return _no("gone", "That wagon is not on the train.")
	var n := int(w["tray"])
	if n <= 0:
		return _no("empty", "Nothing to collect yet. %s." % str(status(w)["text"]))
	if str(w["type"]) == "home":
		w["tray"] = 0
		s["coins"] = coins() + n
		s["counts"]["fares"] = int(s["counts"]["fares"]) + n
		events.append({"type": "collect", "id": id, "item": "coins", "n": n})
		_after_tray(w)
		return {"ok": true, "n": n, "item": "coins"}
	var item := str(type_def(str(w["type"]))["makes"])
	var take := mini(n, hold_room())
	if take <= 0:
		return _no("hold_full", "The hold is full (%d of %d). Deliver, or add a Cargo Car." % [hold_used(), hold_cap()])
	w["tray"] = n - take
	s["hold"][item] = amount(item) + take
	s["counts"]["collected"] = int(s["counts"]["collected"]) + take
	events.append({"type": "collect", "id": id, "item": item, "n": take, "left": n - take})
	_after_tray(w)
	return {"ok": true, "n": take, "item": item, "left": n - take}


## Room on a tray again: a finished batch that was waiting goes on it at once.
func _after_tray(w: Dictionary) -> void:
	if bool(w["busy"]) and float(w["progress"]) >= batch_seconds(w) and int(w["tray"]) < tray_cap(w):
		_land(w)


## Every tray at once (the Collect all button).
func collect_all() -> Dictionary:
	var total := 0
	var any := false
	var last_refusal := {}
	for w in s["wagons"]:
		if int(w["tray"]) <= 0:
			continue
		var r := collect(int(w["id"]))
		if bool(r["ok"]):
			any = true
			total += int(r["n"])
		else:
			last_refusal = r
	if not any:
		return last_refusal if not last_refusal.is_empty() else _no("empty", "Nothing to collect yet.")
	return {"ok": true, "n": total}


## Loads what the station's shed has and the train has room for: coal into the engine's tender,
## water into the hold. What does not fit stays in the shed.
func load_supplies() -> Dictionary:
	var sid := at_station()
	if sid.is_empty():
		return _no("travelling", "The train is between stations.")
	var stock: Dictionary = s["sheds"][sid]
	var got := {}
	var coal := mini(int(floor(float(stock.get("coal", 0.0)) + 0.0001)), coal_cap() - int(s["coal"]))
	if coal > 0:
		stock["coal"] = float(stock["coal"]) - float(coal)
		s["coal"] = int(s["coal"]) + coal
		got["coal"] = coal
	for item in ["water"]:
		var have := int(floor(float(stock.get(item, 0.0)) + 0.0001))
		var n := mini(have, hold_room())
		if n > 0:
			stock[item] = float(stock[item]) - float(n)
			s["hold"][item] = amount(item) + n
			got[item] = n
	if got.is_empty():
		if hold_room() <= 0 and int(s["coal"]) >= coal_cap():
			return _no("full", "The hold and the tender are full.")
		if hold_room() <= 0 and int(floor(float(stock.get("water", 0.0)))) > 0:
			return _no("hold_full", "The hold is full (%d of %d). There is no room for water." % [hold_used(), hold_cap()])
		return _no("empty", "The shed is empty. It refills over time.")
	events.append({"type": "load", "got": got})
	return {"ok": true, "got": got}


## Delivers what the hold has towards this station's contract. Delivering again after it is
## complete does nothing (T05); a partial delivery is kept for next time.
func deliver() -> Dictionary:
	var sid := at_station()
	if sid.is_empty():
		return _no("travelling", "The train is between stations.")
	var c: Dictionary = station(sid)["contract"]
	var cid := str(c["id"])
	if contract_done(cid):
		return _no("done", "This contract is already complete.")
	var have: Dictionary = (s["contracts"] as Dictionary).get(cid, {})
	var moved := {}
	for item in c["wants"]:
		var want := int(c["wants"][item]) - int(have.get(item, 0))
		var n := mini(want, amount(str(item)))
		if n > 0:
			s["hold"][item] = amount(str(item)) - n
			have[item] = int(have.get(item, 0)) + n
			moved[item] = n
	if moved.is_empty():
		var wants: PackedStringArray = []
		for item in c["wants"]:
			var left := int(c["wants"][item]) - int(have.get(item, 0))
			if left > 0:
				wants.append("%d %s" % [left, item_name(str(item)).to_lower()])
		return _no("nothing", "The contract still wants %s. None of it is in the hold." % " and ".join(wants))
	s["contracts"][cid] = have
	s["counts"]["delivered"] = int(s["counts"]["delivered"]) + 1
	events.append({"type": "deliver", "contract": cid, "moved": moved})
	var complete := true
	for item in c["wants"]:
		complete = complete and int(have.get(item, 0)) >= int(c["wants"][item])
	if complete:
		_complete(c)
	return {"ok": true, "moved": moved, "complete": complete}


func _complete(c: Dictionary) -> void:
	var cid := str(c["id"])
	if contract_done(cid):
		return
	(s["done"] as Array).append(cid)
	s["coins"] = coins() + int(c["coins"])
	var opened := ""
	if not str(c.get("opens", "")).is_empty() and not is_open(str(c["opens"])):
		(s["open"] as Array).append(str(c["opens"]))
		opened = str(c["opens"])
	if not str(c.get("livery", "")).is_empty() and not (s["liveries"] as Array).has(str(c["livery"])):
		(s["liveries"] as Array).append(str(c["livery"]))
	events.append({"type": "contract", "contract": cid, "title": str(c["title"]), "coins": int(c["coins"]), "opened": opened, "livery": str(c.get("livery", ""))})


## Where the train can go from here, with what it costs: [{station, coal, seconds, ok, why}].
func destinations() -> Array:
	var out: Array = []
	var here := at_station()
	for sid in _station_ids:
		if sid == here:
			continue
		var d := depart_check(sid)
		out.append({"station": sid, "coal": journey_coal(sid), "seconds": journey_seconds(sid), "ok": bool(d["ok"]), "why": str(d.get("text", ""))})
	return out


func _distance(a: String, b: String) -> int:
	return absi(int(station(a).get("km", 0)) - int(station(b).get("km", 0)))


func journey_coal(to: String) -> int:
	return int(tuning()["coal_per_journey"]) * maxi(1, _distance(at_station(), to))


func journey_seconds(to: String) -> float:
	return float(tuning()["journey_seconds"]) * float(maxi(1, _distance(at_station(), to)))


func depart_check(to: String) -> Dictionary:
	if travelling():
		return _no("travelling", "The train is already on its way.")
	if station(to).is_empty() or to == at_station():
		return _no("nowhere", "Pick another station.")
	if not is_open(to):
		return _no("locked", "%s opens when %s's contract is complete." % [station_name(to), _opener_name(to)])
	var coal := journey_coal(to)
	if int(s["coal"]) < coal:
		return _no("coal", "The engine needs %d coal for that journey and has %d. Load coal from the shed." % [coal, int(s["coal"])])
	return {"ok": true, "why": "", "text": ""}


func _opener_name(to: String) -> String:
	for sid in _station_ids:
		if str(station(sid)["contract"].get("opens", "")) == to:
			return station_name(sid)
	return "another station"


func depart(to: String) -> Dictionary:
	var check := depart_check(to)
	if not bool(check["ok"]):
		return check
	var coal := journey_coal(to)
	var seconds := journey_seconds(to)
	s["coal"] = int(s["coal"]) - coal
	var from := at_station()
	s["trip"] = {"from": from, "to": to, "length": seconds, "left": seconds}
	s["at"] = ""
	s["counts"]["journeys"] = int(s["counts"]["journeys"]) + 1
	events.append({"type": "depart", "from": from, "to": to, "seconds": seconds})
	return {"ok": true, "seconds": seconds}


func _arrive(to: String) -> void:
	s["at"] = to
	s["trip"] = {}
	var first := not (s["postcards"] as Array).has(to)
	if first:
		(s["postcards"] as Array).append(to)
	events.append({"type": "arrive", "station": to, "first": first})


## How far the current journey has come (0..1), or -1 when standing at a station.
func journey_progress() -> float:
	var trip: Dictionary = s["trip"]
	if trip.is_empty():
		return -1.0
	return clampf(1.0 - float(trip["left"]) / maxf(0.01, float(trip["length"])), 0.0, 1.0)


# ---- the train itself ------------------------------------------------------------------------
func build_check(type: String) -> Dictionary:
	var def := type_def(type)
	if def.is_empty():
		return _no("unknown", "There is no such carriage.")
	if (s["wagons"] as Array).size() >= int(db["wagons"]["max_wagons"]):
		return _no("long", "The train is as long as the engine can pull (%d carriages)." % int(db["wagons"]["max_wagons"]))
	if coins() < int(def["cost"]):
		return _no("coins", "A %s costs %d coins. You have %d." % [str(def["name"]), int(def["cost"]), coins()])
	return {"ok": true, "why": "", "text": "", "cost": int(def["cost"])}


## Couples a new carriage at the end of the train.
func build(type: String) -> Dictionary:
	var check := build_check(type)
	if not bool(check["ok"]):
		return check
	s["coins"] = coins() - int(check["cost"])
	var id := int(s["next_id"])
	s["next_id"] = id + 1
	(s["wagons"] as Array).append({"id": id, "type": type, "tray": 0, "busy": false, "progress": 0.0})
	s["counts"]["built"] = int(s["counts"]["built"]) + 1
	events.append({"type": "coupled", "id": id, "wagon": type, "cost": int(check["cost"])})
	return {"ok": true, "id": id}


## Moves a carriage one place towards the engine (-1) or the back (+1). Ids never change (T02).
func move(id: int, dir: int) -> Dictionary:
	var list: Array = s["wagons"]
	var at := -1
	for i in list.size():
		if int(list[i]["id"]) == id:
			at = i
	if at < 0:
		return _no("gone", "That carriage is not on the train.")
	var to := at + signi(dir)
	if to < 0 or to >= list.size():
		return _no("end", "It is already at that end of the train.")
	var w: Dictionary = list[at]
	list[at] = list[to]
	list[to] = w
	events.append({"type": "moved", "id": id})
	return {"ok": true}


## Uncouples a carriage into the siding (only at a station). It keeps its id, its tray and its
## half-made batch, and does nothing until it is coupled again (T02).
func uncouple(id: int) -> Dictionary:
	if travelling():
		return _no("travelling", "Carriages can only be uncoupled at a station.")
	var w := {}
	for x in s["wagons"]:
		if int(x["id"]) == id:
			w = x
	if w.is_empty():
		return _no("gone", "That carriage is not on the train.")
	var cap_after := hold_cap() - int(type_def(str(w["type"])).get("hold", 0))
	if hold_used() > cap_after:
		return _no("hold", "The hold would overflow without this Cargo Car. Deliver or use some of the load first.")
	(s["wagons"] as Array).erase(w)
	(s["siding"] as Array).append(w)
	events.append({"type": "uncoupled", "id": id})
	return {"ok": true}


func recouple(id: int) -> Dictionary:
	if travelling():
		return _no("travelling", "Carriages can only be coupled at a station.")
	var w := {}
	for x in s["siding"]:
		if int(x["id"]) == id:
			w = x
	if w.is_empty():
		return _no("gone", "That carriage is not in the siding.")
	if (s["wagons"] as Array).size() >= int(db["wagons"]["max_wagons"]):
		return _no("long", "The train is as long as the engine can pull.")
	(s["siding"] as Array).erase(w)
	(s["wagons"] as Array).append(w)
	events.append({"type": "coupled", "id": id, "wagon": str(w["type"]), "cost": 0})
	return {"ok": true}


func set_livery(id: String) -> Dictionary:
	if not (s["liveries"] as Array).has(id):
		return _no("locked", "That livery is not yours yet.")
	s["livery"] = id
	events.append({"type": "livery", "id": id})
	return {"ok": true}


# ---- the goal line ------------------------------------------------------------------------------
func complete() -> bool:
	for sid in _station_ids:
		if not contract_done(str(station(sid)["contract"]["id"])):
			return false
	return true


## The one thing to do next, in a few words.
func goal() -> String:
	if travelling():
		return "On the way to %s" % station_name(str(s["trip"]["to"]))
	var sid := at_station()
	var c: Dictionary = station(sid)["contract"]
	if int(s["counts"]["collected"]) == 0 and amount("water") == 0 and int(s["counts"]["wheat"]) == 0:
		return "Tap Load to take water from the shed"
	if int(s["counts"]["collected"]) == 0:
		return "Tap the Farm Car to collect the wheat"
	if not contract_done(str(c["id"])):
		var have := delivered(str(c["id"]))
		var parts: PackedStringArray = []
		for item in c["wants"]:
			parts.append("%d/%d %s" % [int(have.get(item, 0)), int(c["wants"][item]), item_name(str(item)).to_lower()])
		return "%s: %s" % [str(c["title"]), ", ".join(parts)]
	for other in _station_ids:
		var oc: Dictionary = station(other)["contract"]
		if is_open(other) and not contract_done(str(oc["id"])):
			return "Travel to %s" % station_name(other)
	return "Every contract is complete. Enjoy the ride!"


# ---- repair ------------------------------------------------------------------------------------
## Makes a loaded train valid, in place. A valid train is left exactly as it was. A fresh one
## gets its starting wagons, coins and coal.
func repair() -> void:
	var t := tuning()
	var fresh := not (typeof(s.get("started")) == TYPE_BOOL and bool(s["started"]))
	s["started"] = true
	s["clock"] = maxf(0.0, _num(s.get("clock"), 0.0))
	s["coins"] = int(t["start_coins"]) if fresh else maxi(0, int(_num(s.get("coins"), 0.0)))
	s["next_id"] = maxi(1, int(_num(s.get("next_id"), 1.0)))
	var counts: Dictionary = s["counts"] if typeof(s.get("counts")) == TYPE_DICTIONARY else {}
	var keys := ["wheat", "bread", "collected", "delivered", "fares", "journeys", "built"]
	for k in keys:
		var v := maxi(0, int(_num(counts.get(k), 0.0)))
		if typeof(counts.get(k)) != TYPE_INT or int(counts[k]) != v:
			counts[k] = v
	for k in counts.keys():
		if not keys.has(k):
			counts.erase(k)
	s["counts"] = counts

	# wagons: known types, unique ids; a fresh train gets the starting ones
	var list: Array = s["wagons"] if typeof(s.get("wagons")) == TYPE_ARRAY else []
	var side: Array = s["siding"] if typeof(s.get("siding")) == TYPE_ARRAY else []
	if fresh and list.is_empty():
		for type in db["wagons"]["start"]:
			list.append({"id": int(s["next_id"]), "type": str(type), "tray": 0, "busy": false, "progress": 0.0})
			s["next_id"] = int(s["next_id"]) + 1
	var ids := {}
	for group in [list, side]:
		for w in (group as Array).duplicate():
			var keep := typeof(w) == TYPE_DICTIONARY and _types.has(str(w.get("type", "")))
			if keep:
				var id := int(_num(w.get("id"), 0.0))
				if id <= 0 or ids.has(id):
					id = int(s["next_id"])
					s["next_id"] = id + 1
				if typeof(w.get("id")) != TYPE_INT or int(w["id"]) != id:
					w["id"] = id
				ids[id] = true
				s["next_id"] = maxi(int(s["next_id"]), id + 1)
				var tray := clampi(int(_num(w.get("tray"), 0.0)), 0, maxi(0, tray_cap(w)))
				if typeof(w.get("tray")) != TYPE_INT or int(w["tray"]) != tray:
					w["tray"] = tray
				var busy := typeof(w.get("busy")) == TYPE_BOOL and bool(w["busy"]) and type_def(str(w["type"])).has("seconds")
				if typeof(w.get("busy")) != TYPE_BOOL or bool(w["busy"]) != busy:
					w["busy"] = busy
				var prog := clampf(_num(w.get("progress"), 0.0), 0.0, 3600.0) if busy else 0.0
				if typeof(w.get("progress")) != TYPE_FLOAT or float(w["progress"]) != prog:
					w["progress"] = prog
				for k in (w as Dictionary).keys():
					if not ["id", "type", "tray", "busy", "progress"].has(k):
						w.erase(k)
			if not keep:
				(group as Array).erase(w)
	while list.size() > int(db["wagons"]["max_wagons"]):
		side.append(list.pop_back())
	s["wagons"] = list
	s["siding"] = side

	# the hold: never more than fits (extra goes... nowhere it could be lost: it is trimmed only in a broken save)
	var hold: Dictionary = s["hold"] if typeof(s.get("hold")) == TYPE_DICTIONARY else {}
	for item in HOLD_ITEMS:
		var v := int(t["start_hold"].get(item, 0)) if fresh else maxi(0, int(_num(hold.get(item), 0.0)))
		if typeof(hold.get(item)) != TYPE_INT or int(hold[item]) != v:
			hold[item] = v
	for k in hold.keys():
		if not HOLD_ITEMS.has(k):
			hold.erase(k)
	s["hold"] = hold
	var over := hold_used() - hold_cap()
	for item in ["water", "wheat", "bread"]:
		if over <= 0:
			break
		var cut := mini(over, int(hold[item]))
		hold[item] = int(hold[item]) - cut
		over -= cut
	s["coal"] = clampi(int(t["start_hold"].get("coal", 0)) if fresh else int(_num(s.get("coal"), 0.0)), 0, coal_cap())

	# stations: the first is always open; completed contracts keep what they opened
	s["done"] = _clean_list(s.get("done"), _contract_ids())
	var open: Array = _clean_list(s.get("open"), _station_ids)
	if not open.has(_station_ids[0]):
		open.insert(0, _station_ids[0])
	var livs: Array = _clean_list(s.get("liveries"), PackedStringArray(_liveries.keys()))
	if not livs.has("linen"):
		livs.insert(0, "linen")
	for sid in _station_ids:
		var c: Dictionary = station(sid)["contract"]
		if (s["done"] as Array).has(str(c["id"])):
			if not str(c.get("opens", "")).is_empty() and not open.has(str(c["opens"])):
				open.append(str(c["opens"]))
			if not str(c.get("livery", "")).is_empty() and not livs.has(str(c["livery"])):
				livs.append(str(c["livery"]))
	s["open"] = open
	s["liveries"] = livs
	if typeof(s.get("livery")) != TYPE_STRING or not livs.has(str(s["livery"])):
		s["livery"] = "linen"
	s["postcards"] = _clean_list(s.get("postcards"), _station_ids)

	# contracts in progress: only real items, never more than wanted
	var contracts: Dictionary = s["contracts"] if typeof(s.get("contracts")) == TYPE_DICTIONARY else {}
	for cid in contracts.keys():
		var c := _contract(str(cid))
		if c.is_empty() or typeof(contracts[cid]) != TYPE_DICTIONARY:
			contracts.erase(cid)
			continue
		var have: Dictionary = contracts[cid]
		for item in have.keys():
			if not (c["wants"] as Dictionary).has(item):
				have.erase(item)
				continue
			var v := clampi(int(_num(have[item], 0.0)), 0, int(c["wants"][item]))
			if typeof(have[item]) != TYPE_INT or int(have[item]) != v:
				have[item] = v
	s["contracts"] = contracts

	# where the train is: at an open station, or on a journey to one
	var trip: Dictionary = s["trip"] if typeof(s.get("trip")) == TYPE_DICTIONARY else {}
	if not trip.is_empty():
		var ok := is_open(str(trip.get("to", ""))) and _stations.has(str(trip.get("from", "")))
		if ok:
			var length := clampf(_num(trip.get("length"), 0.0), 1.0, 3600.0)
			var left := clampf(_num(trip.get("left"), 0.0), 0.0, length)
			if typeof(trip.get("length")) != TYPE_FLOAT or float(trip["length"]) != length:
				trip["length"] = length
			if typeof(trip.get("left")) != TYPE_FLOAT or float(trip["left"]) != left:
				trip["left"] = left
			for k in trip.keys():
				if not ["from", "to", "length", "left"].has(k):
					trip.erase(k)
		else:
			trip.clear()
	s["trip"] = trip
	if trip.is_empty():
		var at := str(s.get("at", "")) if typeof(s.get("at")) == TYPE_STRING else ""
		if not is_open(at):
			at = _station_ids[0]
		s["at"] = at
	else:
		s["at"] = ""
	if fresh and not (s["postcards"] as Array).has(str(s["at"])):
		(s["postcards"] as Array).append(str(s["at"]))

	# the sheds
	var sheds: Dictionary = s["sheds"] if typeof(s.get("sheds")) == TYPE_DICTIONARY else {}
	for k in sheds.keys():
		if not _stations.has(str(k)) or typeof(sheds[k]) != TYPE_DICTIONARY:
			sheds.erase(k)
	for sid in _station_ids:
		var most: Dictionary = station(sid)["supplies"]
		if not sheds.has(sid):
			sheds[sid] = {}
		var stock: Dictionary = sheds[sid]
		for item in most:
			var v := clampf(float(most[item]) if fresh or not stock.has(item) else _num(stock[item], 0.0), 0.0, float(most[item]))
			if typeof(stock.get(item)) != TYPE_FLOAT or float(stock[item]) != v:
				stock[item] = v
		for k in stock.keys():
			if not most.has(k):
				stock.erase(k)
	s["sheds"] = sheds
	for k in s.keys():
		if not ["started", "clock", "coins", "next_id", "counts", "wagons", "siding", "hold", "coal", "done", "open", "liveries", "livery", "postcards", "contracts", "trip", "at", "sheds"].has(k):
			s.erase(k)


func _contract_ids() -> PackedStringArray:
	var out: PackedStringArray = []
	for sid in _station_ids:
		out.append(str(station(sid)["contract"]["id"]))
	return out


func _contract(cid: String) -> Dictionary:
	for sid in _station_ids:
		if str(station(sid)["contract"]["id"]) == cid:
			return station(sid)["contract"]
	return {}


static func _clean_list(v: Variant, known: PackedStringArray) -> Array:
	var out: Array = v if typeof(v) == TYPE_ARRAY else []
	var seen := {}
	for item in out.duplicate():
		var id := str(item)
		if typeof(item) != TYPE_STRING or not known.has(id) or seen.has(id):
			out.erase(item)
		else:
			seen[id] = true
	return out


static func _num(v: Variant, fallback: float) -> float:
	if typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT:
		var f := float(v)
		return f if is_finite(f) else fallback
	return fallback


func _no(why: String, text: String) -> Dictionary:
	return {"ok": false, "why": why, "text": text}
