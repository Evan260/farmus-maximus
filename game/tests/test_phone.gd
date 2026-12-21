extends "res://tests/test_case.gd"
## Notifications and achievements on a phone: what the farm tells the player while the game is put away, and the link
## to the phone's own services, which does nothing until the native plugin is in the build.

const NOTICES := "res://scripts/game/phone_notices.gd"


func _farm() -> Node:
	var game: Node = root.get_node("Game")
	game.new_game()
	game.day_time = 8.0
	game.calendar.wet_left = 9999.0
	return game


func _plan(game: Node) -> Dictionary:
	var by_id := {}
	var notices: GDScript = load(NOTICES) if ResourceLoader.exists(NOTICES) else null
	if notices == null:
		return by_id
	for n in notices.plan(game):
		by_id[n["id"]] = n
	return by_id


func _phone() -> Node:
	return root.get_node_or_null("PhoneServices")


func _step() -> float:
	return float(Data.get_value("notifications.step_seconds", 60))


func test_the_cart_on_the_road_is_announced_when_it_comes_home() -> void:
	var game := _farm()
	game.cart = {"away": true, "time_left": 15.0, "items": 10, "value": 120, "load": ["lavender"]}
	var plan := _plan(game)
	check(plan.has("cart") and is_equal_approx(float(plan["cart"]["seconds"]), 15.0), "the cart's return is planned for when it gets home")
	check(plan.has("cart") and String(plan["cart"]["text"]).contains("120"), "and says what it brings")
	check(plan.has("cart") and plan["cart"]["title"] == tr("The cart is home"), "under a title of its own")
	game.cart = game._empty_cart()
	check(not _plan(game).has("cart"), "a cart standing in the yard is not announced")
	game.new_game()


func test_builders_finishing_are_announced() -> void:
	var game := _farm()
	game.villa_build = {"active": true, "time_left": 300.0}
	game.projects["storage"] = 120.0
	game.buildings["mill"]["state"] = "repairing"
	game.buildings["mill"]["time_left"] = 200.0
	var plan := _plan(game)
	for job in [["build_villa", 300.0], ["build_storage", 120.0], ["build_mill", 200.0]]:
		var at: float = float(plan[job[0]]["seconds"]) if plan.has(job[0]) else -1.0
		check(at >= job[1] and at <= job[1] + _step(), "%s is announced when the builders finish (%.0f s)" % [job[0], at])
	check(plan.has("build_villa") and plan["build_villa"]["title"] == tr(String(game.villa_stages()[1]["name"])), "the farmhouse's notice names the stage being built")
	check(plan.has("build_mill") and plan["build_mill"]["title"] == tr("Mill") and plan["build_mill"]["text"] == tr("The work is finished"), "and a building's names the building")
	game = _farm()
	game.day_time = 23.0
	check(game.is_night(), "11 at night is dark")
	game.villa_build = {"active": true, "time_left": 60.0}
	var dawn: float = game.seconds_until_day()
	plan = _plan(game)
	var at: float = float(plan["build_villa"]["seconds"]) if plan.has("build_villa") else -1.0
	check(at >= dawn + 60.0 - _step(), "builders resting at night finish after the night (%.0f s, dawn in %.0f s)" % [at, dawn])
	game.new_game()


func test_a_storehouse_filling_up_is_announced() -> void:
	var game := _farm()
	game.villa_stage = 2
	game.helpers["farmhand"] = 1
	for i in game.plots.size():
		var p: Dictionary = game.plots[i]
		if p["unlocked"] and p["zone"] == "home":
			p["crop"] = "lavender"
			p["growth"] = game.time_to_ready(p)
	game.add_item("bread", game.holding_capacity() - 8, true)
	var plan := _plan(game)
	var at: float = float(plan["full"]["seconds"]) if plan.has("full") else -1.0
	check(at > 0.0 and at <= 600.0, "the farmhand filling the storehouse and cart is announced (%.0f s)" % at)
	check(plan.has("full") and plan["full"]["text"] == tr("The storehouse and the cart are full: send the cart to market"), "and says to send the cart")
	game.add_item("bread", 8, true)
	check(not _plan(game).has("full"), "a farm left already full is not announced again")
	game.new_game()
	game.day_time = 8.0
	check(not _plan(game).has("full"), "nor is a farm with nothing filling it")
	game.new_game()


func test_a_slowly_filling_storehouse_is_reckoned_from_its_pace() -> void:
	var game := _farm()
	game.villa_stage = 2
	game.helpers["farmhand"] = 1
	game.levels["storage"] = 4
	for i in game.plots.size():
		var p: Dictionary = game.plots[i]
		if p["unlocked"] and p["zone"] == "home":
			p["crop"] = "lavender"
			p["growth"] = game.time_to_ready(p)
	var notices: GDScript = load(NOTICES) if ResourceLoader.exists(NOTICES) else null
	if notices == null:
		check(false, "the notices can be planned")
		return
	var most := float(Data.get_value("offline.max_hours", 12)) * 3600.0
	var at: float = notices.fills_in(game, most)
	# The same farm played out step by step, as the catch-up plays it.
	game.quiet = true
	var played := 0.0
	while played < most and not notices.full(game):
		game.advance(float(Data.get_value("offline.step_seconds", 5)))
		played += float(Data.get_value("offline.step_seconds", 5))
	game.quiet = false
	check(played > float(Data.get_value("notifications.sample_seconds", 1200)), "this farm takes longer to fill than the part played out (%.0f s)" % played)
	check(absf(at - played) <= played * 0.25, "and the reckoning lands near when it fills (%.0f s reckoned, %.0f s played)" % [at, played])
	game.new_game()


func test_nothing_is_planned_past_the_offline_limit() -> void:
	var game := _farm()
	var most := float(Data.get_value("offline.max_hours", 12)) * 3600.0
	game.cart = {"away": true, "time_left": most + 100.0, "items": 10, "value": 120, "load": ["lavender"]}
	game.villa_build = {"active": true, "time_left": most}
	game.projects["channels"] = 90.0
	var plan := _plan(game)
	check(not plan.has("cart") and not plan.has("build_villa"), "what happens after the farm stops counting time away is not announced")
	check(plan.has("build_channels"), "while what happens before it is")
	check(plan.values().all(func(n): return float(n["seconds"]) <= most), "nothing is planned past %d hours" % int(most / 3600.0))
	game.new_game()


func test_planning_leaves_the_farm_as_it_was() -> void:
	var game := _farm()
	game.villa_stage = 2
	game.helpers["farmhand"] = 1
	game.projects["storage"] = 120.0
	game.villa_build = {"active": true, "time_left": 300.0}
	game.cart = {"away": true, "time_left": 15.0, "items": 10, "value": 120, "load": ["lavender"]}
	for i in game.plots.size():
		if game.plots[i]["unlocked"]:
			game.plots[i]["crop"] = "lavender"
	var before := JSON.stringify(game.to_dict())
	var coins: int = game.coins
	_plan(game)
	check(JSON.stringify(game.to_dict()) == before and game.coins == coins, "working out the notices plays a copy of the farm, never the farm itself")
	game.new_game()


func test_each_kind_can_be_turned_off() -> void:
	var game := _farm()
	game.cart = {"away": true, "time_left": 15.0, "items": 10, "value": 120, "load": ["lavender"]}
	game.projects["storage"] = 120.0
	var settings: Node = root.get_node("Settings")
	check("notify_cart" in settings.PLAY and "notify_full" in settings.PLAY and "notify_builders" in settings.PLAY, "the choices are kept with the other settings")
	settings.notify_cart = false
	check(not _plan(game).has("cart") and _plan(game).has("build_storage"), "turning off the cart's notice leaves the builders'")
	settings.notify_cart = true
	settings.notify_builders = false
	check(_plan(game).has("cart") and not _plan(game).has("build_storage"), "and the other way round")
	settings.notify_builders = true
	settings.offline_progress = false
	check(_plan(game).is_empty(), "with progress while closed off the farm waits, so nothing is announced")
	settings.offline_progress = true
	game.new_game()


func test_the_phone_link_does_nothing_without_the_plugin() -> void:
	var phone := _phone()
	check(phone != null, "PhoneServices is an autoload")
	if phone == null:
		return
	check(not Engine.has_singleton("SlowSundayPhone") and not phone.available(), "there is no native plugin in this build")
	check(not phone.notifications_allowed(), "so notifications count as not allowed")
	phone.schedule("cart", 10.0, "The cart is home", "Back")
	phone.cancel_all()
	phone.open_notification_settings()
	phone.put_away()
	phone.came_back()
	check(not phone._away, "and every call does nothing at all")
	check(PhoneAchievements.found().is_empty() and Awards.phones.is_empty(), "nor is there a phone achievement service to send to")
	PhoneAchievements.start()
	PhoneAchievements.unlock("first_harvest", {"first_harvest": "CgkI"})


func test_putting_the_game_away_schedules_what_the_farm_will_need() -> void:
	var phone := _phone()
	if phone == null:
		check(false, "PhoneServices is an autoload")
		return
	var game := _farm()
	game.cart = {"away": true, "time_left": 15.0, "items": 10, "value": 120, "load": ["lavender"]}
	var settings: Node = root.get_node("Settings")
	var fake := FakePhone.new()
	phone._phone = fake
	fake.allowed = true
	settings.reminders = false
	phone._notification(MainLoop.NOTIFICATION_APPLICATION_PAUSED)
	check(fake.calls.filter(func(c): return c[0] == "schedule").is_empty(), "nothing is sent before the player taps Allow, even on a phone that allows notifications from the start")
	phone._notification(MainLoop.NOTIFICATION_APPLICATION_RESUMED)
	fake.calls.clear()
	settings.reminders = true
	phone._notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(fake.calls.is_empty(), "a game that only loses the focus, under the notification shade or beside another app, plans nothing")
	phone._notification(MainLoop.NOTIFICATION_APPLICATION_PAUSED)
	var scheduled: Array = fake.calls.filter(func(c): return c[0] == "schedule")
	check(not fake.calls.is_empty() and fake.calls[0] == ["cancel_all"], "putting the game away first clears what was planned before")
	check(scheduled.size() == 1 and scheduled[0][1] == "cart" and scheduled[0][2] == 15 and scheduled[0][3] == tr("The cart is home"), "then plans the cart's return: %s" % str(scheduled))
	phone._notification(MainLoop.NOTIFICATION_APPLICATION_PAUSED)
	check(fake.calls.filter(func(c): return c[0] == "schedule").size() == 1, "pausing twice plans only once")
	fake.calls.clear()
	phone._notification(MainLoop.NOTIFICATION_APPLICATION_RESUMED)
	check(fake.calls == [["cancel_all"]], "coming back clears them")
	check(phone.notifications_allowed(), "the phone says whether notifications are allowed")
	settings.reminders = false
	phone.allow()
	check(fake.calls.has(["request_notifications"]) and settings.reminders and settings.cfg.get_value("phone", "reminders", false), "Allow turns the notices on, asks the phone, and the choice is kept")
	settings.reminders = false
	settings.cfg.erase_section("phone")
	phone._phone = null
	game.new_game()


func test_an_iphone_has_no_notifications_tab_until_it_has_a_plugin_for_them() -> void:
	var phone := _phone()
	var was := [Windowing.phone, Windowing.phone_preview]
	Windowing.phone = true
	Windowing.phone_preview = true
	check(phone.can_remind() == (phone.available() or not OS.has_feature("mobile")), "a phone can be sent notifications only through the plugin, which an iPhone lacks")
	var panel: Control = load("res://scripts/ui/settings_panel.gd").new()
	root.add_child(panel)
	panel.open()
	await process_frame
	check(_buttons(panel).any(func(b: Button) -> bool: return b.text == tr("Notifications")) == phone.can_remind(), "the tab shows only where notifications can be sent")
	panel.free()
	Windowing.phone = was[0]
	Windowing.phone_preview = was[1]


func test_every_achievement_has_a_google_play_entry() -> void:
	var ids: Array = Data.get_value("achievements", []).map(func(a): return String(a["id"]))
	var play: Dictionary = Data.get_value("play_games.achievements", {})
	check(not play.is_empty() and ids.all(func(id): return play.has(id)), "every achievement has an entry for its Google Play id in balance.json")
	check(play.keys().all(func(id): return id in ids), "and nothing else does")
	check(play.values().all(func(v): return v is String), "each id is text, blank until the Play Console gives it")


func test_play_games_gets_its_own_id_and_game_center_the_games() -> void:
	var play := FakePhone.new()
	var center := FakePhone.new()
	var both := {PhoneAchievements.PLAY_GAMES: play, PhoneAchievements.GAME_CENTER: center}
	PhoneAchievements.unlock("first_harvest", {"first_harvest": "CgkIexample"}, both)
	check(play.calls == [["unlock_achievement", "CgkIexample"]], "Play Games is sent the achievement's Play Console id")
	check(center.calls == [["unlock_achievement", "first_harvest"]], "and Game Center the game's own id, the one Steam knows it by")
	play.calls.clear()
	center.calls.clear()
	PhoneAchievements.unlock("first_harvest", {"first_harvest": ""}, both)
	PhoneAchievements.unlock("harvest_100", {}, both)
	check(play.calls.is_empty(), "an achievement without a Play id yet is skipped on Play Games")
	check(center.calls.size() == 2, "but still reaches Game Center")


func test_a_start_signs_in_to_each_phone_service_once() -> void:
	var play := FakePhone.new()
	var center := FakePhone.new()
	PhoneAchievements.start({PhoneAchievements.PLAY_GAMES: play, PhoneAchievements.GAME_CENTER: center})
	check(play.calls == [["sign_in"]] and center.calls == [["sign_in"]], "each service is signed in to once")
	# The notifications take the same Play plugin at start, and must leave its sign-in to PhoneAchievements.
	var notices: Node = load("res://scripts/autoload/phone_services.gd").new()
	var phone := FakePhone.new()
	notices.attach(phone)
	PhoneAchievements.start({PhoneAchievements.PLAY_GAMES: phone})
	check(phone.calls.count(["sign_in"]) == 1, "so Play Games is asked to sign in only once a start: %s" % str(phone.calls))
	notices.free()


func test_an_achievement_reaches_the_phones_service() -> void:
	var data: Node = root.get_node("Data")
	var play_ids: Dictionary = data.data.get("play_games", {}).get("achievements", {})
	if not play_ids.has("first_harvest"):
		check(false, "first_harvest has a Play Games entry")
		return
	var play := FakePhone.new()
	var center := FakePhone.new()
	var had: Dictionary = Awards.phones
	Awards.phones = {PhoneAchievements.PLAY_GAMES: play, PhoneAchievements.GAME_CENTER: center}
	var was: String = play_ids["first_harvest"]
	play_ids["first_harvest"] = "CgkIexample"
	data._found = {}
	Awards._unlock("first_harvest")
	check(play.calls.is_empty() and center.calls.is_empty(), "a trial run such as the tests sends nothing")
	# Steam stays out of it, since a developer's machine may have it running.
	var steam: Object = Awards._steam
	Awards._steam = null
	Awards._unlock("first_harvest", false)
	Awards._steam = steam
	check(play.calls == [["unlock_achievement", "CgkIexample"]] and center.calls == [["unlock_achievement", "first_harvest"]],
		"an earned achievement reaches Play Games by its balance.json id and Game Center by its own")
	play_ids["first_harvest"] = was
	data._found = {}
	Awards.phones = had


func test_phones_get_a_notifications_tab() -> void:
	var settings: Node = root.get_node("Settings")
	var was := [Windowing.phone, Windowing.phone_preview]
	Windowing.phone = false
	var panel: Control = load("res://scripts/ui/settings_panel.gd").new()
	root.add_child(panel)
	panel.open()
	await process_frame
	check(not _buttons(panel).any(func(b: Button) -> bool: return b.text == tr("Notifications")), "a computer has no notifications tab")
	panel.free()
	Windowing.phone = true
	Windowing.phone_preview = true
	panel = load("res://scripts/ui/settings_panel.gd").new()
	root.add_child(panel)
	panel.tab = "Notifications"
	panel.open()
	await process_frame
	check(_buttons(panel).any(func(b: Button) -> bool: return b.text == tr("Notifications")), "a phone has one")
	var toggle := _setting(panel, "The cart is home")
	check(toggle != null and toggle.text == tr("On"), "with a switch for the cart's return")
	check(_setting(panel, "The storehouse is full") != null and _setting(panel, "The builders have finished") != null, "and for the storehouse and the builders")
	if toggle:
		toggle.pressed.emit()
		check(not settings.notify_cart, "which turns its notices off")
		settings.notify_cart = true
	check(_buttons(panel).any(func(b: Button) -> bool: return b.text == tr("Allow")), "a phone not allowing notifications offers to ask for them")
	# A pressed button rebuilds its window a frame later, which must happen before the window is freed.
	await process_frame
	panel.free()
	Windowing.phone = was[0]
	Windowing.phone_preview = was[1]


func test_phones_link_the_privacy_policy_in_the_settings() -> void:
	var was := [Windowing.phone, Windowing.phone_preview]
	Windowing.phone = false
	Windowing.phone_preview = false
	var panel: Control = load("res://scripts/ui/settings_panel.gd").new()
	root.add_child(panel)
	panel.tab = "Gameplay"
	panel.open()
	await process_frame
	check(_setting(panel, "Privacy policy") == null, "a computer's settings look as they always have, with no privacy policy")
	panel.free()
	Windowing.phone = true
	Windowing.phone_preview = true
	panel = load("res://scripts/ui/settings_panel.gd").new()
	root.add_child(panel)
	panel.tab = "Gameplay"
	panel.open()
	await process_frame
	var opened := []
	panel.open_url = func(url: String) -> void: opened.append(url)
	var link := _setting(panel, "Privacy policy")
	check(link != null and link.text == tr("Open"), "a phone's gameplay settings link the privacy policy, as the stores ask")
	if link:
		link.pressed.emit()
	check(opened == ["https://sites.google.com/view/slowsundaygames/privacy"], "which opens the policy's page (%s)" % [opened])
	await process_frame
	panel.free()
	Windowing.phone = was[0]
	Windowing.phone_preview = was[1]


func test_google_play_copies_offer_a_rating_in_the_settings() -> void:
	var was := [Windowing.phone, Windowing.phone_preview]
	Windowing.phone = false
	Windowing.phone_preview = false
	var panel: Control = load("res://scripts/ui/settings_panel.gd").new()
	root.add_child(panel)
	panel.tab = "Gameplay"
	panel.open()
	await process_frame
	check(panel.find_child("RateButton", true, false) == null, "a computer's settings offer no rating")
	panel.free()
	Windowing.phone = true
	Windowing.phone_preview = true
	panel = load("res://scripts/ui/settings_panel.gd").new()
	root.add_child(panel)
	panel.tab = "Gameplay"
	panel.open()
	await process_frame
	var tried := []
	var opened := []
	var has_store := [true]
	panel.open_app_link = func(url: String) -> bool: tried.append(url); return has_store[0]
	panel.open_url = func(url: String) -> void: opened.append(url)
	var rate := _setting(panel, "Enjoying the game?")
	check(rate != null and rate.text == tr("Rate the game"), "a phone's gameplay settings offer to rate the game")
	if rate:
		rate.pressed.emit()
		check(tried == ["market://details?id=com.slowsunday.farmusmaximus"] and opened.is_empty(), "which opens its page in the Play Store app (%s)" % [tried])
		has_store[0] = false
		rate.pressed.emit()
		check(opened == ["https://play.google.com/store/apps/details?id=com.slowsunday.farmusmaximus"], "or in the browser without the app (%s)" % [opened])
	await process_frame
	panel.free()
	Windowing.phone = was[0]
	Windowing.phone_preview = was[1]


func test_the_back_gesture_on_the_title_asks_before_quitting() -> void:
	root.get_node("Saves").enabled = false
	Game.new_game()
	var title: Control = load("res://scripts/ui/title_screen.gd").new()
	title.more_games = []
	root.add_child(title)
	await process_frame
	title.ask_quit()
	await process_frame
	var texts: Array = title._menu.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	check(tr("Quit the game?") in texts, "the title asks whether to quit")
	var buttons: Array = title._menu.find_children("*", "Button", true, false).map(func(b: Button) -> String: return b.text)
	check(buttons == [tr("Keep playing"), tr("Quit")], "with Keep playing first and Quit (%s)" % [buttons])
	check(title.go_back() and not title._quitting, "a second back gesture keeps playing")
	await process_frame
	var menu: Array = title._menu.find_children("*", "Button", true, false).map(func(b: Button) -> String: return b.text)
	check(tr("New farm") in menu and not tr("Keep playing") in menu, "and the menu is back (%s)" % [menu])
	title.free()


func _buttons(panel: Control) -> Array:
	return panel.find_children("*", "Button", true, false)


## The button beside a setting's label.
func _setting(panel: Control, text: String) -> Button:
	for l in panel.find_children("*", "Label", true, false):
		if l.text == tr(text):
			for b in l.get_parent().get_children():
				if b is Button:
					return b
	return null


class FakePhone:
	var calls: Array = []
	var allowed := false

	func schedule(id: String, seconds: int, title: String, text: String) -> void:
		calls.append(["schedule", id, seconds, title, text])

	func cancel_all() -> void:
		calls.append(["cancel_all"])

	func notifications_allowed() -> bool:
		return allowed

	func request_notifications() -> void:
		calls.append(["request_notifications"])

	func open_notification_settings() -> void:
		calls.append(["open_notification_settings"])

	func unlock_achievement(id: String) -> void:
		calls.append(["unlock_achievement", id])

	func sign_in() -> void:
		calls.append(["sign_in"])


## The choice of pets opens a new farm, so on a phone it must show whole, with nothing to find by scrolling.
func test_the_choice_of_pets_fits_a_phone_without_scrolling() -> void:
	var was := [Windowing.phone, Windowing.phone_preview, Windowing.safe_top_left, Windowing.safe_bottom_right]
	var locale := TranslationServer.get_locale()
	Windowing.phone = true
	Windowing.phone_preview = true
	# A Pixel 9a held sideways at four screen pixels to the interface pixel, with its camera on the left.
	Windowing.safe_top_left = Vector2(34, 10)
	Windowing.safe_bottom_right = Vector2(10, 10)
	root.get_node("Game").new_game()
	for loc in ["en", "de", "ru", "ja"]:
		TranslationServer.set_locale(loc)
		var screen := Control.new()
		screen.size = Vector2(606, 270)
		screen.theme = UiTheme.build()
		root.add_child(screen)
		var panel: Control = load("res://scripts/ui/companions_panel.gd").new()
		screen.add_child(panel)
		panel.open()
		for i in 3:
			await process_frame
		var scroll: ScrollContainer = panel._scroll
		check(scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED and Rect2(Vector2.ZERO, screen.size).encloses(panel.get_rect()),
			"in %s every pet and button shows at once (%s in %s)" % [loc, panel.get_rect(), screen.size])
		screen.free()
	TranslationServer.set_locale(locale)
	Windowing.phone = was[0]
	Windowing.phone_preview = was[1]
	Windowing.safe_top_left = was[2]
	Windowing.safe_bottom_right = was[3]


func test_a_phones_own_gestures_press_nothing() -> void:
	var was := [Windowing.phone, Windowing.phone_preview]
	Windowing.phone = true
	Windowing.phone_preview = true
	var layer := CanvasLayer.new()
	layer.layer = 100
	root.add_child(layer)
	var hits := [0]
	var b := Button.new()
	b.text = "Go"
	b.position = Vector2(100, 100)
	b.size = Vector2(80, 30)
	b.pressed.connect(func() -> void: hits[0] += 1)
	layer.add_child(b)
	await process_frame
	var at := b.get_global_transform_with_canvas() * (b.size * 0.5)
	for i in 3:
		_touch(i, at + Vector2(i * 20, 0), true)
	for k in range(1, 5):
		await process_frame
		for i in 3:
			_drag(i, at + Vector2(i * 20, k * 3))
	for i in [2, 1, 0]:
		_touch(i, at + Vector2(i * 20, 12), false)
	await process_frame
	check(hits[0] == 0, "three fingers swiping down for a screenshot press nothing")
	_touch(0, at, true)
	await process_frame
	_touch(0, at, false, true)
	await process_frame
	check(hits[0] == 0, "nor does a touch the phone takes over for itself")
	_touch(0, at, true)
	await process_frame
	_touch(0, at, false)
	await process_frame
	check(hits[0] == 1, "a quick tap still presses it")
	layer.free()
	Windowing.phone = was[0]
	Windowing.phone_preview = was[1]


## A finger touching down or lifting; `canceled` is the release Android sends when it takes a touch over for itself.
func _touch(index: int, at: Vector2, down: bool, canceled := false) -> void:
	var t := InputEventScreenTouch.new()
	t.index = index
	t.position = at
	t.pressed = down
	t.canceled = canceled
	Input.parse_input_event(t)


func _drag(index: int, at: Vector2) -> void:
	var d := InputEventScreenDrag.new()
	d.index = index
	d.position = at
	Input.parse_input_event(d)
