extends CanvasLayer
## The interface over the estate: the farm's numbers, the zone bar, the windows, messages, tips and the debug panel.

signal zone_chosen(zone_id: String)
signal town_requested
signal house_requested
## The strip's controls ask the estate to look one zone along, -1 to the left and 1 to the right.
signal strip_pan_requested(step: int)

const WindowPanel := preload("res://scripts/ui/window_panel.gd")
const TitleScreen := preload("res://scripts/ui/title_screen.gd")
const BuildingPanel := preload("res://scripts/ui/building_panel.gd")
const StorePanel := preload("res://scripts/ui/store_panel.gd")
const HelpersPanel := preload("res://scripts/ui/helpers_panel.gd")
const JournalPanel := preload("res://scripts/ui/journal_panel.gd")
const SettingsPanel := preload("res://scripts/ui/settings_panel.gd")
const UpgradesPanel := preload("res://scripts/ui/upgrades_panel.gd")
const CompanionsPanel := preload("res://scripts/ui/companions_panel.gd")
const AchievementPopup := preload("res://scripts/ui/achievement_popup.gd")
const UncleGuide := preload("res://scripts/ui/uncle_guide.gd")
const StripControls := preload("res://scripts/ui/strip_controls.gd")
## The id the building panel uses for the farmhouse.
const VILLA := "villa"
## Lavender varieties share one icon, so each seed slot is tinted towards its flower colour.
const SEED_TINTS := {"lavender_violet": Color(0.82, 0.62, 1.0), "lavender_bluegrey": Color(0.72, 0.84, 1.0), "lavender_white": Color(1.15, 1.15, 1.15)}
## Bedtime: the sleep button shows from evening until shortly before dawn, and sleeping runs on until this morning hour.
const SLEEP_FROM := 19.5
const WAKE_AT := 6.5
const SHORT_ZONES := {"grove": "Grove", "home": "Farm", "yard": "Yard", "vineyard": "Vines", "pasture": "Pasture"}

var _root: Control
var _coins: Label
## Aurei on a row of their own, so the panel stays narrow enough to keep clear of the zone bar however rich the farm.
var _aurei: Label
var _storage: Label
var _cart: Label
var _calendar: Label
## The tool in hand: "harvest", "seed" (the seed is Game.selected_seed) or "dig".
var tool := "harvest"
var _toolbar: PanelContainer
## The title screen while it is showing.
var _title: Control
var _tool_row: HBoxContainer
var _tool_buttons := {}
## On a phone the tools fold into one button in the bottom-left corner, so the toolbar never covers the plots and the cart.
var _tool_corner: Button
var _tools_open := false
var _seed_name: Label
var _tool_signature := ""
var _sleep_button: Button
## Seconds since the farmer went to sleep, or below zero while awake.
var _slept := -1.0
var _info: Label
var _toast: Label
var _toast_tween: Tween
var _toast_queue: Array = []
var _update_card: PanelContainer
var _update_text: Label
var _update_button: Button
var _update_closed := false
## The waiting messages that are news rather than an answer to the player, which wait while a window or card is open.
var _queued_news := {}
## The waiting messages that may still be shown once the title screen is up, which only the store's answers are.
var _queued_over_title := {}
var _achievements: Control
## The achievements that are happy moments to ask Google Play for a rating, and the moment each one asks for.
const REVIEW_MOMENTS := {"first_building": "first_building", "all_festivals": "year_of_feasts"}
## How long the screen must stay calm before the rating card is asked for.
const REVIEW_CALM := 3.0
## The rating moment earned and waiting for a calm screen, and how long the screen has been calm.
var _review_due := ""
var _review_calm := 0.0
var _uncle: Control
## Something Uncle Marcus has to say outside the tutorial, such as the coins he gives a stranded farm, as an id and text.
var _notice := {}
## The tutorial step he was last on, so finishing one that has a word of praise brings that praise first.
var _last_step := {}
var _tip: Label
var _debug: PanelContainer
var _stats_panel: PanelContainer
var _buttons: VBoxContainer
var _compact: PanelContainer
var _strip_controls: PanelContainer
var _compact_label: Label
var _compact_market: Button
var _zone_bar: HBoxContainer
var _zone_buttons := {}
var _windows: Array = []
var _building: WindowPanel
var _store: WindowPanel
var _helpers: WindowPanel
var _journal: WindowPanel
var _settings: WindowPanel
var _upgrades: WindowPanel
var _companions: WindowPanel
## The summary of time away on screen, and what it adds up to, so a second catch-up joins it rather than stacking another.
var _away: PanelContainer
var _away_summary := {}
## Cards in the middle of the screen that wait for their one button, such as the summary of time away.
var _cards: Array = []
## Set while Start has handed a gamepad the interface's own buttons on the estate.
var _bar_armed := false
## Time until the panels' numbers are read again.
var _text_wait := 0.0
## Store pictures turn off the numbers that rise over the estate, which a still picture would catch half faded.
var float_texts := true
## The title screen's button that opened a window over it, which takes the focus back when the window closes.
var _title_focus := {}
var _debug_layer: CanvasLayer
## The thank-you for buying the full game, which covers the whole screen while it shows.
var _thanks: CanvasLayer


func _ready() -> void:
	# Above the scene, the firefly glow and the weather.
	layer = 10
	_root = Control.new()
	# Clicks on empty parts of the interface pass through to the farm.
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UiTheme.build()
	add_child(_root)
	Windowing.view_changed.connect(_fit)
	_fit()
	KeyNav.wanted.connect(_on_key_nav)

	_stats_panel = PanelContainer.new()
	_stats_panel.position = Vector2(4, 4)
	_root.add_child(_stats_panel)
	var col := Ui.column(_stats_panel)
	_coins = Ui.label(col)
	_aurei = Ui.label(col)
	_storage = Ui.label(col)
	_cart = Ui.label(col)
	_calendar = Ui.label(col)
	_sleep_button = Ui.button(col, tr("Sleep until morning"), _start_sleep)

	_buttons = VBoxContainer.new()
	_root.add_child(_buttons)
	# Anchored to the top-right corner and growing leftwards.
	_buttons.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_buttons.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_buttons.offset_top = 4
	_buttons.offset_right = -4
	_top_button(_buttons, "Upgrades", load("res://assets/sprites/icons/ui/upgrades.png"), func(): _open(_upgrades))
	_top_button(_buttons, "Storehouse", load("res://assets/sprites/icons/ui/storehouse.png"), func(): _open(_store))
	_top_button(_buttons, "Helpers", load("res://assets/sprites/icons/ui/helpers.png"), func(): _open(_helpers))
	var journal := _top_button(_buttons, "Journal", load("res://assets/sprites/icons/ui/journal.png"), func(): _open(_journal))
	# The gamepad's journal button is pictured in the corner of the journal's own button, outside its frame.
	Ui.pad_glyph(journal, JOY_BUTTON_Y).position = Vector2(-8, 11)
	_top_button(_buttons, "Settings", load("res://assets/sprites/icons/ui/settings.png"), func(): _open(_settings))
	var house: Texture2D = load("res://assets/sprites/icons/ui/title.png")
	var home := _top_button(_buttons, "Save and go back to the title", house, back_to_title)
	home.name = "TitleButton"

	_info = Ui.label(_root, "", true)
	_info.visible = false
	_tip = Ui.label(_root, "", true)
	_toast = Ui.label(_root, "", true)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# A dark band behind the message keeps it readable over the bright sky and over a window's parchment alike.
	var band := StyleBoxFlat.new()
	band.bg_color = Color(0.2, 0.12, 0.12, 0.78)
	band.content_margin_left = 6
	band.content_margin_right = 6
	band.content_margin_top = 2
	band.content_margin_bottom = 2
	_toast.add_theme_stylebox_override("normal", band)
	# Drawn over the windows, so a message about one is never hidden behind it.
	_toast.z_index = 1
	_toast.modulate.a = 0.0
	_build_update_card()

	_build_zone_bar()
	_building = _add_window(BuildingPanel.new("Building"))
	_store = _add_window(StorePanel.new())
	_helpers = _add_window(HelpersPanel.new())
	_journal = _add_window(JournalPanel.new())
	_settings = _add_window(SettingsPanel.new())
	_upgrades = _add_window(UpgradesPanel.new())
	_companions = _add_window(CompanionsPanel.new())
	add_to_group("hud")
	_build_compact()
	_strip_controls = StripControls.new()
	_strip_controls.pan_requested.connect(func(step): strip_pan_requested.emit(step))
	_strip_controls.visible = false
	_root.add_child(_strip_controls)
	_build_toolbar()
	_build_debug()
	_uncle = UncleGuide.new()
	_root.add_child(_uncle)
	_achievements = AchievementPopup.new()
	_achievements.below = _buttons
	_achievements.clear_of = [_zone_bar]
	_achievements.window_open = _covered
	_root.add_child(_achievements)
	_fit()
	visibility_changed.connect(_hold_news)
	Settings.changed.connect(_apply_text_size)
	_apply_text_size()
	Game.message.connect(func(text): toast(tr(text)); Audio.play("nope", -6.0))
	Game.storage_full.connect(func(): toast(tr("The storehouse and the cart are full: send the cart to market")))
	Game.caught_up.connect(_on_caught_up)
	Game.achievement_unlocked.connect(_on_achievement)
	Game.achievement_unlocked.connect(_note_review_moment)
	Game.discovered.connect(_on_discovered)
	Game.festival_started.connect(_on_festival)
	Game.news.connect(func(text): news(tr(text)))
	Game.season_changed.connect(func(_s): news(tr("%s has come to the estate") % tr(Game.calendar.season_name())))
	Game.dog_found.connect(func(_id, text): news(tr(text)))
	Game.rescued.connect(func(gift):
		_notice = {"id": "rescue_%d" % Time.get_ticks_msec(), "text": tr("Here are %d sestertii to start again, my dear heir. Plant something, and mind the shovel!") % gift}
		Audio.play("coins"))
	Game.planted.connect(func(_i): _notice = {})
	Game.blessing_started.connect(func(god): Audio.play("shrine_bell"); toast(tr("%s blesses the estate") % tr(String(Game.gods()[god]["name"]))))
	Game.helper_hired.connect(func(id): toast(tr("%s has joined the household") % tr(String(Game.helper_info(id).get("name", "")))))
	Game.helper_trained.connect(func(id, level): toast(tr("%s is now level %d") % [tr(String(Game.helper_info(id).get("name", ""))), level]))
	Game.order_added.connect(func(): news(tr("A new request is pinned to the market's notice board")))
	FullGame.finished.connect(_on_store_result)
	if _wants_title():
		_show_title()
	else:
		_after_title()


## The title screen opens once when the game starts normally; runs started with development flags, the desktop strip
## and players who turned it off go straight to the farm.
func _wants_title() -> bool:
	if Saves.title_done or Windowing.strip:
		return false
	# A start just after an update opens where the player was, which is the title only if they were on it.
	if Updater.resuming():
		return str(Updater.peek_resume().get("screen", "")) == "title"
	var args := OS.get_cmdline_user_args()
	return "--title" in args or Dev.get_arg("screen") == "title" or (args.is_empty() and Settings.show_title)


func _show_title() -> void:
	_title = TitleScreen.new()
	_title.open_window = open_window
	_root.add_child(_title)
	# Behind the windows, so the settings open over it.
	_root.move_child(_title, 0)
	_hold_news()
	_title.closed.connect(func():
		_title = null
		_hold_news()
		_after_title())


## Achievement cards and messages wait while the interface is hidden, in the market or the farmhouse, then play in order.
func _hold_news() -> void:
	_achievements.hold = _title != null or not visible
	_next_toast()


## Saves the farm and lays the title screen over it again, where the farm list can switch to another farm.
func back_to_title() -> void:
	Saves.save_game()
	# A language change or deleting this farm reloads the scene, which must open on the title again.
	Saves.title_done = false
	close_windows()
	if _title == null:
		_show_title()


func title_open() -> bool:
	return _title != null


## A phone's back gesture on the title asks whether to quit rather than closing the game at once.
func ask_quit() -> void:
	if _title:
		_title.ask_quit()


## True while the title screen covers the estate, so clicks and keys leave the farm alone.
func modal_open() -> bool:
	return _title != null


## Once the farm is on screen: on a new farm, or one left before its pets were chosen, the player chooses their dog
## and cat, after which Uncle Marcus welcomes them; otherwise, what happened while the player was away.
func _after_title() -> void:
	# A farmer who already has harvests behind them was welcomed long ago.
	if not Game.intro_seen and int(Game.stats.get("harvested", 0)) > 0:
		Game.intro_seen = true
	if not Game.intro_seen or not Game.pets_chosen:
		Game.intro_seen = true
		Saves.save_game()
		_choose_pets()
	elif not Saves.pending_summary.is_empty() or not _away_summary.is_empty():
		_show_away(Saves.pending_summary)
		Saves.pending_summary = {}


func _process(delta: float) -> void:
	_update_sleep(delta)
	_place_info()
	var in_strip := Windowing.strip
	# The title screen stands alone over the estate, without the farm's own panels.
	var titled := _title != null
	# A window fills a phone's short screen, so the panels round its edges would only peek out from behind it.
	var covered := Windowing.phone and _any_window()
	_stats_panel.visible = not in_strip and not titled and not covered
	_buttons.visible = not in_strip and not titled and not covered
	_zone_bar.visible = not in_strip and not titled and not covered
	_compact.visible = in_strip
	# The title screen waits behind the strip, which offers only the way back to it.
	for card in _open_cards():
		card.visible = not titled or card.has_meta("over_title")
	if titled:
		_title.visible = not in_strip and not covered
		if not _any_window():
			Ui.pad_focus(_title, _title_focus)
	elif visible and not _any_window() and not _open_cards().is_empty():
		Ui.pad_focus(_cards.back())
	if _bar_armed and not _bar_focused():
		_pad_bar(false)
	if _compact_market.visible == titled:
		_compact_label.visible = not titled
		_compact_market.visible = not titled
		_compact.reset_size()
	# The strip may not be made narrower than its two bars side by side, with a little room between them.
	Windowing.strip_min_width = int((_compact.size.x + _strip_controls.size.x + 24.0) * Windowing.ui_scale)
	if in_strip:
		for w in _windows:
			w.visible = false
	_text_wait -= delta
	if _text_wait <= 0.0:
		# The numbers are read ten times a second, which looks the same as every frame and costs a phone far less.
		_text_wait = 0.1
		_update_texts()
	# The panel shrinks back as its numbers do, and the zone bar moves right only if the panel would reach it.
	_stats_panel.reset_size()
	var centred := roundf((_root.size.x - _zone_bar.size.x) / 2.0)
	_zone_bar.position.x = maxf(centred, _stats_panel.get_rect().end.x + 4) if _stats_panel.visible else centred
	_next_toast()
	_update_review(delta)
	_update_toolbar()
	_update_tip()


func _update_texts() -> void:
	_compact_label.text = "%d   %d/%d" % [Game.coins, Game.stored_total(), Game.holding_capacity()]
	_coins.text = tr("Sestertii  %d") % Game.coins
	_aurei.text = tr("Aurei  %d") % Game.aureus
	_aurei.visible = Game.aureus > 0
	_storage.text = tr("Storehouse  %d / %d") % [Game.in_storehouse(), Game.storage_capacity()]
	if Game.cart["away"]:
		_cart.text = tr("Trader back in  %s") % Ui.duration(float(Game.cart["time_left"]))
	elif Game.helpers.has("trader"):
		_cart.text = tr("Trader's cart  %d / %d") % [Game.on_cart(), Game.cart_capacity()]
	else:
		_cart.text = tr("Cart  %d / %d") % [Game.on_cart(), Game.cart_capacity()]
	# The farm's own running day count leads, the number players share; the weather is left to the sky to show.
	var cal := "%s   %s" % [tr("Day %d") % (Game.calendar.day + 1), tr(Game.calendar.season_name())]
	var festival: Dictionary = Game.calendar.festival()
	if not festival.is_empty():
		cal += "  " + tr(String(festival["name"]))
	if not Game.blessing.is_empty():
		cal += "\n" + tr("Blessing of %s") % tr(String(Game.gods()[Game.blessing["god"]]["name"]))
	_calendar.text = cal


## The interface is drawn at its own whole-number scale, laid out in the window's size divided by that scale.
func _fit() -> void:
	scale = Vector2(Windowing.ui_scale, Windowing.ui_scale)
	_root.position = Vector2.ZERO
	_root.size = (get_viewport().get_visible_rect().size / Windowing.ui_scale).floor()
	# On a phone the corner panels move in, clear of the rounded corners and the camera.
	if _buttons:
		_stats_panel.position = Vector2(4, 4) + Windowing.safe_top_left
		_buttons.offset_top = 4 + Windowing.safe_top_left.y
		_buttons.offset_right = -4 - Windowing.safe_bottom_right.x
	if _zone_bar:
		_zone_bar.offset_top = 4 + Windowing.safe_top_left.y
	if _debug_layer:
		_debug_layer.scale = scale
	if is_instance_valid(_thanks):
		_thanks.scale = scale
		(_thanks.get_child(0) as Control).size = _root.size


## Everything of the interface showing over the strip: its bars, a message, a speech bubble or a window such as the
## summary of time away. On Windows the outline that lets clicks through the see-through strip also cuts away what is
## drawn outside it, so all of these must be inside it.
func strip_bar_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	var whole := Rect2(Vector2.ZERO, _root.size)
	for child in _root.get_children():
		var c := child as Control
		if c == null or not c.is_visible_in_tree() or c.modulate.a < 0.01:
			continue
		var r := c.get_global_rect()
		# A full-screen layer, such as the title screen's, is not a piece of interface floating over the farm.
		if r.has_area() and not r.encloses(whole):
			rects.append(r)
	# The achievement cards' layer covers the screen, but the card sliding along it is interface over the farm.
	var card: Rect2 = _achievements.card_rect()
	if card.has_area():
		rects.append(card)
	return rects


## True while a window, a card waiting for its button or the interface's own buttons have the gamepad, so the estate
## leaves the d-pad and the A button to them.
func window_open() -> bool:
	return _any_window() or not _open_cards().is_empty() or (_bar_armed and _bar_focused())


func _any_window() -> bool:
	for w in _windows:
		if w.visible:
			return true
	return false


func _open_cards() -> Array:
	_cards = _cards.filter(func(c): return is_instance_valid(c) and not c.is_queued_for_deletion())
	return _cards


## The interface's own buttons on the estate, which a gamepad reaches with Start: the toolbar, the windows' buttons,
## the zone bar, the sleep button and Uncle Marcus's buttons.
func _bar_buttons() -> Array:
	var all: Array = [_sleep_button]
	for row in [_tool_row, _buttons, _zone_bar]:
		all.append_array(row.get_children().filter(func(c): return c is Button))
	all.append_array(_uncle.find_children("*", "Button", true, false))
	return all


func _bar_focused() -> bool:
	var f := get_viewport().gui_get_focus_owner()
	return f != null and f in _bar_buttons()


## Start hands a gamepad the interface's buttons, starting from the tool in hand, and Start or B hands it back to the estate.
func _pad_bar(on: bool) -> void:
	if not on and _bar_focused():
		get_viewport().gui_release_focus()
	_bar_armed = on
	_update_toolbar()
	for b in _bar_buttons():
		b.focus_mode = Control.FOCUS_ALL if on else Control.FOCUS_NONE
	if on:
		var current := "seed:" + Game.selected_seed if tool == "seed" else tool
		var start: Button = _tool_buttons.get(current, _tool_buttons.values()[0])
		start.grab_focus()


## The keyboard reaches the newest window first, then the title, then a card waiting for its button; on the farm Tab
## hands it the toolbar, as Start does a gamepad, while the arrow keys keep moving over the estate.
func _on_key_nav(event: InputEvent) -> void:
	var had := get_viewport().gui_get_focus_owner() != null
	var target: Control = null
	for w in _windows:
		if w.visible:
			target = w
	if target == null and _title != null and _title.visible:
		target = _title
	if target == null and not _open_cards().is_empty():
		target = _cards.back()
	if target != null:
		Ui.pad_focus(target)
	elif visible and not Windowing.strip and not had and (event.is_action_pressed("ui_focus_next") or event.is_action_pressed("ui_focus_prev")):
		_pad_bar(true)
	else:
		return
	if not had and get_viewport().gui_get_focus_owner() != null:
		get_viewport().set_input_as_handled()


func close_windows() -> bool:
	var any := false
	for w in _windows:
		if w.visible:
			w.close()
			any = true
	return any


func show_building(id: String) -> void:
	_building.id = id
	# Uncle Marcus's advice to look at the house is followed once its window has been opened.
	if id == VILLA:
		Game.add_stat("villa_viewed", 1)
	if _building.visible:
		_building.open()
	else:
		_open(_building)


## Opens the journal at one entry, such as "item:lavender", on its section's page.
func show_journal_entry(id: String) -> void:
	var sections := {"crop": "Crops", "item": "Goods", "building": "Buildings", "helper": "Helpers", "animal": "Animals", "find": "Finds",
		"sighting": "Sightings", "festival": "Festivals", "milestone": "Milestones", "achievement": "Achievements"}
	_journal.section = sections.get(id.get_slice(":", 0), "Crops")
	_journal.selected = id
	_journal.refresh()


## Steps inside the farmhouse, from its window.
func request_house() -> void:
	close_windows()
	house_requested.emit()


func open_window(name: String) -> void:
	var w: WindowPanel = _named_windows().get(name)
	if _title:
		_title_focus = Ui.focus_hint(_title)
	if w and not w.visible:
		_open(w)


func _named_windows() -> Dictionary:
	return {"store": _store, "helpers": _helpers, "journal": _journal, "settings": _settings, "upgrades": _upgrades, "companions": _companions}


## The open window by the name open_window() takes, or "building:" and the building's id, or "" with none open.
func open_window_name() -> String:
	var named := _named_windows()
	for name in named:
		if named[name].visible:
			return name
	return "building:" + _building.id if _building.visible else ""


## The card under the farm's panel offering a downloaded update, or a link to a newer version this copy cannot install
## in place; closing it leaves a downloaded update to install when the game is closed. --update-card shows it with a
## pretend update, and --update-card=out as a link.
func _build_update_card() -> void:
	_update_card = PanelContainer.new()
	_update_card.visible = false
	_root.add_child(_update_card)
	var col := Ui.column(_update_card)
	var top := Ui.row(col)
	_update_text = Ui.label(top)
	_update_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Ui.close_button(top, func() -> void:
		_update_closed = true
		_update_card.visible = false)
	_update_button = Ui.button(col, "", _on_update_pressed)
	_stats_panel.resized.connect(_place_update_card)
	_stats_panel.visibility_changed.connect(_place_update_card)
	Windowing.view_changed.connect(_show_update_card)
	Updater.update_ready.connect(func(_version: String) -> void:
		_update_closed = false
		_show_update_card())
	Updater.update_available.connect(func(_version: String, _page: String) -> void: _show_update_card())
	_show_update_card()


func _show_update_card() -> void:
	var ready_version := Updater.ready_version
	var out := Updater.available_version
	if Dev.has("update-card"):
		if Dev.get_arg("update-card") == "out":
			out = "1.0.1"
		else:
			ready_version = "1.0.1"
	_update_card.visible = (ready_version != "" or out != "") and not _update_closed and not Windowing.strip
	if not _update_card.visible:
		return
	_update_text.text = tr("Version %s is ready") % ready_version if ready_version != "" else tr("Version %s is out") % out
	_update_button.text = tr("Update & restart") if ready_version != "" else tr("Download")
	_update_button.disabled = false
	_place_update_card()


## Under the farm's panel, or in its corner while the title screen hides it.
func _place_update_card() -> void:
	_update_card.reset_size()
	_update_card.position = _stats_panel.position
	if _stats_panel.visible:
		_update_card.position.y = _stats_panel.get_rect().end.y + 4


func _on_update_pressed() -> void:
	if Updater.ready_version == "":
		if Updater.available_page != "":
			OS.shell_open(Updater.available_page)
		_update_closed = true
		_update_card.visible = false
		return
	_update_button.disabled = true
	if not Updater.install_and_restart():
		_update_closed = true
		_update_card.visible = false
		toast(tr("The update will try again when you close the game"))


## Highlights the zone the camera is looking at in the zone bar.
func set_zone(zone_id: String) -> void:
	for id in _zone_buttons:
		_zone_buttons[id].button_pressed = id == zone_id


## Hover text for what is under the pointer on the estate.
func set_info(text: String) -> void:
	_info.visible = text != ""
	_info.text = text
	_place_info()


func info_showing() -> bool:
	return _info.visible


## The hover text sits just above the pointer, so it never hides the plants along the bottom of the field.
func _place_info() -> void:
	if not _info.visible:
		return
	var at := get_viewport().get_mouse_position() / Windowing.ui_scale
	var size := _info.get_minimum_size()
	_info.position = (at + Vector2(8, -size.y - 6)).clamp(Vector2(2, 2), _root.size - size - Vector2(2, 2)).round()


## A message that answers something the player just did, such as a price they cannot pay; it shows at once.
func toast(text: String, over_title := false, is_news := false) -> void:
	# Messages from the farm loading behind the title screen are not news to the player yet.
	if _title != null and not over_title:
		return
	# Messages that arrive together wait their turn; a long wait keeps the newest four, a repeated one moving to the back.
	if not visible or (_toast_tween and _toast_tween.is_running() and _toast.text != text) or (is_news and _covered()):
		_toast_queue.erase(text)
		_toast_queue.append(text)
		if is_news:
			_queued_news[text] = true
		if over_title:
			_queued_over_title[text] = true
		if _toast_queue.size() > 4:
			var dropped := String(_toast_queue.pop_front())
			_queued_news.erase(dropped)
			_queued_over_title.erase(dropped)
		return
	_show_toast(text)


## News the player did not ask for, such as a new journal page, which waits until no window or card is open.
func news(text: String) -> void:
	toast(text, false, true)


## Uncle Marcus counts as covered: his advice is being read, and news slid in over it talks across the tutorial.
func _covered() -> bool:
	return _any_window() or not _open_cards().is_empty() or _uncle.visible


## Shows the next waiting message once the last has gone: an answer to the player at once, news once nothing is open.
func _next_toast() -> void:
	if not visible or (_toast_tween and _toast_tween.is_running()):
		return
	for text in _toast_queue:
		if _queued_news.has(text) and _covered():
			continue
		# Going back to the title leaves the farm's messages behind: only the store still has something to say there.
		if _title != null and not _queued_over_title.has(text):
			continue
		_toast_queue.erase(text)
		_queued_news.erase(text)
		_queued_over_title.erase(text)
		_show_toast(text)
		return


func _show_toast(text: String) -> void:
	_toast.text = text
	if _toast_tween:
		_toast_tween.kill()
	_toast.modulate.a = 1.0
	var view := _root.size
	var left := Windowing.safe_top_left.x
	# The message keeps clear of the buttons down the right-hand side, and below the farm's panel when that reaches down to it.
	var right := view.x - Windowing.safe_bottom_right.x
	if _buttons.visible:
		right = minf(right, _buttons.get_rect().position.x - 4)
	var tall := _fit_toast(right - left - 16, true)
	# Players watch the fields along the bottom, so the message stands out in the middle of the screen, not at its top.
	_toast.position = Vector2(roundf(left + (right - left - _toast_size().x) / 2.0), roundf(view.y * 0.45 - tall / 2.0))
	if _stats_panel.visible and Rect2(_toast.position, _toast_size()).intersects(_stats_panel.get_rect()):
		_toast.position.y = _stats_panel.get_rect().end.y + 4
	# Over an open window the message sits just above it or below it, and when neither has room, as on a phone, over its
	# heading beside the close button, so it never hides the window's buttons.
	for w in _windows:
		if w.visible:
			var clear := (_zone_bar.position.y + _zone_bar.size.y if _zone_bar.visible else Windowing.safe_top_left.y) + 2
			var bottom := view.y - Windowing.safe_bottom_right.y - 2
			if w.position.y - tall - 3 >= clear:
				_toast.position.y = w.position.y - tall - 3
			elif w.position.y + w.size.y + 3 + tall <= bottom:
				_toast.position.y = w.position.y + w.size.y + 3
			else:
				var heading: Rect2 = w._title.get_global_rect()
				var row: Rect2 = (w._title.get_parent() as Control).get_global_rect()
				# Drawn smaller when it would not fit the heading on one line at its usual size.
				tall = _fit_toast(heading.size.x, _toast_width(true) <= heading.size.x)
				_toast.position = Vector2(roundf(heading.position.x + (heading.size.x - _toast_size().x) / 2.0), roundf(row.get_center().y - tall / 2.0))
			break
	_toast_tween = create_tween()
	_toast_tween.tween_interval(1.8)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.6)
	_toast_tween.tween_callback(_next_toast)


## A speech bubble above someone on the estate, which stays over them; spot returns where it points, in estate pixels
## relative to the view's corner.
func say(spot: Callable, text: String) -> void:
	var on_screen := func() -> Vector2: return (spot.call() * Windowing.zoom / Windowing.ui_scale).round()
	Ui.speech(_root, on_screen.call(), text, on_screen)


## Text that floats up from a spot on screen; pos is in estate pixels relative to the view's corner.
func float_text(pos: Vector2, text: String) -> void:
	if not float_texts:
		return
	var l := Ui.label(_root, text, true)
	pos = (pos * Windowing.zoom / Windowing.ui_scale).round()
	l.position = pos
	var t := create_tween().set_parallel()
	t.tween_property(l, "position:y", pos.y - 12, 0.9)
	t.tween_property(l, "modulate:a", 0.0, 0.9).set_delay(0.3)
	t.chain().tween_callback(l.queue_free)


## Opens Settings, which carries the game's version. The About item in macOS's app menu comes here.
func open_settings() -> void:
	if not _settings.visible:
		_open(_settings)


func _open(w: WindowPanel) -> void:
	var was_open := w.visible
	for other in _windows:
		if other != w:
			other.visible = false
	if was_open:
		w.close()
	else:
		if w == _journal:
			Audio.play("page_turn")
		w.open()


func _add_window(w: WindowPanel) -> WindowPanel:
	_root.add_child(w)
	_windows.append(w)
	return w


func _apply_text_size() -> void:
	for l in [_info, _tip]:
		l.add_theme_font_size_override("font_size", UiTheme.text_size() * (2 if Settings.large_text else 1))
	_toast.add_theme_font_size_override("font_size", UiTheme.text_size())


## Messages are drawn about 1.4 times the size of the rest of the interface, so one is noticed wherever the player is
## looking; the smaller size is for a message squeezed into a window's heading.
func _toast_scale(big: bool) -> float:
	var usual := Windowing.ui_scale * (2 if Settings.large_text else 1)
	if not big:
		return float(usual) / Windowing.ui_scale
	# Each of the font's pixels covers a whole number of screen pixels, so the letters stay crisp.
	return float(maxi(usual + 1, roundi(usual * 1.4))) / Windowing.ui_scale


## The message's band as it is drawn, in interface pixels.
func _toast_size() -> Vector2:
	return _toast.size * _toast.scale


## The message's width on one line at the big or the small size.
func _toast_width(big: bool) -> float:
	_toast.scale = Vector2.ONE * _toast_scale(big)
	_toast.autowrap_mode = TextServer.AUTOWRAP_OFF
	# Two pixels to spare keep a centred line on whole pixels.
	return (_toast.get_minimum_size().x + 2) * _toast.scale.x


## Sizes the message's band to its words at the big or small size, wrapping within `room`; returns its height.
func _fit_toast(room: float, big: bool) -> float:
	var width := minf(_toast_width(big), room) / _toast.scale.x
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast.size = Vector2(width, 0)
	var tall := _toast.get_minimum_size().y
	_toast.size = Vector2(width, tall)
	return tall * _toast.scale.y


## Uncle Marcus gives the next piece of advice once the farm is settled in: after the choice of pets,
## and never over the title screen or the strip. When every step is done he says goodbye, once. At any time, even
## after the tutorial, he comes back when the farm is short of money: with coins if it has no way to earn, or with
## a word to sell what is in the storehouse first. A step with praise, such as restoring the farmhouse, earns that
## praise before his next advice.
func _update_tip() -> void:
	_tip.visible = false
	_uncle.position = Vector2.ZERO
	var settled := not Windowing.strip and _title == null and Game.pets_chosen
	var ready := settled and Settings.show_tutorial
	# He steps aside while a window is open, so his advice never covers it, and returns without sliding in again.
	if settled and _any_window():
		_uncle.visible = false
		return
	if not _notice.is_empty() and _uncle.dismissed() == String(_notice["id"]):
		_notice = {}
	var step: Dictionary = Game.journal.tutorial_step() if ready else {}
	if ready and step != _last_step:
		if _last_step.has("praise") and Game.journal.met(_last_step["done"]):
			_notice = {"id": "praise " + String(_last_step["id"]), "text": tr(String(_last_step["praise"]))}
		_last_step = step
	var notice := _notice
	if notice.is_empty() and ready and Game.short_of_seed() and Game.stored_total() > 0 and not Game.cart["away"]:
		notice = {"id": "sell_first", "text": tr("Your purse is empty, but the storehouse is not. Send the cart to market, then plant again.")}
	if settled and not notice.is_empty():
		_uncle.show_advice(String(notice["id"]), String(notice["text"]))
		return
	if not step.is_empty():
		Game.stats["guide_seen"] = 1
		_uncle.show_advice(String(step["id"]), tr(String(step["text"])), true)
	elif ready and int(Game.stats.get("guide_seen", 0)) == 1:
		# The goodbye stays a while, then he is gone for good.
		if _uncle.showing() != "farewell":
			_uncle.show_advice("farewell", tr(String(Data.get_value("tutorial_farewell", ""))))
			get_tree().create_timer(14.0).timeout.connect(func(): Game.stats["guide_seen"] = 2)
	else:
		_uncle.show_advice("", "")


func _on_discovered(id: String) -> void:
	var kind := id.get_slice(":", 0)
	if kind in ["quality", "item", "building", "helper", "crop", "festival"]:
		return
	for e in Game.journal.catalogue():
		if e["id"] == id:
			news(tr("New in the journal: %s") % tr(String(e["name"])))
			return


func _on_festival(id: String) -> void:
	for f in Data.get_value("calendar.festivals", []):
		if f["id"] == id:
			news(tr("%s! %s") % [tr(String(f["name"])), tr(String(f.get("about", "")))])


func _build_zone_bar() -> void:
	_zone_bar = HBoxContainer.new()
	_root.add_child(_zone_bar)
	Ui.pad_glyph(_zone_bar, JOY_BUTTON_LEFT_SHOULDER)
	for z in Game.zones():
		var id: String = z["id"]
		var b := Ui.button(_zone_bar, tr(SHORT_ZONES.get(id, id)), func(): zone_chosen.emit(id))
		b.toggle_mode = true
		_zone_buttons[id] = b
	Ui.pad_glyph(_zone_bar, JOY_BUTTON_RIGHT_SHOULDER)
	_zone_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_zone_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_zone_bar.offset_top = 4


## On a new farm the player names the dog and cat; however the window goes away, even hidden by another, the pets then come home.
func _choose_pets() -> void:
	_open(_companions)
	_companions.visibility_changed.connect(_pets_chosen)


## Once the pets are home the uncle can start with his advice.
func _pets_chosen() -> void:
	if _companions.visible:
		return
	_companions.visibility_changed.disconnect(_pets_chosen)
	if not Game.pets_chosen:
		Game.pets_chosen = true
		Game.pets_changed.emit()
	_update_tip()


## Remembers that the player has just earned an achievement worth a rating request, which waits for a calm screen.
func _note_review_moment(a: Dictionary) -> void:
	if REVIEW_MOMENTS.has(String(a.get("id", ""))):
		_review_due = REVIEW_MOMENTS[String(a["id"])]
		_review_calm = 0.0


## Nothing is on the screen that the player is reading or choosing: no window, card, advice, message, achievement,
## thank-you or update notice, no title or strip, and not while the farmer sleeps.
func _review_is_calm() -> bool:
	var update_up := _update_card != null and _update_card.visible
	return visible and _title == null and not Windowing.strip and _slept < 0.0 and not _covered() and _toast_queue.is_empty() \
			and not (_toast_tween and _toast_tween.is_running()) and _achievements.idle() and not is_instance_valid(_thanks) \
			and not update_up


## Asks for the rating once the screen has stayed calm for a few seconds after the happy moment, never while the player
## is still reading the celebration.
func _update_review(delta: float) -> void:
	if _review_due == "":
		return
	if not _review_is_calm():
		_review_calm = 0.0
		return
	_review_calm += delta
	if _review_calm >= REVIEW_CALM:
		PhoneReview.ask(_review_due)
		_review_due = ""


func _on_achievement(a: Dictionary) -> void:
	if a.get("special", false):
		_triumph()
		return
	_achievements.add(a)


## Earning every achievement is celebrated like a Roman triumph: a fanfare, rose petals thrown over the whole view, and
## a word of honour, while a golden laurel wreath is hung above the villa door.
func _triumph() -> void:
	Audio.play("triumph")
	var petals := CPUParticles2D.new()
	var view := _root.size
	petals.position = Vector2(view.x / 2.0, -6)
	petals.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	petals.emission_rect_extents = Vector2(view.x / 2.0, 2)
	petals.amount = 26 if Settings.reduced_motion else 90
	petals.lifetime = 9.0
	petals.one_shot = true
	petals.explosiveness = 0.0
	petals.direction = Vector2.DOWN
	petals.spread = 25.0
	petals.initial_velocity_min = 26.0
	petals.initial_velocity_max = 44.0
	petals.gravity = Vector2(5, 16)
	petals.texture = _petal_texture()
	petals.angular_velocity_min = -160.0
	petals.angular_velocity_max = 160.0
	petals.scale_amount_min = 2.0
	petals.scale_amount_max = 3.0
	var colours := Gradient.new()
	colours.colors = PackedColorArray([Color(0.86, 0.22, 0.3), Color(0.95, 0.55, 0.62), Color(0.98, 0.84, 0.4)])
	petals.color_initial_ramp = colours
	_root.add_child(petals)
	petals.emitting = true
	get_tree().create_timer(12.0).timeout.connect(petals.queue_free)
	var p := PanelContainer.new()
	_root.add_child(p)
	var col := Ui.column(p)
	var head := Ui.label(col, tr("Triumph!"))
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_color_override("font_color", Color(0.62, 0.2, 0.14))
	var wreath := TextureRect.new()
	wreath.texture = load("res://assets/sprites/icons32/laurel.png")
	wreath.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	wreath.custom_minimum_size = Vector2(32, 32)
	col.add_child(wreath)
	Ui.para(col, tr("Every achievement on the estate is yours. Rome honours you with a triumph, and a golden laurel wreath now hangs above the villa door."), 200)
	Ui.button(col, tr("Ave!"), p.queue_free)
	_centre_card(p)
	Ui.fade_in(p, 0.6)


## A rose petal a few pixels across, white so the particles can colour it.
func _petal_texture() -> Texture2D:
	var img := Image.create(4, 3, false, Image.FORMAT_RGBA8)
	for p in [Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1), Vector2i(1, 2), Vector2i(2, 2)]:
		img.set_pixelv(p, Color(1, 1, 1, 1) if p.y < 2 else Color(0.8, 0.8, 0.8, 1))
	return ImageTexture.create_from_image(img)


## The farm catches up after every pause in play, but only a real absence is worth a summary.
func _on_caught_up(summary: Dictionary) -> void:
	if float(summary.get("seconds", 0)) >= float(Data.get_value("offline.min_seconds_for_summary", 30)):
		_show_away(summary)


## What happened while the player was away. It waits while the title screen is up, and a second catch-up adds its time
## and harvests to the summary showing; how the farm stands now comes from the newer one.
func _show_away(news: Dictionary) -> void:
	var summary := _away_summary.merged(news, true)
	for key in ["seconds", "harvested", "made", "earned"]:
		summary[key] = _away_summary.get(key, 0) + news.get(key, 0)
	summary["capped"] = _away_summary.get("capped", false) or news.get("capped", false)
	_away_summary = summary
	if _title != null:
		return
	if is_instance_valid(_away):
		_away.queue_free()
	var p := PanelContainer.new()
	_away = p
	_root.add_child(p)
	var col := Ui.column(p)
	var lines := [tr("While you were away"), "(%s)" % away_time(float(summary.get("seconds", 0)), summary.get("capped", false))]
	if int(summary.get("harvested", 0)) > 0:
		lines.append(tr("Harvested  %d") % int(summary["harvested"]))
	if int(summary.get("made", 0)) > 0:
		lines.append(tr("Made in the workshops  %d") % int(summary["made"]))
	if int(summary.get("earned", 0)) > 0:
		lines.append(tr("Earned  %d sestertii") % int(summary["earned"]))
	if int(summary.get("ready", 0)) == 1:
		lines.append(tr("1 plant is ready to harvest"))
	elif int(summary.get("ready", 0)) > 1:
		lines.append(tr("%d plants are ready to harvest") % int(summary["ready"]))
	if summary.get("storage_full", false):
		lines.append(tr("The storehouse and the cart are full"))
	for line in lines:
		Ui.label(col, line)
	Ui.button(col, tr("Lovely"), func():
		p.queue_free()
		_away_summary = {})
	_centre_card(p)


## What the store said about the full game, which can come while the title is up, since it is bought from there too.
func _on_store_result(result: String) -> void:
	# The restore box says how its own try ended, and a message would be hidden behind it.
	if is_instance_valid(_thanks) and _thanks.get_child(0).find_children("*", "RestoreBox", true, false).size() > 0 and result in RestoreBox.LINES:
		return
	# So does the box for a giveaway code.
	if is_instance_valid(_thanks) and _thanks.get_child(0).find_children("*", "RedeemBox", true, false).size() > 0 and result == "unavailable":
		return
	match result:
		"purchased":
			_thank_for_full_game()
		"restored":
			toast(tr("The full game is unlocked again. Welcome back!"), true)
		"redeemed":
			toast(tr("The full game is unlocked. Enjoy the whole estate!"), true)
		"pending":
			toast(tr("Your purchase is waiting for its payment. The whole estate opens as soon as it goes through."), true)
		"error":
			toast(tr("The purchase did not go through. Please try again later."), true)
		"unavailable":
			toast(tr("The store cannot be reached right now. Please try again later."), true)
		"busy":
			toast(tr("That was a lot of tries in a short time. Please wait a few minutes and try again."), true)
		"cancelled":
			# On a phone this means the player backed out, which needs no message; on the website the wait ran out.
			if FullGame.website():
				toast(tr("The payment wasn't finished, so the full game is still locked. If you did pay, it unlocks the next time you start the game."), true)
		"not_found":
			toast(tr("No purchase of the full game was found for this account."), true)


## A card on a screen of its own, over the title, the market and the farmhouse alike, since the purchase opens the whole
## estate at once with the farm as it was.
func _thank_for_full_game() -> void:
	var cover := _full_screen_card()
	var p := PanelContainer.new()
	cover.add_child(p)
	var col := Ui.column(p)
	var wreath := TextureRect.new()
	wreath.texture = load("res://assets/sprites/icons32/laurel.png")
	wreath.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	wreath.custom_minimum_size = Vector2(32, 32)
	col.add_child(wreath)
	Ui.label(col, tr("Thank you for buying the full game!")).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Ui.para(col, tr("The whole estate is open to you now, and your farm carries on just as you left it."), 200)
	Ui.button(col, tr("Lovely"), func():
		cover.get_parent().queue_free())
	Audio.play("flourish")
	_show_full_screen_card(cover, p)


## The website's Restore purchase: a box for the email the full game was bought with and the code sent to it.
func open_restore() -> void:
	if not FullGame.website():
		return
	close_windows()
	var cover := _full_screen_card()
	var box := RestoreBox.new()
	cover.add_child(box)
	box.build(func() -> void: cover.get_parent().queue_free())
	_show_full_screen_card(cover, box)


## The website's Redeem a code: a box for a code a creator gave away.
func open_redeem() -> void:
	if not FullGame.website():
		return
	close_windows()
	var cover := _full_screen_card()
	var box := RedeemBox.new()
	cover.add_child(box)
	box.build(func() -> void: cover.get_parent().queue_free())
	_show_full_screen_card(cover, box)


## A dimmed cover on a canvas layer above everything, which holds one card; it replaces the one before it.
func _full_screen_card() -> Control:
	if _thanks:
		_thanks.queue_free()
	var layer := CanvasLayer.new()
	layer.layer = 25
	_thanks = layer
	add_child(layer)
	var cover := Control.new()
	cover.theme = _root.theme
	cover.mouse_filter = Control.MOUSE_FILTER_STOP
	cover.set_meta("over_title", true)
	layer.add_child(cover)
	var backdrop := ColorRect.new()
	backdrop.color = UiTheme.INK
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cover.add_child(backdrop)
	return cover


func _show_full_screen_card(cover: Control, card: Control) -> void:
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	_cards.append(cover)
	_fit()
	Ui.fade_in(cover, 0.3)


## How long the player was away, naming the limit once it was reached so nobody wonders whether it was longer.
static func away_time(seconds: float, capped: bool) -> String:
	var hours := seconds / 3600.0
	if capped:
		return TranslationServer.translate("%d hours, the most that counts") % roundi(hours)
	return TranslationServer.translate("%.1f hours") % hours if hours >= 1.0 else TranslationServer.translate("%d minutes") % int(hours * 60)


## A card that waits for its one button, centred on whatever the view is, so it fits the desktop strip as well as the
## full window; a gamepad presses its button with A, or with B.
func _centre_card(p: PanelContainer) -> void:
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	_cards.append(p)


## The small bar shown in the desktop strip instead of the full panels.
func _build_compact() -> void:
	_compact = PanelContainer.new()
	_root.add_child(_compact)
	var row := Ui.row(_compact)
	_compact_label = Ui.label(row)
	_compact_market = Ui.button(row, tr("Market"), func(): Windowing.toggle_strip(); town_requested.emit())
	Ui.button(row, tr("Expand"), func(): Windowing.toggle_strip())
	# Top-left, where the strip shows only sky or desktop, so it never covers the cart or the plots.
	_compact.position = Vector2(4, 4)
	_compact.visible = false


func _build_debug() -> void:
	# The debug panel has a layer of its own above everything, so it also opens inside the farmhouse and in the town,
	# where the rest of the interface is hidden.
	_debug_layer = CanvasLayer.new()
	_debug_layer.layer = 30
	_debug_layer.scale = scale
	add_child.call_deferred(_debug_layer)
	var holder := Control.new()
	holder.theme = UiTheme.build()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_debug_layer.add_child(holder)
	_debug = PanelContainer.new()
	_debug.position = Vector2(4, 70)
	_debug.visible = false
	holder.add_child(_debug)
	var col := Ui.column(_debug)
	Ui.label(col, "Debug (F1)")
	for s in [1, 10, 60]:
		Ui.button(col, "Speed x%d" % s, func(): Game.speed = s; toast("Time speed x%d" % s))
	Ui.button(col, "Skip 1 hour", func(): _show_away(Game.simulate_offline(3600)))
	Ui.button(col, "+10000 sestertii", func(): Game.coins += 10000)
	Ui.button(col, "+10 materials", func(): for m in ["stone", "timber", "tiles", "bread"]: Game.add_item(m, 10, true))
	Ui.button(col, "Rain", func(): Game.calendar.weather_left = 0.0; Game.calendar.weather = "rain"; Game.calendar.wet_left = 240.0)
	Ui.button(col, "Next day", func(): Game.calendar.next_day(); Game.market.new_day())
	Ui.button(col, "Save now", func(): Saves.save_game(); toast("Saved"))
	Ui.button(col, "Reset farm", func(): Saves.reset(); get_tree().reload_current_scene())


func _unhandled_input(event: InputEvent) -> void:
	# A window opened over the title screen, such as the settings, closes with Escape or B like any other.
	if event.is_action_pressed("close_panel") and go_back():
		get_viewport().set_input_as_handled()
		return
	if modal_open():
		return
	# The farm's own keys wait while the interface is hidden in the market or the farmhouse, or shrunk to the strip.
	var on_farm := visible and not Windowing.strip
	# The debug panel, with its free coins and farm reset, only opens in development builds, never for players.
	if event is InputEventKey and event.pressed and event.keycode == KEY_F1 and OS.is_debug_build():
		_debug.visible = not _debug.visible
	elif on_farm and event is InputEventKey and event.pressed and not event.echo and event.keycode >= KEY_1 and event.keycode <= KEY_9:
		var slots := _tool_buttons.keys()
		var k := int(event.keycode - KEY_1)
		if k < slots.size():
			select_tool(String(slots[k]))
			get_viewport().set_input_as_handled()
	elif on_farm and event.is_action_pressed("open_journal"):
		_open(_journal)
		get_viewport().set_input_as_handled()
	elif on_farm and event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_START and (_bar_armed or not window_open()):
		_pad_bar(not _bar_armed)
		get_viewport().set_input_as_handled()


## Escape or B closes what is open, the newest first: a window, then a step of the title's menu, then a card waiting
## for its button, then the gamepad's turn on the interface's buttons. True if there was something to close.
func go_back() -> bool:
	if close_windows():
		return true
	if _title and _title.go_back():
		return true
	if not _open_cards().is_empty():
		var button: Button = _cards.back().find_children("*", "Button", true, false)[0]
		button.pressed.emit()
		return true
	if _bar_armed:
		_pad_bar(false)
		return true
	if _tools_open:
		_tools_open = false
		_update_toolbar()
		return true
	return false



## A phone's back gesture also sends an achievement's card on its way.
func dismiss_achievement() -> bool:
	return _achievements.dismiss()


## Sleeping runs the night by in a few seconds instead of skipping it, so the sky and the light can be seen changing.
func _start_sleep() -> void:
	_slept = 0.0
	close_windows()
	toast(tr("Good night..."))


func _update_sleep(delta: float) -> void:
	var night := Game.day_time >= SLEEP_FROM or Game.day_time < WAKE_AT - 1.5
	var was := _sleep_button.visible
	_sleep_button.visible = night and _slept < 0.0
	# The farm's panel shrinks again once the sleep button goes, so on a phone it never hides more of the farm than it needs.
	if Windowing.phone and was and not _sleep_button.visible:
		_stats_panel.reset_size()
	if _slept < 0.0:
		return
	_slept += delta
	var left := fposmod(WAKE_AT - Game.day_time, 24.0) / 24.0 * Game.day_seconds()
	# The night shrinks to a sliver of its length every second, easing in at the start and out towards dawn.
	Game.speed = maxf(1.0, left * 0.9 * minf(1.0, _slept / 0.8))
	if left < 20.0 or _slept > 12.0:
		Game.speed = 1.0
		_slept = -1.0


## The toolbar along the bottom: harvest, a seed for every crop the estate has, and the spade for digging plants up.
func _build_toolbar() -> void:
	_toolbar = PanelContainer.new()
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color(0.33, 0.2, 0.13)
	frame.border_color = Color(0.22, 0.13, 0.09)
	frame.set_border_width_all(1)
	frame.set_content_margin_all(2)
	_toolbar.add_theme_stylebox_override("panel", frame)
	_root.add_child(_toolbar)
	_tool_row = Ui.row(_toolbar)
	_tool_row.add_theme_constant_override("separation", 1)
	# The seed in hand is named beside its button, since its picture alone does not tell the lavenders apart.
	_seed_name = Ui.label(_root, "", true)
	if Windowing.phone:
		_tool_corner = _top_button(_root, "Tools", null, func():
			_tools_open = not _tools_open
			_update_toolbar())


## Small picture buttons for the estate's main windows, matching the illustrated controls in Fishus Maximus.
func _top_button(parent: Node, label: String, picture: Texture2D, action: Callable) -> Button:
	var b := Ui.button(parent, "", action)
	b.name = label.replace(" ", "") + "Button"
	Ui.tip_on(b, label)
	b.custom_minimum_size = Vector2.ONE * maxi(20, Windowing.touch_px())
	b.size_flags_horizontal = Control.SIZE_SHRINK_END
	var image := TextureRect.new()
	image.name = "Picture"
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.texture = picture
	image.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	image.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	image.offset_left = 2
	image.offset_top = 2
	image.offset_right = -2
	image.offset_bottom = -2
	b.add_child(image)
	return b


func _update_toolbar() -> void:
	# A phone's screen is too short for a window and the toolbar both, and a window covers the field the tools work on.
	var shown := _title == null and not (Windowing.phone and _any_window())
	_toolbar.visible = shown and (_tool_corner == null or _tools_open or _bar_armed)
	var sig := JSON.stringify(Game.crops_unlocked)
	if sig != _tool_signature:
		_tool_signature = sig
		Ui.clear(_tool_row)
		_tool_buttons = {}
		_tool_slot("harvest", load("res://assets/sprites/icons/tool_harvest.png"), tr("Harvest: click ripe plants to pick them"), Color.WHITE)
		for crop in Data.get_value("seeds", []):
			if not Game.crop_unlocked(crop):
				continue
			var info := Game.crop_info(crop)
			var item := String(info.get("item", crop))
			var path := "res://assets/sprites/icons/%s.png" % item
			var tint: Color = SEED_TINTS.get(crop, Color.WHITE)
			var text := tr("Plant %s: %d sestertii") % [Ui.mid(tr(String(info.get("name", crop)))), int(info.get("plant_cost", 0))]
			_tool_slot("seed:" + crop, load(path) if ResourceLoader.exists(path) else null, text, tint)
		_tool_slot("dig", load("res://assets/sprites/icons/tool_dig.png"), tr("Dig up: clear a plant from its bed"), Color.WHITE)
	var current := "seed:" + Game.selected_seed if tool == "seed" else tool
	for id in _tool_buttons:
		_tool_buttons[id].button_pressed = id == current
	var bottom := _root.size.y - 2 - Windowing.safe_bottom_right.y
	_seed_name.text = tr(String(Game.crop_info(Game.selected_seed).get("name", Game.selected_seed)))
	var beside: Control = _toolbar
	if _tool_corner == null:
		_toolbar.position = Vector2(roundf((_root.size.x - _toolbar.size.x) / 2.0), bottom - _toolbar.size.y)
	else:
		_tool_corner.visible = shown
		var held: Button = _tool_buttons.get(current)
		if held != null:
			var picture: TextureRect = _tool_corner.get_node("Picture")
			picture.texture = held.icon
			picture.modulate = held.get_theme_color("icon_normal_color")
		_tool_corner.position = Vector2(4 + Windowing.safe_top_left.x, bottom - _tool_corner.size.y)
		_toolbar.position = Vector2(_tool_corner.get_rect().end.x + 2, bottom - _toolbar.size.y)
		if not _toolbar.visible:
			beside = _tool_corner
	_seed_name.visible = shown and tool == "seed"
	var name_size := _seed_name.get_minimum_size()
	_seed_name.position = Vector2(beside.get_rect().end.x + 4, beside.get_rect().get_center().y - name_size.y / 2.0).round()


func _tool_slot(id: String, icon: Texture2D, text: String, tint: Color) -> void:
	var b := Button.new()
	b.icon = icon
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2.ONE * maxi(18, Windowing.touch_px())
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		var box := StyleBoxFlat.new()
		var chosen: bool = state.contains("pressed")
		box.bg_color = Color(0.98, 0.92, 0.78) if chosen else (Color(0.9, 0.8, 0.62) if state == "hover" else Color(0.83, 0.71, 0.52))
		box.border_color = Color(0.7, 0.38, 0.25) if chosen else Color(0.55, 0.4, 0.28)
		box.set_border_width_all(1)
		box.set_content_margin_all(0)
		# The slot a gamepad is on is ringed in cream over its own look, as the interface's other buttons are.
		if state == "focus":
			box.draw_center = false
			box.border_color = UiTheme.CREAM
		b.add_theme_stylebox_override(state, box)
	for state in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color"]:
		b.add_theme_color_override(state, tint)
	# A gamepad that has chosen its tool goes straight back to the field to use it.
	b.pressed.connect(func():
		select_tool(id)
		if _bar_armed:
			_pad_bar(false))
	Ui.tip_on(b, text)
	_tool_row.add_child(b)
	_tool_buttons[id] = b


func select_tool(id: String) -> void:
	Audio.play("tab", -6.0)
	if id.begins_with("seed:"):
		tool = "seed"
		Game.selected_seed = id.get_slice(":", 1)
	else:
		tool = id
	_tools_open = false
	_update_toolbar()


## The row just above the toolbar, where messages about the pointer and tips are shown.
func _above_toolbar() -> float:
	if _tool_corner != null and _tool_corner.visible:
		return _tool_corner.position.y
	return _toolbar.position.y if _toolbar and _toolbar.visible else _root.size.y
