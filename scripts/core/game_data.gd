class_name GameData
extends RefCounted
## Loads the authored JSON content: tuning, the carriages and items, the
## stations with their contracts, and the liveries.

static var _db: Dictionary = {}


static func load_all() -> void:
	var stations := read_json("res://data/stations.json")
	_db = {
		"tuning": read_json("res://data/tuning.json"),
		"wagons": read_json("res://data/wagons.json"),
		"stations": stations.get("stations", []),
		"liveries": stations.get("liveries", []),
	}


## Everything the rules need, as one dictionary (see Train).
static func db() -> Dictionary:
	if _db.is_empty():
		load_all()
	return _db


static func tuning() -> Dictionary:
	return db()["tuning"]


static func read_json(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("GameData: %s is missing or not a JSON object" % path)
		return {}
	return parsed
