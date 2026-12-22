extends CanvasLayer
## A store screenshot's caption on the game's own panel, in the room --phone-insets keeps clear above the interface.

## The caption's letters are drawn this many estate pixels to each of the font's own, so they read on a small preview.
const LETTER := 2

var text := ""
## "fusion" draws the caption in the game's 10-pixel font, which has lower-case letters; anything else in Silkscreen.
var font_name := ""


func _ready() -> void:
	layer = 90
	var s := float(Windowing.scale)
	scale = Vector2(s, s)
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiTheme.build()
	root.size = (get_viewport().get_visible_rect().size / s).floor()
	add_child(root)
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(panel)
	var label := Label.new()
	label.text = text
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var font: Font = UiTheme.ten_pixel_font() if font_name == "fusion" else UiTheme.ui_font("en")
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", (10 if font_name == "fusion" else 8) * LETTER)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# The panel's own margin suits a window's small print, so the large letters get room of their own at the sides.
	var room_at_sides := MarginContainer.new()
	room_at_sides.add_theme_constant_override("margin_left", 3 * LETTER)
	room_at_sides.add_theme_constant_override("margin_right", 3 * LETTER)
	room_at_sides.add_child(label)
	panel.add_child(room_at_sides)
	await get_tree().process_frame
	panel.size = panel.get_combined_minimum_size()
	# The caption sits halfway between the top of the picture and the top of the interface's panels.
	var room := (Windowing.safe_top_left.y + 4.0) * Windowing.ui_scale / s
	panel.position = Vector2(floorf((root.size.x - panel.size.x) / 2.0), floorf((room - panel.size.y) / 2.0))
