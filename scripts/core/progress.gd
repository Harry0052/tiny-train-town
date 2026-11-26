class_name Progress
extends RefCounted
## SaveV1: what Tiny Train Town keeps between sessions. The train itself
## (wagons and their ids, the hold, coal, coins, where it is, contracts,
## liveries) is one dictionary owned by the rules in Train; this file gives it
## its defaults and repairs a loaded save before anything reads it.

const SAVE_VERSION := 1

const DEFAULTS := {
	"settings": {},
	"train": {
		"started": false,
		"clock": 0.0,
		"coins": 0,
		"next_id": 1,
		"counts": {"wheat": 0, "bread": 0, "collected": 0, "delivered": 0, "fares": 0, "journeys": 0, "built": 0},
		"wagons": [],
		"siding": [],
		"hold": {"water": 0, "wheat": 0, "bread": 0},
		"coal": 0,
		"done": [],
		"open": [],
		"liveries": [],
		"livery": "linen",
		"postcards": [],
		"contracts": {},
		"trip": {},
		"at": "",
		"sheds": {},
	},
}


## Repairs a loaded save in place (see Train.repair). A fresh save gets its starting train here.
static func sanitize(d: Dictionary) -> void:
	if typeof(d.get("train")) != TYPE_DICTIONARY:
		d["train"] = (DEFAULTS["train"] as Dictionary).duplicate(true)
	Train.new(GameData.db(), d["train"])
	if typeof(d.get("unlocked_content_ids")) == TYPE_ARRAY:
		for id in (d["train"]["open"] as Array) + (d["train"]["liveries"] as Array):
			if not (d["unlocked_content_ids"] as Array).has(id):
				(d["unlocked_content_ids"] as Array).append(id)
	if typeof(d.get("completed_level_ids")) == TYPE_ARRAY:
		for id in d["train"]["done"]:
			if not (d["completed_level_ids"] as Array).has(id):
				(d["completed_level_ids"] as Array).append(id)


static func train(d: Dictionary) -> Train:
	return Train.new(GameData.db(), d["train"])


static func has_played(d: Dictionary) -> bool:
	return int(d["train"]["counts"]["collected"]) > 0 or bool(d.get("tutorial_complete", false))
