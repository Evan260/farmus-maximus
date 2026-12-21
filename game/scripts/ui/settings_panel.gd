extends "res://scripts/ui/window_panel.gd"
## Settings: sound, the window and desktop strip, how the game plays, accessibility, key bindings and, on a phone,
## notifications.

## Each language's name in that language, for the language list.
const NATIVE_NAMES := {"en": "English", "fr": "Français", "de": "Deutsch", "es": "Español", "it": "Italiano", "pt_BR": "Português (BR)",
	"pl": "Polski", "tr": "Türkçe", "ru": "Русский", "uk": "Українська", "ja": "日本語", "ko": "한국어", "zh_CN": "简体中文", "zh_TW": "繁體中文"}

var tab := "Sound"
var _waiting_for := ""
## The languages whose fonts are still to be readied in the background.
var _warm_queue: Array = []
## Opens a web page; the tests replace it so no browser starts.
var open_url := func(url: String) -> void: OS.shell_open(url)
## Opens a link and says whether the phone had an app for it; the tests replace it too.
var open_app_link := func(url: String) -> bool: return OS.shell_open(url) == OK


func _init() -> void:
	super("Settings")
	fixed_size = Vector2(264, 190)


func _ready() -> void:
	super()
	UiTheme.load_fonts_ahead()
	_warm_queue = NATIVE_NAMES.keys()
	get_tree().create_timer(1.0).timeout.connect(_warm_next_language)


## Restore purchase: the website's box for an emailed code, or a phone's question to its store.
func _restore() -> void:
	if FullGame.website():
		get_tree().call_group("hud", "open_restore")
	else:
		FullGame.restore()


## The game's page in the Play Store app, or in the browser on a phone without it.
func _rate() -> void:
	var package := str(ProjectSettings.get_setting("slowsunday/package_name", ""))
	if not open_app_link.call("market://details?id=" + package):
		open_url.call("https://play.google.com/store/apps/details?id=" + package)


## Each language's font is made, and the letters of its name drawn, one frame at a time after the game starts, since
## doing them all as the Gameplay tab opens holds the tab up for a moment.
func _warm_next_language() -> void:
	if _warm_queue.is_empty():
		return
	var loc: String = _warm_queue.pop_front()
	UiTheme.ui_font(loc).get_string_size(NATIVE_NAMES[loc], HORIZONTAL_ALIGNMENT_LEFT, -1, UiTheme.text_size(loc))
	get_tree().create_timer(0.0).timeout.connect(_warm_next_language)


## A key left waiting when the window closed is not still waiting when it opens again.
func open() -> void:
	_waiting_for = ""
	super()


func signature() -> String:
	return "%s|%s|%s|%s|%d|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s" % [tab, _waiting_for, Windowing.strip, Windowing.transparent, Windowing.strip_scale,
		Windowing.dock, str(Windowing.focus_mode) + str(Windowing.follow), Settings.offline_progress, str(Settings.notifications) + str(Windowing.is_fullscreen()), Settings.large_text, Settings.reduced_motion,
		Settings.strong_cues, str(Settings.low_power) + str(Settings.tooltips) + str(Settings.play_stats), Settings.background_sound + str(Settings.show_tutorial) + str(Settings.show_title) + str(Settings.ui_scale_step) + str(Settings.day_minutes), JSON.stringify(Settings.keys) + Settings.language] + _notices_signature()


## What the notifications page shows; the phone is only asked about its permission while that page is open.
func _notices_signature() -> String:
	if tab != "Notifications":
		return ""
	return "%s%s%s%s%s" % [Settings.notify_cart, Settings.notify_full, Settings.notify_builders, PhoneServices.notifications_allowed(), Settings.reminders]


func build() -> void:
	var tabs := Ui.tab_row(top)
	# A phone has no keyboard to bind keys on, and one the plugin reaches is sent notifications while the game is put away.
	for t in ["Sound", "Display", "Gameplay"] + ((["Notifications"] if PhoneServices.can_remind() else []) if Windowing.phone else ["Keys"]):
		Ui.tab_button(tabs, tr(t), func(): tab = t; show_page()).button_pressed = t == tab
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 7)
	top.add_child(gap)
	match tab:
		"Sound":
			for bus in [["Master", "Everything"], ["Music", "Music"], ["Effects", "Effects"], ["Ambience", "Ambience"]]:
				var r := Ui.row(body)
				Ui.label(r, tr(bus[1])).custom_minimum_size = Vector2(70, 0)
				var slider := HSlider.new()
				slider.min_value = 0.0
				slider.max_value = 1.0
				slider.step = 0.05
				slider.value = Audio.volumes[bus[0]]
				slider.custom_minimum_size = Vector2(150 if Windowing.phone else 120, maxi(8, Windowing.touch_px()))
				slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				r.add_child(slider)
				var amount := Ui.label(r, _percent(slider.value))
				amount.custom_minimum_size = Vector2(30, 0)
				amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				amount.add_theme_color_override("font_color", UiTheme.MUTED)
				slider.value_changed.connect(func(v):
					amount.text = _percent(v)
					Audio.set_volume(bus[0], v))
			# A phone keeps the game's folders out of the player's reach, and its game is silent while put away.
			if Windowing.phone:
				return
			var music := Ui.setting(body, tr("Your own music"), tr("Open folder"), func(): Audio.open_music_folder())
			Ui.tip_on(music, "Music you put in this folder (.ogg, .mp3 or .wav) plays between the game's own tracks.")
			var sounds := {"full": "Full volume", "quieter": "Quieter", "muted": "Muted"}
			Ui.setting(body, tr("While you use other windows"), tr(sounds.get(Settings.background_sound, "Full volume")),
				func(): Settings.set_value("background_sound", {"full": "quieter", "quieter": "muted", "muted": "full"}.get(Settings.background_sound, "full")))
		"Display":
			var sizes := {-1: "Smaller", 0: "Normal", 1: "Larger", 2: "Largest"}
			# A phone already draws the interface as large as it fits, so there it only comes smaller.
			var next := func() -> int: return (-1 if Settings.ui_scale_step >= 0 else 0) if Windowing.phone else (Settings.ui_scale_step + 2) % 4 - 1
			Ui.setting(body, tr("Interface size"), tr(sizes.get(Settings.ui_scale_step, "Normal")), func(): Settings.set_value("ui_scale_step", next.call()))
			if Windowing.phone:
				_toggle("Low power", Settings.low_power, func(v): Settings.set_value("low_power", v); Windowing._update_fps())
				return
			_toggle("Full screen (F11)", Windowing.is_fullscreen(), func(_v): Windowing.toggle_fullscreen())
			_toggle(tr("Desktop strip (%s)") % _key_name("toggle_strip"), Windowing.strip, func(_v): Windowing.toggle_strip())
			_toggle("Focus mode: a quieter, slower strip", Windowing.focus_mode, func(v): Windowing.set_focus_mode(v))
			_toggle("Strip follows the busiest zone", Windowing.follow, func(v): Windowing.set_follow(v))
			_toggle("Low power", Settings.low_power, func(v): Settings.set_value("low_power", v); Windowing._update_fps())
			Ui.para(body, tr("Point at the strip to change its size, width, place and sky. %s puts it back in the middle.") % _key_name("reset_strip"), 230).add_theme_color_override("font_color", UiTheme.MUTED)
		"Gameplay":
			var locales := TranslationServer.get_loaded_locales()
			if locales.size() > 1:
				Ui.section(body, tr("Language"))
				var grid := GridContainer.new()
				grid.columns = 3
				body.add_child(grid)
				# Each language is named in its own words and its own font, so a player can find theirs whatever is showing now.
				for loc in NATIVE_NAMES.keys().filter(func(l: String) -> bool: return l in locales):
					var b := Ui.button(grid, "", func(): Settings.set_value("language", loc))
					b.toggle_mode = true
					b.button_pressed = TranslationServer.get_locale() == loc
					b.custom_minimum_size = Vector2(76, 0)
					b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
					b.add_theme_font_override("font", UiTheme.ui_font(loc))
					b.add_theme_font_size_override("font_size", UiTheme.text_size(loc))
					# Named only once its own font is set, so the name is laid out once, in letters already prepared.
					b.text = NATIVE_NAMES[loc]
			_toggle("Uncle Marcus's advice", Settings.show_tutorial, func(v): Settings.set_value("show_tutorial", v))
			_toggle("Tips when you hold a finger on a button" if Windowing.phone else "Tips when you point at a button", Settings.tooltips, func(v): Settings.set_value("tooltips", v))
			_toggle("Larger text for messages", Settings.large_text, func(v): Settings.set_value("large_text", v))
			_toggle("Reduced motion", Settings.reduced_motion, func(v): Settings.set_value("reduced_motion", v))
			Ui.setting(body, tr("Your dog and cat: names and coats"), tr("Change"), func(): get_tree().call_group("hud", "open_window", "companions"))
			Ui.setting(body, tr("Length of a day"), tr("%d minutes") % Settings.day_minutes, func(): Settings.set_value("day_minutes", {10: 20, 20: 30, 30: 60, 60: 10}.get(Settings.day_minutes, 20)))
			_toggle("Progress while the game is closed", Settings.offline_progress, func(v): Settings.set_value("offline_progress", v))
			if not Windowing.phone:
				_toggle("Flash the taskbar when something needs you", Settings.notifications, func(v): Settings.set_value("notifications", v))
			_toggle("Open on the title screen", Settings.show_title, func(v): Settings.set_value("show_title", v))
			_toggle("Clear marker on ready plants", Settings.strong_cues, func(v): Settings.set_value("strong_cues", v))
			# Phones never send play stats, so only a computer offers the choice.
			if not Windowing.phone:
				_toggle("Share anonymous play stats", Settings.play_stats, func(v): Settings.set_value("play_stats", v))
				Ui.para(body, tr("Sends how long you play and how far you get, with nothing about who you are."), 230).add_theme_color_override("font_color", UiTheme.MUTED)
			# A new phone or a reinstall asks the store; the website has no accounts, so its buyer proves it by an emailed code.
			if FullGame.locked():
				Ui.setting(body, tr("Already bought the full game?"), tr("Restore purchase"), _restore)
				# Giveaway codes are made by the website's store, so only its copies take them.
				if FullGame.website():
					Ui.setting(body, tr("Have a code for the full game?"), tr("Redeem a code"), func(): get_tree().call_group("hud", "open_redeem"))
			# Google Play and the App Store ask for the privacy policy to be reachable from inside the game.
			if Windowing.phone:
				Ui.setting(body, tr("Privacy policy"), tr("Open"), func(): open_url.call(String(Data.get_value("privacy_policy", ""))))
			# Only the Google Play copy has a store page of its own to rate it on.
			if Windowing.phone and not OS.has_feature("ios"):
				Ui.setting(body, tr("Enjoying the game?"), tr("Rate the game"), _rate).name = "RateButton"
			Ui.para(body, tr("Version %s") % str(ProjectSettings.get_setting("application/config/version", "")), 230).add_theme_color_override("font_color", UiTheme.MUTED)
		"Notifications":
			# Older Android phones allow notifications from the start, so the game waits for the player's own Allow.
			if not Settings.reminders:
				Ui.setting(body, tr("Notifications are off"), tr("Allow"), func(): PhoneServices.allow(); refresh())
			elif not PhoneServices.notifications_allowed():
				# A phone that has said no once only changes its mind in its own settings.
				Ui.setting(body, tr("Your phone has notifications turned off for this game"), tr("Phone settings"), func(): PhoneServices.open_notification_settings())
			_toggle("The cart is home", Settings.notify_cart, func(v): Settings.set_value("notify_cart", v))
			_toggle("The storehouse is full", Settings.notify_full, func(v): Settings.set_value("notify_full", v))
			_toggle("The builders have finished", Settings.notify_builders, func(v): Settings.set_value("notify_builders", v))
			var about := tr("While the game is put away, your phone can tell you when the farm needs you.")
			if not Settings.offline_progress:
				about = tr("Progress while the game is closed is off, so the farm waits for you and there is nothing to tell.")
			Ui.para(body, about, 230).add_theme_color_override("font_color", UiTheme.MUTED)
		"Keys":
			for action in Settings.ACTIONS:
				var r := Ui.row(body)
				Ui.label(r, tr(String(Settings.ACTIONS[action]["name"]))).custom_minimum_size = Vector2(130, 0)
				var text := tr("Press a key...") if _waiting_for == action else _key_name(action)
				Ui.button(r, text, func(): _waiting_for = action; refresh()).custom_minimum_size = Vector2(80, 0)
				var pad := int(Settings.ACTIONS[action]["pad"])
				# The right stick scrolls the estate, which has no button of its own.
				if action in ["pan_left", "pan_right"]:
					pad = JOY_BUTTON_RIGHT_STICK
				if pad >= 0:
					Ui.pad_glyph(r, pad as JoyButton)


func _toggle(text: String, on: bool, action: Callable) -> void:
	Ui.setting(body, tr(text), tr("On") if on else tr("Off"), func(): action.call(not on))


func _percent(v: float) -> String:
	return "%d%%" % int(roundf(v * 100.0))


func _key_name(action: String) -> String:
	# Keys are bound by where they sit on the keyboard, so the name shown is what that key says on this layout.
	var code := Settings.key_for(action)
	return OS.get_keycode_string(code if DisplayServer.get_name() == "headless" else DisplayServer.keyboard_get_keycode_from_physical(code))


func _input(event: InputEvent) -> void:
	if _waiting_for == "" or not visible:
		return
	var key: bool = event is InputEventKey and event.pressed and not event.echo
	# Escape or the pad's B keeps the old key, except for closing panels, whose usual key Escape is.
	if event.is_action_pressed("ui_cancel") and not (key and _waiting_for == "close_panel"):
		_waiting_for = ""
	elif key:
		Settings.rebind(_waiting_for, event.physical_keycode)
		_waiting_for = ""
	else:
		return
	get_viewport().set_input_as_handled()
	refresh()
