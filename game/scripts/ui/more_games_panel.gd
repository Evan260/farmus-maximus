extends "res://scripts/ui/window_panel.gd"
## The other Slow Sunday games, opened from the title: one card for each, with its icon, name and pitch, which opens
## its page on the store this copy came from.

## This game's id in data/more_games.json.
const SELF := "farmus"
## The most interface pixels an icon may take across, which leaves room for three cards side by side on any screen.
const ICON_ROOM := 90
## The width of a card's pitch, in interface pixels.
const PITCH_WIDTH := 120
## The studio's news signup, tagged with where the player came from.
const NEWS := "https://slowsundaygames.com/news/?from=farmus-game"

## The games shown, from MoreGames.others(); the title supplies them.
var games: Array = []


func _init() -> void:
	super("More from Slow Sunday Games")


## The other games on this copy's store, each with its page as "url".
static func others() -> Array:
	return MoreGames.others(SELF)


## Where a card takes the player: the Steam client's own page while Steam is running, otherwise the store's page, which
## a phone hands to its store app.
static func page_for(game: Dictionary, on := MoreGames.store(), steam_running := Awards.steam_running()) -> String:
	if on == "steam" and steam_running:
		return MoreGames.steam_client_url(game)
	return str(game.get("url", ""))


## An icon's width in screen pixels: the picture's 256 halved or multiplied to the largest that fits ICON_ROOM, so each
## of its pixels covers a whole number of screen pixels, or the reverse.
static func icon_pixels(ui_scale: int, room := ICON_ROOM) -> int:
	var px := 256
	while px > 32 and px > room * ui_scale:
		px /= 2
	while px + 256 <= room * ui_scale:
		px += 256
	return px


func signature() -> String:
	return "%d|%s" % [Windowing.ui_scale, ",".join(games.map(func(g): return str(g.get("id", ""))))]


func build() -> void:
	var r := Ui.row(body)
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	r.add_theme_constant_override("separation", 4)
	var px := icon_pixels(Windowing.ui_scale)
	for game in games:
		_card(r, game, px)
	Ui.button(body, tr("Get an email when a new game comes out"), func(): OS.shell_open(NEWS)).name = "News"


func _card(parent: Node, game: Dictionary, px: int) -> Button:
	var b := Ui.button(parent, "", func(): OS.shell_open(page_for(game)))
	b.name = "Card_" + str(game.get("id", ""))
	# A card has no words of its own, so this tells the keyboard's first focus to start on it rather than on the close button.
	b.set_meta("card", true)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# The card's words sit inside the button's own skin, as a button's text does.
	var inner := MarginContainer.new()
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var skin := b.get_theme_stylebox("normal")
	inner.add_theme_constant_override("margin_left", int(skin.get_margin(SIDE_LEFT)))
	inner.add_theme_constant_override("margin_top", int(skin.get_margin(SIDE_TOP)))
	inner.add_theme_constant_override("margin_right", int(skin.get_margin(SIDE_RIGHT)))
	inner.add_theme_constant_override("margin_bottom", int(skin.get_margin(SIDE_BOTTOM)))
	# The pitch is set already translated, and the game names stay as they are in every language.
	inner.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.add_child(inner)
	var col := Ui.column(inner)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 3)
	var path := str(game.get("icon", ""))
	col.add_child(Icon.new(load(path) if ResourceLoader.exists(path) else null, px))
	var title := Ui.label(col, str(game.get("name", "")))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", UiTheme.CREAM)
	var pitch := Ui.para(col, tr(str(game.get("pitch", ""))), PITCH_WIDTH)
	pitch.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pitch.add_theme_color_override("font_color", UiTheme.CREAM)
	# A button lays out nothing inside it, so it takes the size of its contents, and never less than a fingertip.
	var fit := func(): b.custom_minimum_size = inner.get_combined_minimum_size().max(Vector2.ONE * Windowing.touch_px())
	inner.minimum_size_changed.connect(fit)
	fit.call()
	return b


## A game's icon, drawn on whole screen pixels at its chosen width and centred in the room it takes in the layout.
class Icon extends Control:
	var texture: Texture2D
	var screen_px := 256

	func _init(picture: Texture2D, px: int) -> void:
		texture = picture
		screen_px = px
		mouse_filter = MOUSE_FILTER_IGNORE
		texture_filter = TEXTURE_FILTER_NEAREST
		size_flags_horizontal = SIZE_SHRINK_CENTER
		custom_minimum_size = Vector2.ONE * ceilf(float(px) / Windowing.ui_scale)
		set_notify_transform(true)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_TRANSFORM_CHANGED:
			queue_redraw()

	func _draw() -> void:
		if texture == null:
			return
		var screen := get_global_transform_with_canvas()
		var drawn := Vector2.ONE * screen_px / screen.get_scale()
		var corner := ((size - drawn) / 2.0).floor()
		var at := screen * corner
		draw_texture_rect(texture, Rect2(corner + (at.round() - at) / screen.get_scale(), drawn), false)
