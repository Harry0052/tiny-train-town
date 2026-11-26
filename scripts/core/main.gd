extends Node
## Boot: load content and the save file, configure the UI kit, start the flow.

const HOW_TO_PLAY := "Your town lives on a train.\n\nAt a station, tap Load to take water and coal from the shed. The Farm Car turns water into wheat; the Bakery Car turns two wheat into a loaf. When something is ready a bubble shows above the carriage: tap it to collect it into the hold.\n\nEach station has a contract on its board. Tap Deliver to hand over what it wants (a part delivery is kept). A finished contract pays coins and opens the next station.\n\nTap Travel to go on. Every journey burns coal; the shed always refills, so the train can never get stuck.\n\nTap the empty connector at the back to add a carriage: Home Cars bring passengers who pay a fare for each loaf, Cargo Cars add room in the hold. Tap a carriage to move it along the train or to uncouple it. Tap the engine to paint the train.\n\nSwipe sideways to look along the train."


func _ready() -> void:
	GameData.load_all()
	Save.setup(Progress.DEFAULTS, Progress.SAVE_VERSION, Callable(), Progress.sanitize)
	var font: FontFile = load("res://assets/fonts/Baloo2-Variable.ttf")
	UI.configure(Pal.ui(), UI.weight(font, 500), UI.weight(font, 700), UI.weight(font, 800), 18.0)
	UI.text_scale = 1.15 if bool(Save.setting("large_text", false)) else 1.0
	App.start(self, {
		"screens": {
			"home": load("res://scenes/home.tscn"),
			"train": load("res://scenes/train.tscn"),
		},
		"first": "home",
		"bg": Pal.LINEN,
		"pause_modal": _pause_modal,
		"how_to_play": _how_to_play,
		"version": "Tiny Train Town %s" % str(ProjectSettings.get_setting("application/config/version", "1.0.0")),
		"credits": "Tiny Train Town\nGame design, code, art and sound are original to this project.\n\nFont: Baloo 2, used under the SIL Open Font License 1.1.",
	})


func _how_to_play() -> void:
	App.push_modal(Panels.text_modal("How to play", HOW_TO_PLAY))


func _pause_modal() -> KitModal:
	var m := KitModal.new("Paused", true, 340.0)
	m.add_button("Resume", "primary", "resume", Callable(), "play")
	m.add_action("Settings", "secondary", func() -> void: Panels.open_settings(), "gear")
	m.add_action("Save & go home", "ghost", func() -> void:
		if App.current != null and App.current.has_method("leave_to_home"):
			App.current.call("leave_to_home")
		else:
			App.go("home", {}), "home", "PauseHome")
	return m
