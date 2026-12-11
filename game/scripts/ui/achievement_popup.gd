extends Control
## Earned achievements slide in from the right edge on a small parchment card with a laurel wreath, one after another,
## and slide away again after a few seconds; clicking a card sends it away early. The card stands in the sky just below
## the buttons in the top-right corner, where it never covers the cart, the fields or Uncle Marcus. A card earned while a
## window is open waits until the windows close, so it never lands over one.

const LAUREL := preload("res://assets/sprites/icons32/laurel.png")
const MARGIN := 6.0
const HOLD := 5.0

## The interface element the card stands below; without one it sits at the top edge.
var below: Control
## Interface the card must not cover when there is no room below `below` and it stands beside it instead.
var clear_of: Array = []
## Supplied by the HUD: true while a window is open, when no card slides in and one showing lets clicks through to it.
var window_open: Callable
## While true, cards wait in the queue and a card on its way stops where it is, such as while the title screen is up.
var hold := false:
	set(value):
		hold = value
		if _tween and _tween.is_valid():
			if hold:
				_tween.pause()
			else:
				_tween.play()
		if not hold and _card == null:
			_next()
var _queue: Array = []
var _card: PanelContainer
var _tween: Tween


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## True when no card is showing or waiting.
func idle() -> bool:
	return _card == null and _queue.is_empty()


func add(a: Dictionary) -> void:
	_queue.append(a)
	if _card == null and not hold:
		_next()


func _next() -> void:
	if _queue.is_empty() or hold or _card != null or _window_up():
		return
	var a: Dictionary = _queue.pop_front()
	move_to_front()
	Audio.play("flourish", -6.0)
	_card = PanelContainer.new()
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	add_child(_card)
	var frame := _card.get_theme_stylebox("panel").duplicate() as StyleBox
	for side in [SIDE_LEFT, SIDE_RIGHT]:
		frame.set_content_margin(side, 6)
	# The font leaves room above its letters but none below, so the bottom gets the extra pixel.
	frame.set_content_margin(SIDE_TOP, 5)
	frame.set_content_margin(SIDE_BOTTOM, 7)
	_card.add_theme_stylebox_override("panel", frame)
	var r := Ui.row(_card)
	r.add_theme_constant_override("separation", 4)
	var wreath := TextureRect.new()
	var cropped := AtlasTexture.new()
	cropped.atlas = LAUREL
	cropped.region = Rect2(Hit.used_rect(LAUREL))
	wreath.texture = cropped
	wreath.custom_minimum_size = cropped.region.size
	wreath.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wreath.pivot_offset = (cropped.region.size / 2.0).round()
	wreath.scale = Vector2(0.3, 0.3)
	r.add_child(wreath)
	var words := Ui.column(r)
	words.add_theme_constant_override("separation", -1)
	Ui.label(words, tr("Achievement")).add_theme_color_override("font_color", UiTheme.HEADING)
	Ui.label(words, tr(String(a["name"])))
	var desc := Ui.para(words, tr(String(a.get("desc", ""))), 140)
	desc.add_theme_color_override("font_color", UiTheme.MUTED)
	# A description that wraps keeps the same tight line spacing as the lines above it.
	desc.add_theme_constant_override("line_spacing", -1)
	# Its parts leave the pointer to the card, so the card alone decides whether clicks go through to a window under it.
	for part in _card.find_children("*", "Control", true, false):
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var card := _card
	card.position = Vector2(size.x, size.y)
	# A wrapped description only knows its height once laid out, so the card is measured a frame later, still out of sight.
	await get_tree().process_frame
	card.reset_size()
	var rest := _rest(card.size)
	card.position.y = rest.y
	card.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and card == _card:
			_leave())
	_tween = create_tween()
	_tween.tween_method(func(x: float): card.position.x = roundf(x), size.x, rest.x, 0.5) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# The wreath springs open once the card has landed.
	_tween.tween_property(wreath, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_interval(HOLD)
	_tween.tween_callback(_leave)
	if hold:
		_tween.pause()


## Sends the card showing on its way, as a click on it does; true if there was one.
func dismiss() -> bool:
	if _card == null:
		return false
	_leave()
	return true


func _leave() -> void:
	if _tween:
		_tween.kill()
	var card := _card
	_tween = create_tween()
	_tween.tween_method(func(x: float): card.position.x = roundf(x), card.position.x, size.x + 4.0, 0.3) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_callback(func():
		card.queue_free()
		_card = null)
	_tween.tween_interval(0.25)
	_tween.tween_callback(_next)


func _process(_delta: float) -> void:
	# The buttons above can change size with the interface size setting, so the card keeps to just below them.
	if _card:
		_card.position.y = _rest(_card.size).y
		_card.mouse_filter = Control.MOUSE_FILTER_IGNORE if _window_up() else Control.MOUSE_FILTER_STOP
	elif not _queue.is_empty() and not hold:
		_next()


func _window_up() -> bool:
	return window_open.is_valid() and window_open.call()


## The stretch of screen the card showing slides along, from where it lands to the right edge, or an empty rect.
func card_rect() -> Rect2:
	if _card == null or not _card.is_visible_in_tree():
		return Rect2()
	var left := _rest(_card.size).x
	return Rect2(global_position + Vector2(left, _card.position.y), Vector2(size.x - left, _card.size.y))


## Where a card of this size comes to rest: just below the buttons in the top-right corner, or beside them where the
## screen is too short for that, as on a phone, and always clear of the screen's edges and a phone's rounded corners.
func _rest(card: Vector2) -> Vector2:
	var right := size.x - MARGIN - Windowing.safe_bottom_right.x
	var bottom := size.y - MARGIN - Windowing.safe_bottom_right.y
	var spot := Rect2(Vector2(right - card.x, MARGIN + Windowing.safe_top_left.y), card)
	if below and below.visible:
		spot.position.y = below.position.y + below.size.y + MARGIN
		if spot.end.y > bottom:
			spot.position = Vector2(below.position.x - MARGIN - card.x, below.position.y)
			for c in clear_of:
				if c and c.visible and c.get_rect().intersects(spot):
					spot.position.y = c.get_rect().end.y + MARGIN
	spot.position.y = minf(spot.position.y, bottom - card.y)
	return spot.position.round()
