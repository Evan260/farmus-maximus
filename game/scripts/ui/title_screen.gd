extends Control
## The title screen, laid over the live estate when the game opens: the game's name, and a small menu to carry on
## with the last farm, start a new one and name it, pick another farm, change settings, see the studio's other games or
## quit.

signal closed

const FarmsPanel := preload("res://scripts/ui/farms_panel.gd")
const MoreGamesPanel := preload("res://scripts/ui/more_games_panel.gd")
## The game's logo drawn three screen pixels to each of its own.
const SPLASH := preload("res://assets/splash/boot_splash.png")
const SPLASH_PIXEL := 3
const LOGO_SHADOW := Color(0.29, 0.18, 0.14)
## The gold of the logo's laurel, for the word Demo under the name.
const DEMO := Color(0.98, 0.83, 0.43)
## What the tester's code adds to the farm each time it is entered: more than every deed, building, level, villa stage,
## improvement, helper, decoration and furnishing costs together, so a phone can try everything without hours of play.
const TESTER_COINS := 1000000

## Supplied by the HUD: opens one of its windows, such as the settings, over the title.
var open_window: Callable
var _menu: VBoxContainer
var _card: PanelContainer
## The game's logo and the menu, which the farm list stands in place of while it is open.
var _column: VBoxContainer
var _logo: Logo
var _farms: Node
## The studio's other games on this copy's store; the menu offers them only when there are some.
var more_games: Array = MoreGamesPanel.others()
var _more: Node
## True while the menu asks for a new farm's name.
var _naming := false
## True while the menu asks for Google Play's reviewer code.
var _reviewing := false
## True while the menu asks whether to quit, as a phone's back gesture on the title does.
var _quitting := false
var _demo: Label
## When the version was lately tapped while the full game is already open, so a tester can still reach the code box.
var _taps: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	col.grow_horizontal = Control.GROW_DIRECTION_BOTH
	col.grow_vertical = Control.GROW_DIRECTION_BOTH
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 10)
	add_child(col)
	_column = col
	_logo = Logo.new()
	_logo.name = "Logo"
	_logo.source = Rect2(Hit.used_rect(SPLASH))
	_logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(_logo)
	_size_logo()
	Windowing.view_changed.connect(_size_logo)
	# A phone that buys the full game on the title stops being the demo there and then.
	if Game.is_demo() or FullGame.sold_here():
		var demo := Label.new()
		demo.name = "DemoLabel"
		# A phone selling the full game shows its limits without calling itself a demo, which App Review refuses.
		demo.visible = Game.is_demo() and not FullGame.sold_here()
		_demo = demo
		demo.text = tr("Demo").to_upper()
		demo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		demo.add_theme_font_override("font", UiTheme.FONT)
		demo.add_theme_font_size_override("font_size", 16)
		demo.add_theme_color_override("font_color", DEMO)
		demo.add_theme_color_override("font_shadow_color", LOGO_SHADOW)
		demo.add_theme_constant_override("shadow_offset_x", 0)
		demo.add_theme_constant_override("shadow_offset_y", 2)
		demo.add_theme_constant_override("outline_size", 4)
		demo.add_theme_color_override("font_outline_color", LOGO_SHADOW)
		col.add_child(demo)
	_card = PanelContainer.new()
	_card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(_card)
	_menu = Ui.column(_card)
	_farms = FarmsPanel.new()
	_farms.on_new = _name_farm
	_farms.on_change = _show_menu
	add_child(_farms)
	# The farm list takes the menu's place while it is open.
	_farms.closed.connect(func(): _column.visible = true)
	_more = MoreGamesPanel.new()
	_more.games = more_games
	add_child(_more)
	_more.closed.connect(_on_more_games_closed)
	_show_menu()
	FullGame.changed.connect(_on_store_changed)
	var version := Ui.label(self, "v" + str(ProjectSettings.get_setting("application/config/version", "")), true)
	version.name = "Version"
	version.modulate.a = 0.7
	version.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	version.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	version.grow_vertical = Control.GROW_DIRECTION_BEGIN
	version.offset_right = -4 - Windowing.safe_bottom_right.x
	version.offset_bottom = -3 - Windowing.safe_bottom_right.y
	# The version takes a fingertip's taps, reaching up and left from where it is drawn.
	version.custom_minimum_size = Vector2.ONE * Windowing.touch_px()
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	version.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	version.mouse_filter = Control.MOUSE_FILTER_STOP
	version.gui_input.connect(_on_version_input)
	Ui.fade_in(self, 0.8)


## The logo is drawn small enough to leave the scene and the menu room: a whole number of screen pixels to each of its
## own, about a sixth of the screen's height and never more than half its width.
func _size_logo() -> void:
	var screen := get_viewport().get_visible_rect().size
	var art := _logo.source.size / SPLASH_PIXEL
	_logo.pixel = maxi(1, mini(floori(screen.y * 0.18 / art.y), floori(screen.x * 0.5 / art.x)))
	_logo.custom_minimum_size = art * _logo.pixel / Windowing.ui_scale
	_logo.queue_redraw()


func _process(_delta: float) -> void:
	if Windowing.phone:
		_clear_keyboard()


## While a phone's keyboard is up, the menu rises until the farm's name being typed shows above it.
func _clear_keyboard() -> void:
	var y := roundf((size.y - _column.size.y) / 2.0)
	var field := Ui.typing_in(_column)
	if field != null:
		var rect := field.get_global_rect()
		y = maxf(minf(y, roundf(Ui.keyboard_top() - (rect.end.y - _column.global_position.y) - 4)), 2 - (rect.position.y - _column.global_position.y))
	if _column.position.y != y:
		_column.position.y = y


func _show_menu() -> void:
	_naming = false
	_reviewing = false
	_quitting = false
	Ui.clear(_menu)
	_menu.custom_minimum_size = Vector2(150, 0)
	if Saves.has_farm:
		var go := Ui.button(_menu, tr("Continue"), _continue)
		go.focus_mode = Control.FOCUS_ALL
		go.grab_focus.call_deferred(not KeyNav.active())
		var info := Saves.slot_info(Saves.slot)
		var about := Ui.label(_menu, FarmsPanel.describe(info))
		about.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		about.add_theme_color_override("font_color", UiTheme.MUTED)
	var fresh := Ui.button(_menu, tr("New farm"), _new_farm)
	# A farm is never written over, so with every slot taken one has to be deleted first.
	if Saves.free_slot() == 0:
		fresh.disabled = true
		Ui.tip_on(fresh, "You already keep three farms. Delete one to start another.")
	if Saves.any_farm():
		Ui.button(_menu, tr("Farms"), _open_farms)
	# A phone's short screen has no room for one more line, so there More games and the unlock sit beside Settings.
	var last: Container = _menu
	if Windowing.phone and (FullGame.locked() or not more_games.is_empty()):
		last = Ui.row(_menu)
	Ui.button(last, tr("Settings"), func(): open_window.call("settings")).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not more_games.is_empty():
		var more := Ui.button(last, tr("More games"), _open_more_games)
		more.name = "MoreGamesButton"
		more.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var unlock := Ui.full_game_button(last)
	if unlock:
		unlock.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Phone apps are put away rather than quit, so a phone has no Quit button.
	if Windowing.phone:
		return
	Ui.button(_menu, tr("Quit"), _quit)


## Quitting does what closing the window does: the farm is saved and the window remembers its monitor.
func _quit() -> void:
	get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
	# A phone quit this way is never paused first, so its reminders are handed over here.
	PhoneServices.put_away()
	Awards.quit()


## A phone's back gesture on the title asks before the game closes, since the gesture is easy to make by accident.
func ask_quit() -> void:
	Ui.clear(_menu)
	_quitting = true
	_menu.custom_minimum_size = Vector2(150, 0)
	var ask := Ui.label(_menu, tr("Quit the game?"))
	ask.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var keep := Ui.button(_menu, tr("Keep playing"), _show_menu)
	keep.focus_mode = Control.FOCUS_ALL
	keep.grab_focus.call_deferred(not KeyNav.active())
	Ui.button(_menu, tr("Quit"), _quit)


## The store's price arrived or the full game was bought, which changes the unlock button and the word Demo.
func _on_store_changed() -> void:
	if _demo:
		_demo.visible = Game.is_demo() and not FullGame.sold_here()
	# Deferred, so the menu built this frame first takes the focus it asked for before it is replaced.
	if not _naming and not _reviewing and not _quitting:
		_show_menu.call_deferred()


func _continue() -> void:
	Saves.title_done = true
	var fade := create_tween()
	fade.tween_property(self, "modulate:a", 0.0, 0.5)
	fade.tween_callback(func():
		closed.emit()
		queue_free())


func _new_farm() -> void:
	var n := Saves.free_slot()
	if n > 0:
		_name_farm(n)


func _open_farms() -> void:
	_column.visible = false
	_farms.open()


func _open_more_games() -> void:
	_column.visible = false
	_more.open()


## The keyboard and the gamepad go back to the button that opened the list.
func _on_more_games_closed() -> void:
	_column.visible = true
	var more := _menu.find_child("MoreGamesButton", true, false) as Button
	if more and KeyNav.active():
		more.focus_mode = Control.FOCUS_ALL
		more.grab_focus()


## Asks for the new farm's name, offering a Roman one to start from, then starts the farm in that slot.
func _name_farm(n: int) -> void:
	_farms.close()
	Ui.clear(_menu)
	_naming = true
	_menu.custom_minimum_size = Vector2(190, 0)
	Ui.label(_menu, tr("Name your farm"))
	var r := Ui.row(_menu)
	var field := LineEdit.new()
	field.max_length = 22
	field.text = _suggestion()
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(field)
	Ui.button(r, tr("Another"), func(): field.text = _suggestion())
	# A phone's keyboard would cover Begin and Back, and the name has a suggestion, so it waits to be tapped.
	if not Windowing.phone:
		field.grab_focus.call_deferred()
	var start := func():
		var chosen := field.text.strip_edges()
		Saves.create(n, chosen if chosen != "" else _suggestion())
	field.text_submitted.connect(func(_t): start.call())
	Ui.button(_menu, tr("Begin"), start)
	Ui.button(_menu, tr("Back"), _show_menu)


## Five quick taps on the version open the box for Google Play's reviewer code while the full game is locked, and on a
## phone that already has the full game, for the tester's code.
func _on_version_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var now := Time.get_ticks_msec() / 1000.0
		if FullGame.review_tap(now) or (Windowing.phone and not FullGame.locked() and _tester_tap(now)):
			_review_code()


func _tester_tap(now: float) -> bool:
	_taps = _taps.filter(func(t: float) -> bool: return now - t <= FullGame.REVIEW_SECONDS)
	_taps.append(now)
	if _taps.size() < FullGame.REVIEW_TAPS:
		return false
	_taps.clear()
	return true


## The tester's code adds sestertii and does nothing else; like the reviewer's, only its SHA-256 is in the game.
func _tester_code(code: String) -> bool:
	var hash := str(ProjectSettings.get_setting("slowsunday/tester_code_sha256", ""))
	if hash == "" or (FullGame.package_name + ":" + FullGame.normalize(code)).sha256_text() != hash:
		return false
	Game.coins += TESTER_COINS
	Saves.save_game()
	get_tree().call_group("hud", "toast", "%d sestertii added for testing" % TESTER_COINS, true)
	return true


## The box for the code that opens the full game for Google Play's reviewers, in English since only they see it.
func _review_code() -> void:
	_farms.close()
	Ui.clear(_menu)
	_reviewing = true
	_menu.custom_minimum_size = Vector2(190, 0)
	var box := Ui.column(_menu)
	box.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	Ui.label(box, "Reviewer code")
	# The message and OK sit above and beside the field, which a phone's keyboard stops just below.
	var wrong := Ui.label(box, "That code isn't right.")
	wrong.add_theme_color_override("font_color", UiTheme.RED)
	wrong.visible = false
	var r := Ui.row(box)
	var field := LineEdit.new()
	field.name = "ReviewCode"
	field.placeholder_text = "XXXX-XXXX-XXXX"
	field.max_length = 20
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(field)
	var enter := func():
		if _tester_code(field.text) or FullGame.redeem(field.text):
			_show_menu()
		else:
			wrong.visible = true
	field.text_submitted.connect(func(_t): enter.call())
	Ui.button(r, "OK", enter)
	Ui.button(box, "Cancel", _show_menu)
	field.grab_focus.call_deferred()


## Escape or B steps back from the farm list, the other games, a farm's naming, the reviewer's code or the question
## whether to quit to the menu; true if there was a step.
func go_back() -> bool:
	if _farms.visible:
		_farms.close()
		return true
	if _more.visible:
		_more.close()
		return true
	if _naming or _reviewing or _quitting:
		_show_menu()
		return true
	return false


func _suggestion() -> String:
	var names: Array = Data.get_value("farm_names", ["Villa Aurelia"])
	return tr(String(names[randi() % names.size()]))


## The game's logo, cut from the boot splash and drawn on whole screen pixels wherever the menu's layout puts it.
class Logo extends Control:
	var source: Rect2
	## Screen pixels to each of the logo's own.
	var pixel := 1

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		texture_filter = TEXTURE_FILTER_NEAREST
		set_notify_transform(true)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_TRANSFORM_CHANGED:
			queue_redraw()

	func _draw() -> void:
		var screen := get_global_transform_with_canvas()
		var snap := (screen.origin.round() - screen.origin) / screen.get_scale()
		draw_texture_rect_region(SPLASH, Rect2(snap, source.size / SPLASH_PIXEL * pixel / screen.get_scale()), source)
