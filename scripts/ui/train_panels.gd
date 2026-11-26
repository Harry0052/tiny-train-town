class_name TrainPanels
extends RefCounted
## The contract board, the hold (inventory) and the station map, as dialogs.


static func contract(t: Train) -> KitModal:
	var here := t.at_station()
	var sid := here if not here.is_empty() else str(t.s["trip"].get("to", t.station_ids()[0]))
	var st := t.station(sid)
	var c: Dictionary = st["contract"]
	var cid := str(c["id"])
	var m := KitModal.new("Contract board", true, 380.0)
	m.name = "ContractModal"
	var head := UI.label("%s: %s" % [str(st["name"]), str(c["title"])], 18, Pal.INK, true, HORIZONTAL_ALIGNMENT_LEFT)
	head.name = "ContractTitle"
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	m.add(head)
	var have := t.delivered(cid)
	for item in c["wants"]:
		var row := UI.hbox(8)
		row.name = "Want%s" % str(item).to_pascal_case()
		row.add_child(Glyph.new("item", 28.0, {"id": str(item)}))
		var l := UI.label(t.item_name(str(item)), 16, Pal.INK, true, HORIZONTAL_ALIGNMENT_LEFT)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var v := UI.label("%d of %d" % [int(have.get(item, 0)), int(c["wants"][item])], 16, Pal.MINT_DEEP if int(have.get(item, 0)) >= int(c["wants"][item]) else Pal.INK_SOFT, true, HORIZONTAL_ALIGNMENT_RIGHT)
		v.name = "Want%sValue" % str(item).to_pascal_case()
		row.add_child(v)
		row.add_child(UI.spacer(false, Vector2(8, 0)))
		m.add(row)
	var reward := "Reward: %d coins" % int(c["coins"])
	if not str(c.get("opens", "")).is_empty():
		reward += ", the line opens to %s" % t.station_name(str(c["opens"]))
	if not str(c.get("livery", "")).is_empty():
		reward += ", %s paint" % str(t.livery(str(c["livery"])).get("name", ""))
	var rl := UI.label(reward + ".", 14, Pal.INK_SOFT, false, HORIZONTAL_ALIGNMENT_LEFT)
	rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	m.add(rl)
	if t.contract_done(cid):
		var done := UI.label("Complete. Thank you!", 16, Pal.MINT_DEEP, true, HORIZONTAL_ALIGNMENT_LEFT)
		done.name = "ContractDone"
		m.add(done)
	elif here.is_empty():
		var later := UI.label("Deliver when the train arrives at %s." % t.station_name(sid), 14, Pal.INK_SOFT, true, HORIZONTAL_ALIGNMENT_LEFT)
		later.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		m.add(later)
	else:
		var help := UI.label("Deliver hands over whatever the hold has towards it. A part delivery is kept for next time.", 13, Pal.INK_SOFT, false, HORIZONTAL_ALIGNMENT_LEFT)
		help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		m.add(help)
		m.add_button("Hand it over", "primary", "hand_over", Callable(), "flag")
	m.add_button("Close", "secondary", "close")
	return m


static func hold(t: Train) -> KitModal:
	var m := KitModal.new("The hold", true, 360.0)
	m.name = "HoldModal"
	var cap := UI.label("%d of %d places used" % [t.hold_used(), t.hold_cap()], 17, Pal.INK, true, HORIZONTAL_ALIGNMENT_LEFT)
	cap.name = "HoldUsed"
	m.add(cap)
	for item in Train.ITEMS:
		var row := UI.hbox(8)
		row.add_child(Glyph.new("item", 28.0, {"id": item}))
		var l := UI.label(t.item_name(item) + (" (in the engine's tender)" if item == "coal" else ""), 15, Pal.INK, false, HORIZONTAL_ALIGNMENT_LEFT)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(l)
		var v := UI.label(("%d / %d" % [t.amount(item), t.coal_cap()]) if item == "coal" else str(t.amount(item)), 16, Pal.INK, true, HORIZONTAL_ALIGNMENT_RIGHT)
		v.name = "Hold%sValue" % item.to_pascal_case()
		row.add_child(v)
		row.add_child(UI.spacer(false, Vector2(8, 0)))
		m.add(row)
	var help := UI.label("Cargo Cars add room. When the hold is full, carriages keep what they make on their trays: nothing is ever thrown away.", 13, Pal.INK_SOFT, false, HORIZONTAL_ALIGNMENT_LEFT)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	m.add(help)
	m.add_button("Close", "primary", "close")
	return m


static func travel(t: Train) -> KitModal:
	var m := KitModal.new("Where to?", true, 380.0)
	m.name = "TravelModal"
	m.add(UI.label("From %s. Coal in the tender: %d." % [t.station_name(t.at_station()), t.amount("coal")], 15, Pal.INK_SOFT, true, HORIZONTAL_ALIGNMENT_LEFT))
	for d in t.destinations():
		var sid := str(d["station"])
		var ok := bool(d["ok"])
		var b := m.add_button("%s  (%d coal, %d s)" % [t.station_name(sid), int(d["coal"]), int(d["seconds"])], "primary" if ok else "secondary", "go_" + sid, Callable(), "map")
		b.name = "Go%sButton" % sid.to_pascal_case()
		if not ok:
			b.disabled = true
			var why := UI.label(str(d["why"]), 13, Pal.CORAL, true, HORIZONTAL_ALIGNMENT_LEFT)
			why.name = "Why%s" % sid.to_pascal_case()
			why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			m.add(why)
	var cards: PackedStringArray = []
	for sid in t.s["postcards"]:
		cards.append(t.station_name(str(sid)))
	var pc := UI.label("Postcards collected: %s." % ", ".join(cards), 13, Pal.INK_SOFT, false, HORIZONTAL_ALIGNMENT_LEFT)
	pc.name = "Postcards"
	pc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	m.add(pc)
	m.add_button("Stay here", "secondary", "stay")
	return m
