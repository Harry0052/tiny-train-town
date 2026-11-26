class_name Glyph
extends Control
## A small drawn picture for a container: a carriage, the engine, an item.
##   Glyph.new("wagon", 60.0, {"type": "farm"})   Glyph.new("engine", 60.0)   Glyph.new("item", 24.0, {"id": "wheat"})

var kind: String = "item"
var args: Dictionary = {}


func _init(p_kind: String = "item", p_size: float = 48.0, p_args: Dictionary = {}) -> void:
	kind = p_kind
	args = p_args
	custom_minimum_size = Vector2(p_size, p_size)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var s := minf(size.x, size.y)
	var c := size * 0.5
	var liv := {"body": "F6EAD7", "trim": "3B5166"}
	match kind:
		"wagon":
			var r := Rect2(c.x - s * 0.46, c.y - s * 0.34, s * 0.92, s * 0.55)
			TrainArt.body(self, r, liv, 0.0)
			TrainArt.interior(self, r, str(args.get("type", "farm")), 0.0, {"calm": true, "working": true, "progress": 0.8, "tray": 2, "residents": 2})
		"engine":
			TrainArt.engine(self, Rect2(c.x - s * 0.44, c.y - s * 0.34, s * 0.88, s * 0.55), liv, 0.0, 0.0, false, true)
		"item":
			TrainArt.item(self, c, s * 0.42, str(args.get("id", "wheat")))
