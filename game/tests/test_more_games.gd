extends "res://tests/test_case.gd"
## The title's More games list: which of the studio's other games it offers on each store, where their cards lead,
## and the cards themselves on a computer and on a phone.

const MoreGamesPanel := preload("res://scripts/ui/more_games_panel.gd")
const TitleScreen := preload("res://scripts/ui/title_screen.gd")
const SHEET := "res://translations/strings.csv"


## Games of the tests' own, each on only some of the stores, so the tests hold whatever the real file's links become.
func _games() -> Array:
	return [
		{"id": "farmus", "name": "Farmus Maximus", "pitch": "Restore a ruined Roman farm into a grand estate.",
			"icon": "res://assets/more_games/farmus.png", "google_play": "com.slowsunday.farmusmaximus", "app_store": "6840202491", "steam": 480},
		{"id": "fishus", "name": "Fishus Maximus", "pitch": "Fish the Bay of Naples in AD 72.",
			"icon": "res://assets/more_games/fishus.png", "google_play": "com.slowsunday.fishusmaximus", "app_store": "", "steam": 1000},
		{"id": "mosaicus", "name": "Mosaicus Maximus", "pitch": "Design Roman mosaic floors and lay every stone yourself.",
			"icon": "res://assets/more_games/mosaicus.png", "google_play": "", "app_store": "6840202871", "steam": 0},
	]


func _ids(list: Array) -> Array:
	return list.map(func(g): return str(g["id"]))


func test_each_store_links_to_its_own_page() -> void:
	var fishus: Dictionary = _games()[1]
	check(MoreGames.url_for(fishus, "google_play") == "https://play.google.com/store/apps/details?id=com.slowsunday.fishusmaximus", "Google Play links to the game's package")
	check(MoreGames.url_for(_games()[0], "app_store") == "https://apps.apple.com/app/id6840202491", "the App Store links to the game's Apple id")
	check(MoreGames.url_for(fishus, "steam") == "https://store.steampowered.com/app/1000/", "Steam links to the game's store page")
	check(MoreGames.steam_client_url(fishus) == "steam://store/1000", "and the Steam client to its own page")
	check(MoreGames.url_for(fishus, "app_store") == "" and MoreGames.url_for(_games()[2], "google_play") == "" and MoreGames.url_for(_games()[2], "steam") == "",
		"a blank package or Apple id, or a Steam app id of 0, gives no link")


func test_the_game_leaves_itself_out() -> void:
	check(MoreGamesPanel.SELF == "farmus" and "farmus" in _ids(MoreGames.load_games()), "the game knows its own id in more_games.json")
	var play := MoreGames.others(MoreGamesPanel.SELF, "google_play")
	check(_ids(play) == ["fishus", "mosaicus", "legionus"], "on Google Play it offers the other three games: %s" % str(_ids(play)))
	check(play.all(func(g): return str(g["url"]).begins_with("https://play.google.com/")), "each with its Play page")
	check(_ids(MoreGames.others("farmus", "steam", _games())) == ["fishus"], "a game not yet on the store is left out with it")
	check(_ids(MoreGames.others("farmus", "app_store", _games())) == ["mosaicus"], "on every store")


func test_a_card_opens_steam_itself_only_while_steam_runs() -> void:
	var fishus: Dictionary = MoreGames.others("farmus", "steam", _games())[0]
	check(MoreGamesPanel.page_for(fishus, "steam", true) == "steam://store/1000", "with Steam running a card opens the game's page in Steam")
	check(MoreGamesPanel.page_for(fishus, "steam", false) == "https://store.steampowered.com/app/1000/", "without it, the store's web page")
	var phone: Dictionary = MoreGames.others("farmus", "google_play", _games())[0]
	check(MoreGamesPanel.page_for(phone, "google_play", true) == phone["url"], "a phone opens the store's link, which it hands to its store app")


func test_icons_stay_crisp_at_every_interface_scale() -> void:
	for ui in range(1, 9):
		var px := MoreGamesPanel.icon_pixels(ui)
		var whole := px % 256 == 0 or 256 % px == 0
		check(whole and px <= MoreGamesPanel.ICON_ROOM * ui, "at %dx an icon is %d screen pixels, a whole multiple or fraction of 256 that fits" % [ui, px])


func test_the_panel_shows_one_card_per_other_game() -> void:
	var panel: Control = MoreGamesPanel.new()
	panel.games = MoreGames.others("farmus", "google_play")
	root.add_child(panel)
	panel.open()
	await process_frame
	var cards := _cards(panel)
	check(cards.size() == 3, "one card for each other game: %d" % cards.size())
	check(cards.all(func(b: Button) -> bool: return b.has_meta("card")), "each card is one button")
	check(panel.find_child("Card_farmus", true, false) == null, "and none for this game")
	var texts := panel.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	check("Fishus Maximus" in texts and tr("Fish the Bay of Naples in AD 72.") in texts, "each card names its game and gives its pitch")
	check(panel._title.text == "More from Slow Sunday Games", "under the studio's name")
	panel.free()


func test_the_title_offers_more_games_only_when_there_are_some() -> void:
	root.get_node("Saves").enabled = false
	Game.new_game()
	var none: Control = TitleScreen.new()
	none.more_games = []
	root.add_child(none)
	await process_frame
	check(none.find_child("MoreGamesButton", true, false) == null, "with no other game on this store the menu has no More games")
	none.free()
	var title: Control = TitleScreen.new()
	title.more_games = MoreGames.others("farmus", "google_play")
	root.add_child(title)
	await process_frame
	var more: Button = title.find_child("MoreGamesButton", true, false)
	check(more != null and more.text == tr("More games"), "with some it offers them")
	var buttons: Array = title._menu.find_children("*", "Button", true, false)
	check(more != null and buttons.find(more) == buttons.find(_button(title, tr("Settings"))) + 1, "just after Settings")
	if more:
		more.pressed.emit()
		await process_frame
		check(title._more.visible and not title._column.visible and _cards(title._more).size() == 3, "pressing it shows the games in the menu's place")
		check(title.go_back() and not title._more.visible and title._column.visible, "and Escape or the back gesture closes them again")
	title.free()


func test_a_phones_cards_are_a_fingertip_and_fit_its_screen() -> void:
	var was := [Windowing.phone, Windowing.phone_preview, Windowing.safe_top_left, Windowing.safe_bottom_right]
	var locale := TranslationServer.get_locale()
	Windowing.phone = true
	Windowing.phone_preview = true
	# A Pixel 9a held sideways at four screen pixels to the interface pixel, with its camera on the left.
	Windowing.safe_top_left = Vector2(34, 10)
	Windowing.safe_bottom_right = Vector2(10, 10)
	for loc in ["en", "de", "ru", "ja"]:
		TranslationServer.set_locale(loc)
		var screen := Control.new()
		screen.size = Vector2(606, 270)
		screen.theme = UiTheme.build()
		root.add_child(screen)
		var panel: Control = MoreGamesPanel.new()
		panel.games = MoreGames.others("farmus", "google_play")
		screen.add_child(panel)
		panel.open()
		for i in 3:
			await process_frame
		var cards := _cards(panel)
		var finger := Windowing.touch_px()
		check(cards.size() == 3 and cards.all(func(b: Button) -> bool: return b.size.x >= finger and b.size.y >= finger), "in %s every card is at least a fingertip (%d)" % [loc, finger])
		check(cards.size() == 3 and cards[0].size == cards[1].size and cards[1].size == cards[2].size and cards[0].position.y == cards[2].position.y,
			"in %s the cards stand side by side at one size" % loc)
		check(panel._scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED and Rect2(Vector2.ZERO, screen.size).encloses(panel.get_rect()),
			"in %s the whole list shows at once (%s in %s)" % [loc, panel.get_rect(), screen.size])
		screen.free()
	TranslationServer.set_locale(locale)
	Windowing.phone = was[0]
	Windowing.phone_preview = was[1]
	Windowing.safe_top_left = was[2]
	Windowing.safe_bottom_right = was[3]


func test_every_language_has_every_pitch() -> void:
	if not FileAccess.file_exists(SHEET):
		return
	var f := FileAccess.open(SHEET, FileAccess.READ)
	var width := f.get_csv_line().size()
	var rows := {}
	while not f.eof_reached():
		var line := f.get_csv_line()
		if line.size() == width:
			rows[line[0]] = line
	var wanted: Array = MoreGames.load_games().map(func(g): return str(g["pitch"])) + ["More games", "More from Slow Sunday Games"]
	var missing := wanted.filter(func(s: String) -> bool: return not rows.has(s) or Array(rows[s]).any(func(t: String) -> bool: return t.strip_edges() == ""))
	check(missing.is_empty(), "every pitch and heading of the list is translated in every language (missing %s)" % str(missing))


func _cards(panel: Node) -> Array:
	return panel.find_children("Card_*", "Button", true, false)


func _button(parent: Node, text: String) -> Button:
	for b in parent.find_children("*", "Button", true, false):
		if b.text == text:
			return b
	return null
