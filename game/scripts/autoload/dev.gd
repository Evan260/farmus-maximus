extends Node
## Command-line options for checking the game without a hand on the mouse: screenshots, bursts of frames, pointing and
## clicking, the window and interface size, and runs that never write the player's farms or settings.
## --shot=PATH [--shot-at=SECONDS] saves one screenshot; --burst=PREFIX [--burst-start, --burst-gap, --burst-count]
## saves several as PREFIX_00.png and on; --quit closes the game after the last one; --hover=X,Y and --click=X,Y point
## and click in interface pixels (at --hover-at and --click-at seconds); --keys=Tab,Tab,Down presses keys a fifth of
## a second apart from --keys-at seconds; --no-save writes nothing anywhere.

const TRAILER_SHOTS := "res://tools/trailer/shots.gd"
const STORE_CAPTION := "res://tools/store/caption.gd"
const BENCH := "res://tools/bench.gd"

var args := {}
## The estate scene, which sets itself here as it starts, for the demo farms and the windows opened from the command line.
var m: Estate
var time := 0.0
## Set once the tests or a bot have started, after the estate the game opened on has been put away.
var running := false
var _shots: Array = []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	if args.has("seed"):
		# The same seed brings the same people, animals and weather, so a store picture can be taken again.
		seed(int(args["seed"]))
	if args.has("shot"):
		_shots.append([num("shot-at", 0.75), args["shot"]])
	if args.has("burst"):
		var start := num("burst-start", 0.75)
		var gap := num("burst-gap", 0.25)
		for k in int(num("burst-count", 8)):
			_shots.append([start + k * gap, "%s_%02d.png" % [args["burst"], k]])
	_shots.sort_custom(func(a, b) -> bool: return a[0] < b[0])
	if args.has("hover"):
		get_tree().create_timer(num("hover-at", 1.5)).timeout.connect(func(): _point(_at("hover")))
	if args.has("click"):
		get_tree().create_timer(num("click-at", 1.5)).timeout.connect(func(): _click(_at("click")))
	if args.has("keys"):
		var names: PackedStringArray = args["keys"].split(",")
		for k in names.size():
			get_tree().create_timer(num("keys-at", 1.5) + k * 0.2).timeout.connect(_press.bind(OS.find_keycode_from_string(names[k])))
	# --type=TEXT types into the focused field at --type-at seconds, each | pressing Enter and waiting --type-gap seconds.
	if args.has("type"):
		get_tree().create_timer(num("type-at", 2.0)).timeout.connect(_type.bind(args["type"]))
	if args.has("quit") and _shots.is_empty():
		get_tree().create_timer(num("quit-at", 3.0)).timeout.connect(get_tree().quit)
	if args.has("bench") and ResourceLoader.exists(BENCH):
		add_child(load(BENCH).new())
	if args.has("run-tests"):
		get_tree().root.add_child.call_deferred(load("res://tests/run_tests.gd").new())
	elif args.has("pacing") or args.has("completion"):
		get_tree().root.add_child.call_deferred(load("res://tests/%s_bot.gd" % ("completion" if args.has("completion") else "pacing")).new())


func has(key: String) -> bool:
	return args.has(key)


func get_arg(key: String, fallback: String = "") -> String:
	return args.get(key, fallback)


func num(key: String, fallback: float) -> float:
	return float(args[key]) if args.has(key) and args[key] != "" else fallback


## "max" for the maxed farm, "demo" for the demo farm, or "" for the player's own; --demo and --maxed are the old names.
func state() -> String:
	if has("max-state") or (has("demo") and has("maxed")):
		return "max"
	if has("demo-state") or has("demo"):
		return "demo"
	return ""


## True for runs that leave the player's farms, settings and window exactly as they were: demo and maxed farms, a new
## farm tried out, read-only checks, --no-save, and the tests and bots.
func no_save() -> bool:
	for flag in ["no-save", "new-farm", "readonly", "run-tests", "pacing", "completion", "bench"]:
		if has(flag):
			return true
	for arg in OS.get_cmdline_args():
		if String(arg).begins_with("res://tests/"):
			return true
	return state() != ""


## True for the tests and the bots, which play the rules themselves rather than the estate.
func checking() -> bool:
	return has("run-tests") or has("pacing") or has("completion")


func _process(delta: float) -> void:
	time += delta
	while not _shots.is_empty() and time >= _shots[0][0]:
		_take_shot(_shots.pop_front()[1], _shots.is_empty())


func _take_shot(path: String, last: bool) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)
	if last and args.has("quit"):
		get_tree().quit()


## A point given in interface pixels, in the window's own pixels.
func _at(key: String) -> Vector2:
	var xy: PackedStringArray = args[key].split(",")
	return Vector2(float(xy[0]), float(xy[1])) * Windowing.ui_scale


func _point(at: Vector2) -> void:
	for k in 2:
		var m := InputEventMouseMotion.new()
		m.position = at + Vector2(k, 0)
		m.global_position = m.position
		m.relative = Vector2(1, 0)
		get_viewport().push_input(m)


func _press(code: Key) -> void:
	for pressed in [true, false]:
		var k := InputEventKey.new()
		k.keycode = code
		k.physical_keycode = code
		k.pressed = pressed
		Input.parse_input_event(k)


func _type(text: String) -> void:
	var parts := text.split("|")
	for i in parts.size():
		for c in parts[i]:
			_key(KEY_NONE, c.unicode_at(0))
		if i < parts.size() - 1:
			_key(KEY_ENTER, 0)
			await get_tree().create_timer(num("type-gap", 1.5)).timeout


func _key(code: Key, unicode: int) -> void:
	for pressed in [true, false]:
		var k := InputEventKey.new()
		k.keycode = code
		k.physical_keycode = code
		k.unicode = unicode
		k.pressed = pressed
		Input.parse_input_event(k)


func _click(at: Vector2) -> void:
	_point(at)
	for pressed in [true, false]:
		var b := InputEventMouseButton.new()
		b.button_index = MOUSE_BUTTON_LEFT
		b.pressed = pressed
		b.position = at
		b.global_position = at
		get_viewport().push_input(b)


func open_panel(which: String) -> void:
	if which.begins_with("journal:"):
		m.hud.open_window("journal")
		m.hud.show_journal_entry(which.trim_prefix("journal:"))
	elif which.begins_with("settings:"):
		m.hud.open_window("settings")
		m.hud._settings.tab = which.trim_prefix("settings:")
		m.hud._settings.show_page()
	elif which.begins_with("turn:"):
		# turn:SECTION opens the journal and turns its page to that section a moment later, for checks.
		m.hud.open_window("journal")
		await get_tree().create_timer(0.9).timeout
		m.hud._journal._turn_to(which.trim_prefix("turn:"))
	elif which in ["farms", "delete", "more_games", "quit"]:
		# The title's farm list or other games; with "delete" the first farm waits for the word, and nothing is deleted.
		if not m.hud.title_open():
			m.hud.back_to_title()
		var title: Control = m.hud._title
		if which == "more_games":
			title._open_more_games()
			return
		# The question a phone's back gesture asks on the title.
		if which == "quit":
			title.ask_quit()
			return
		title._open_farms()
		if which == "delete":
			title._farms._deleting = 1
			title._farms.refresh()
	elif which == "restore":
		# The box for restoring a purchase on the website, which only opens where the website sells the game.
		if FullGame.website():
			m.hud.open_restore()
	elif which == "redeem":
		if FullGame.website():
			m.hud.open_redeem()
	elif which in ["journal", "helpers", "store", "settings", "upgrades", "companions"]:
		m.hud.open_window(which)
	else:
		m.hud.show_building(which)


func _set_weather(weather: String) -> void:
	Game.calendar.weather = weather
	Game.calendar.weather_left = 9999.0
	Game.calendar.wet_left = 9999.0 if weather == "rain" else 0.0


## Fills the farm with plants at every stage, for screenshots and clips; saving is switched off so a real save is never touched.
func load_demo_state() -> void:
	Saves.enabled = false
	Saves.pending_summary = {}
	Settings.show_tutorial = false
	Game.new_game()
	if args.has("seed"):
		Game.rng.seed = int(args["seed"])
	Game.intro_seen = true
	Game.pets_chosen = true
	Game.farm_name = "Villa Aurelia"
	# Enough of everything to buy and build anything straight away.
	Game.coins = 10000000
	Game.aureus = 1000
	Game.build_speed = 5.0
	Game.levels["storage"] = Data.get_value("upgrades.storage.values", [12]).size() - 1
	Game.storage = {"stone": 999, "timber": 999, "tiles": 999}
	for item in Data.get_value("items", {}):
		if String(Data.get_value("items.%s.kind" % item, "good")) == "good":
			Game.storage[item] = 4
	Game.storage["bread"] = 15
	var stages := [1.0, 1.0, 0.7, 1.0, 0.4, 1.0, 1.0, 0.1, 1.0, 1.0, 0.8, 1.0, 1.0, 0.3, 1.0, 1.0, 0.0]
	for i in Game.plots.size():
		var p: Dictionary = Game.plots[i]
		if p["zone"] == "home":
			p["unlocked"] = i < 15 or i >= Game.plots.size() - 5
			if p["unlocked"]:
				p["crop"] = ["lavender", "lavender", "lavender_violet", "lavender", "lavender_bluegrey", "lavender", "lavender_white", "wheat"][i % 8]
				p["growth"] = stages[i % stages.size()] * Game.time_to_ready(p)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--hour="):
			Game.day_time = float(arg.trim_prefix("--hour="))
		elif arg.begins_with("--villa="):
			Game.villa_stage = int(arg.trim_prefix("--villa="))
		elif arg.begins_with("--aurora"):
			var shape := arg.trim_prefix("--aurora=") if "=" in arg else ""
			(func() -> void: m._sky_view.force_aurora = true; m._sky_view.aurora_shape = shape).call_deferred()
		elif arg.begins_with("--furnish="):
			var which := arg.trim_prefix("--furnish=")
			for id in Data.get_value("interior.furnishings", {}):
				if which == "all" or id in which.split(","):
					Game.furnishings[id] = true
		elif arg.begins_with("--inside"):
			# "--inside=list" or "--inside=rug" opens the furnishing window too.
			var open := arg.trim_prefix("--inside=") if "=" in arg else "-"
			(func() -> void:
				m.hud.visible = false
				m.interior.enter()
				if open == "weave":
					m.interior._weave()
				elif open == "pet":
					m.interior.get_tree().create_timer(1.0).timeout.connect(func(): m.interior._stroke(m.interior._dog))
				elif open != "-":
					m.interior._open("" if open == "list" else open)).call_deferred()
		elif arg.begins_with("--guide"):
			# Uncle Marcus's advice, from the start or from a later step such as "--guide=cart".
			Settings.show_tutorial = true
			var from := arg.trim_prefix("--guide=") if "=" in arg else ""
			for step in Data.get_value("tutorial", []):
				if String(step["id"]) == from:
					break
				if step["done"].has("stat"):
					Game.stats[step["done"]["stat"]] = int(step["done"].get("at", 1))
		elif arg == "--debug-panel":
			(func() -> void: m.hud._debug.visible = true).call_deferred()
		elif arg == "--no-hud":
			# The estate alone, with no buttons, windows or messages, for trailer shots.
			(func() -> void: m.hud.visible = false).call_deferred()
		elif arg == "--quiet-start":
			# Every journal page and achievement is already found, so no news pops up over a recorded shot.
			Game.quiet = true
			for entry in Game.journal.catalogue():
				Game.discover(String(entry["id"]))
			for ach in Data.get_value("achievements", []):
				Game.journal.achievements[ach["id"]] = true
			Game.quiet = false
		elif arg.begins_with("--coins="):
			Game.coins = int(arg.trim_prefix("--coins="))
		elif arg.begins_with("--aureus="):
			Game.aureus = int(arg.trim_prefix("--aureus="))
		elif arg == "--no-music":
			AudioServer.set_bus_mute(AudioServer.get_bus_index("Music"), true)
		elif arg == "--no-ambience":
			AudioServer.set_bus_mute(AudioServer.get_bus_index("Ambience"), true)
		elif arg.begins_with("--trailer-shot="):
			# The trailer's scripted shots live with the trailer tools, which are left out of the exported game.
			if ResourceLoader.exists(TRAILER_SHOTS):
				var shot: Node = load(TRAILER_SHOTS).new()
				shot.m = m
				shot.shot = arg.trim_prefix("--trailer-shot=")
				m.add_child.call_deferred(shot)
		elif arg.begins_with("--caption="):
			# A store screenshot's caption, drawn by the store tools, which are left out of the exported game too.
			if ResourceLoader.exists(STORE_CAPTION):
				var caption: Node = load(STORE_CAPTION).new()
				caption.text = arg.trim_prefix("--caption=")
				caption.font_name = get_arg("caption-font", "")
				m.add_child.call_deferred(caption)
		elif arg.begins_with("--away="):
			# The farm plays on for so many hours as if the game had been closed, and the summary greets the player.
			var hours := float(arg.trim_prefix("--away="))
			(func() -> void:
				var summary := Game.simulate_offline(hours * 3600.0)
				# Weather named on the command line outlasts the hours away, so the picture shows the sky it asked for.
				if args.has("weather"):
					_set_weather(args["weather"])
				Game.caught_up.emit(summary)).call_deferred()
		elif arg.begins_with("--for-sale"):
			# The maxed farm keeps every good at home, so these are marked for sale as on a player's farm: all or those listed.
			var listed := arg.trim_prefix("--for-sale").trim_prefix("=").split(",", false)
			for good in Game.keep_goods.keys():
				if listed.is_empty() or good in listed:
					Game.keep_goods.erase(good)
		elif arg == "--no-float-text":
			(func() -> void: m.hud.float_texts = false).call_deferred()
		elif arg == "--galaxy":
			(func() -> void: m._sky_view.force_galaxy = true).call_deferred()
		elif arg == "--hoopoe":
			# The hoopoe lands in view and is clicked a moment later, to see its call and flight.
			get_tree().create_timer(1.0).timeout.connect(func(): m._wildlife.land_hoopoe(m._wildlife._view()))
			get_tree().create_timer(3.0).timeout.connect(func(): m._click(m._wildlife._hoopoe.position + Vector2(0, -8)))
		elif arg == "--rainbow":
			(func() -> void: m._sky_view.fx.show_rainbow(40.0)).call_deferred()
		elif arg.begins_with("--weather="):
			_set_weather(arg.trim_prefix("--weather="))
		elif arg.begins_with("--day="):
			Game.calendar.day = int(arg.trim_prefix("--day="))
		elif arg.begins_with("--cart="):
			Game.levels["cart_capacity"] = int(arg.trim_prefix("--cart="))
		elif arg.begins_with("--road="):
			Game.levels["cart_speed"] = int(arg.trim_prefix("--road="))
		elif arg.begins_with("--start="):
			Game.buy_upgrade.call_deferred(arg.trim_prefix("--start="))
		elif arg == "--build-villa":
			Game.upgrade_villa.call_deferred()
		elif arg == "--send-cart":
			Game.send_cart.call_deferred()
		elif arg == "--estate":
			demo_estate()
		elif arg in ["--maxed", "--max-state"]:
			demo_estate()
			demo_maxed()
		elif arg.begins_with("--pets="):
			var breeds := arg.trim_prefix("--pets=").split(",")
			var dog := breeds[0].split(":")
			Game.pets["dog"]["breed"] = dog[0]
			Game.pets["dog"]["coat"] = dog[1] if dog.size() > 1 else Coats.options("dog", dog[0]).keys()[0]
			if breeds.size() > 1:
				Game.pets["cat"]["breed"] = breeds[1]
				Game.pets["cat"]["coat"] = Coats.options("cat", breeds[1]).keys()[0]
			m._spawn_pets.call_deferred()
		elif arg == "--greet":
			get_tree().create_timer(1.6).timeout.connect(func():
				for w in m._people() + m.market._folk:
					w.greet()
				# The first person in view also says something, to see the speech bubble.
				var view := Rect2(m._camera.position, m._view_size())
				for w in m._people():
					if view.has_point(w.position):
						m.hud.say(func() -> Vector2: return w.position + Vector2(0, -46) - m._camera.position, w.saying())
						break)
		elif arg.begins_with("--achievement"):
			# The named achievements, or the next two not yet earned, to see their cards slide in one after the other.
			var named := arg.trim_prefix("--achievement=").split(",") if "=" in arg else PackedStringArray()
			var fresh: Array = Data.get_value("achievements", []).filter(func(a): return not a.get("special", false) and (a["id"] in named if not named.is_empty() else not Game.journal.achievements.has(a["id"])))
			for a in fresh.slice(0, 2 if named.is_empty() else named.size()):
				Game.achievement_unlocked.emit.call_deferred(a)
		elif arg == "--triumph":
			for a in Data.get_value("achievements", []):
				if not a.get("special", false):
					Game.journal.achievements[a["id"]] = true
			Game.check_achievements.call_deferred()


## Shows the whole estate in use: every zone owned, a mix of building states, helpers at work, animals and decorations.
func demo_estate() -> void:
	Game.villa_stage = maxi(Game.villa_stage, 5)
	for z in Game.zones_owned:
		Game.zones_owned[z] = true
	for c in Data.get_value("crops", {}):
		Game.unlock_crop(c)
	var looks := {"drying_shed": "working", "mill": "working", "bakery": "repairing", "beehives": "working", "olive_press": "owned",
		"unguent": "ruin", "wine_press": "working", "cellar": "working", "barn": "working", "dairy": "repairing", "lararium": "working"}
	for id in looks:
		Game.buildings[id]["state"] = looks[id]
		Game.buildings[id]["time_left"] = float(Game.building_info(id).get("repair_seconds", 60)) * 0.8
	Game.buildings["mill"]["busy"] = true
	Game.buildings["mill"]["progress"] = 12.0
	Game.buildings["cellar"]["casks"] = [100.0, 2000.0, 4000.0]
	Game.buildings["barn"]["animals"] = {"chicken": 5, "goat": 3}
	Game.buildings["barn"]["feed"] = 12
	for h in ["farmhand", "miller", "beekeeper", "presser", "stablehand", "perfumer", "trader"]:
		Game.helpers[h] = 1
	for d in ["statue", "lanterns", "planters", "fountain", "bench", "dovecote", "column", "sundial", "birdbath", "pergola"]:
		Game.decorations[d] = true
	Game.levels["channels"] = 1
	Game.storage.merge({"lavender@1": 2, "bread@2": 1}, true)
	var fills := {"grove": [1.0, 0.5, 1.0, 0.2, 1.0, 0.8], "vineyard": [1.0, 0.7, 1.0, 0.3, 1.0, 0.6]}
	var counts := {"grove": 0, "vineyard": 0}
	for i in Game.plots.size():
		var zone := String(Game.plots[i]["zone"])
		if fills.has(zone):
			Game.plots[i]["unlocked"] = true
			var olive: bool = counts[zone] % 3 != 1 and counts[zone] < 6
			Game.plots[i]["crop"] = ("olives" if olive else "herbs") if zone == "grove" else "grapes"
			Game.plots[i]["growth"] = fills[zone][counts[zone] % fills[zone].size()] * Game.time_to_ready(Game.plots[i])
			counts[zone] += 1
	Game.market.add_order()
	Game.market.add_order()


## Everything at its best: the grand estate, every building working at its top level, every helper fully trained, every
## upgrade bought, every bed planted and every page of the journal found.
func demo_maxed() -> void:
	Game.quiet = true
	Game.villa_stage = Game.villa_stages().size()
	for id in Game.buildings:
		var b: Dictionary = Game.buildings[id]
		b["state"] = "working"
		b["level"] = Game.building_info(id).get("levels", []).size()
	var barn: Dictionary = Game.buildings["barn"]
	for kind in ["chicken", "goat"]:
		barn["animals"][kind] = Game.animal_capacity(kind)
	barn["feed"] = 40
	for h in Data.get_value("helpers", {}):
		Game.helpers[h] = Game.helper_info(h).get("costs", [0]).size()
	for u in Game.levels:
		Game.levels[u] = Data.get_value("upgrades.%s.values" % u, [0]).size() - 1
	for d in Data.get_value("decorations", {}):
		Game.decorations[d] = true
	var home_crops := ["lavender", "lavender_violet", "lavender_bluegrey", "lavender_white", "wheat", "lavender"]
	for i in Game.plots.size():
		var p: Dictionary = Game.plots[i]
		p["unlocked"] = true
		if p["zone"] == "home":
			p["crop"] = home_crops[i % home_crops.size()]
			p["growth"] = (1.0 if i % 3 != 1 else 0.6) * Game.time_to_ready(p)
	for entry in Game.journal.catalogue():
		Game.discover(String(entry["id"]))
	# The trader would carry the full storehouse off at once, so every good starts marked to keep.
	for item in Data.get_value("items", {}):
		Game.keep_goods[item] = true
	# A finished farm has earned every achievement already, the Triumph too, so none chimes in once play starts.
	for ach in Data.get_value("achievements", []):
		Game.journal.achievements[ach["id"]] = true
	Game.quiet = false
