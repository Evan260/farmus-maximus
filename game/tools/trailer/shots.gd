extends Node
## The trailer's scripted shots: each one sets the estate up, moves the camera and clicks things with a drawn pointer,
## so tools/trailer/make_trailer.py can record it in movie mode the same way every time.
## Started by the Dev autoload with --trailer-shot=NAME; the shot list and timings are in make_trailer.py.

## The estate scene, supplied by the Dev autoload.
var m: Node
var shot := ""
var _pointer: Sprite2D
var _young := false
## Seconds between the villa's stages in the quick ruin-to-estate shot: two beats of the trailer's music.
const STAGE_SECONDS := 1.714
## One beat of the trailer's music, in seconds.
const BEAT := 0.857
## How far a building is framed to the left of the middle, in game pixels, so the window it opens does not hide it.
const WINDOW_CLEARANCE := 115.0
## True in the narrow portrait view of the short cut, where each shot frames its subject rather than a whole zone.
var _narrow := false
var _ring: Sprite2D
## The helper the camera stays with, if any.
var _followed: Node2D
## A phone has no mouse pointer, so with the phone's interface each tap shows as a fingertip on the glass instead.
var _touch := Windowing.phone
## The ring spreading from a tap on a phone, one picture for each whole pixel it grows.
var _ripples: Array[Texture2D] = []


func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	_pointer = Sprite2D.new()
	_pointer.texture = _fingertip() if _touch else _arrow()
	_pointer.centered = _touch
	_pointer.scale = Vector2.ONE * Windowing.scale
	_pointer.visible = false
	if _touch:
		_pointer.modulate.a = 0.0
	layer.add_child(_pointer)
	_ring = Sprite2D.new()
	_ring.texture = _ring_texture()
	_ring.scale = Vector2.ONE * Windowing.scale
	_ring.modulate.a = 0.0
	layer.add_child(_ring)
	for radius in range(6, 12):
		_ripples.append(_ripple_texture(radius))
	# The edit's sound levels are balanced for effects recorded at a quarter of full volume.
	Audio.volumes["Effects"] = 0.25
	Audio._apply("Effects")
	# The real mouse plays no part: wherever it rests on the desktop would otherwise light up what it is over. The
	# estate's hover is pinned off the map, so a click's own hover check finds nothing under it either.
	get_tree().root.set_disable_input(true)
	m._pad_point = Vector2(-INF, -INF)
	# The estate's own setup runs first, then the shot takes over.
	await get_tree().process_frame
	await get_tree().process_frame
	# The mouse can reach the window in the first frames, before input is shut off, so what it lit up is put out.
	m._update_hover(m._pad_point)
	_narrow = m._view_size().x < 300
	# The Triumph's wreath and the enlarged storehouse belong on the finished estate, not on the young farm.
	_young = Game.villa_stage < Game.villa_stages().size()
	# Its storehouse is the small first one, holding what a young farm would, so it has room for the harvest.
	if _young:
		Game.levels["storage"] = 1
		Game.storage = {"lavender": 7, "bread": 4, "olive_oil": 2, "dried_lavender": 3, "stone": 4, "timber": 2}
		m._dress_storehouse()
	# Every working building has a batch on, so the mill turns, the presses work and the oven burns while in view.
	if not m.hud.visible:
		for id in Game.buildings:
			if Game.buildings[id]["state"] == "working":
				for item in Game.current_recipe(id).get("in", {}):
					Game.add_item(String(item), 40, true)
				Game.load_building(id)
	if m.hud.visible:
		Game.aureus = 0
		# The cart parks along the bottom edge, where the toolbar would hide it; the interface shows it again each frame.
		if shot != "plant":
			m.hud._toolbar.modulate.a = 0.0
	# Shots such as the town or the house are set up wholly by their launch flags and have no script of their own.
	if has_method("_shot_" + shot):
		call("_shot_" + shot)


## The wreath is hidden rather than the Triumph taken away, which the game would award again with a fanfare.
func _process(_delta: float) -> void:
	if _young and m.villa._wreath:
		m.villa._wreath.visible = false
	if _followed:
		_look_at(lerpf(m.cam_x + m._view_size().x / 2.0, _followed.position.x, 0.06))


# Shots -------------------------------------------------------------------

## The finished estate at golden hour with its interface, and the dog on the path in front of the farmhouse is petted.
func _shot_estate() -> void:
	_look_at(Estate.VILLA_BASE.x)
	m.dog.position.x = Estate.VILLA_BASE.x - 28.0
	m.dog.sprite.flip_h = false
	m.dog._state = "sit"
	m.dog._timer = 60.0
	m.dog.sprite.play("sit")
	await _wait(2.4)
	await _click_on(m.dog.position + Vector2(0, -12), true, m.dog.pet)


## The farm as Uncle Marcus left it: the ruined farmhouse behind bare beds.
func _shot_ruin() -> void:
	for i in Game.plots.size():
		if Game.plots[i]["zone"] == "home":
			Game.plots[i]["crop"] = ""
			Game.plots[i]["growth"] = 0.0
	_look_at(Estate.VILLA_BASE.x if _narrow else Estate.HOME + 240)
	_pan(10.0 if _narrow else 18.0, 6.0)


## The core loop by hand: pick the lavender in bloom, then sow the empty beds.
func _shot_plant() -> void:
	for i in Game.plots.size():
		if Game.plots[i]["zone"] == "home" and not Game.plots[i]["unlocked"]:
			Game.plots[i]["unlocked"] = true
			Game.plots[i]["crop"] = ""
	_look_at(Estate.HOME + 200)
	await _wait(1.6)
	_pointer.visible = true
	_pointer.position = Vector2(_screen(Vector2(m.cam_x + m._view_size().x / 2.0 + 10, 200)))
	# Picking a tool clicks, which would be heard with no tap seen for it, so the basket already in hand is kept.
	if m.hud.tool != "harvest":
		m.hud.select_tool("harvest")
	for v in _beds_in_view(func(i): return Game.plot_visual(i) == "bloom").slice(0, 3):
		await _click_plot(v)
	# A phone keeps its tools folded into the corner button, so the seed is picked from the row that button opens.
	if _touch:
		await _press(m.hud._tool_corner)
		await _wait(0.3)
		await _press(m.hud._tool_buttons["seed:lavender"])
	else:
		m.hud.select_tool("seed:lavender")
	for v in _beds_in_view(func(i): return Game.plot_visual(i) == "empty").slice(0, 2):
		await _click_plot(v)


## The cart sets off for market with the day's goods.
func _shot_cart() -> void:
	_look_at(Estate.CART_HOME_X + 170)
	_pack_market_goods()
	await _wait(1.8)
	Game.send_cart()


## The cart comes home from market with the takings; the road is long, so the clip is cut from its last stretch.
## The game pays as the trip ends, before the cart is back in view, so here the coins arrive with the cart instead.
func _shot_coins() -> void:
	_look_at(Estate.CART_HOME_X + 170)
	Game.cart_returned.connect(func(value: int) -> void:
		Game.coins -= value
		await m._rig_tween.finished
		Game.coins += value, CONNECT_ONE_SHOT)
	# The cart is packed and sent off unseen, so it pays exactly what the cart shot's toast says it left with.
	_pack_market_goods()
	Game.set_block_signals(true)
	Game.send_cart()
	Game.set_block_signals(false)
	Game.cart.merge({"time_left": 0.2, "load": []}, true)


## The load both cart shots share. Today's favourites are random, so they are cleared to price it alike in each recording.
func _pack_market_goods() -> void:
	Game.market.favourites = []
	Game.storage = {"bread": 14, "olive_oil": 14, "honey": 12, "dried_lavender": 10, "stone": 4, "timber": 2}


## The farmhand at work in the home beds; the narrow view finds her before the part that is used.
func _shot_helper() -> void:
	_look_at(Estate.HOME + 240)
	if _narrow and m._helpers.has("farmhand"):
		await _wait(1.3)
		var hand: Node2D = m._helpers["farmhand"]
		_look_at(hand.position.x)
		# Close up there is no room for the pets to wander past her: the dog sits a little behind her, on the side she
		# is walking away from, and the cat is out of sight.
		var behind := 1.0 if hand.sprite.flip_h else -1.0
		m.dog.position.x = hand.position.x + 46.0 * behind
		m.dog.sprite.flip_h = behind > 0.0
		m.dog._state = "sit"
		m.dog._timer = 60.0
		m.dog.sprite.play("sit")
		m.cat.position.x = m.cam_x - 80.0


## The yard at dusk, the bakery's ovens alight.
func _shot_bakery() -> void:
	Game.buildings["bakery"]["state"] = "working"
	Game.add_item("flour", 40, true)
	Game.load_building("bakery")
	Game.building_changed.emit("bakery")
	_look_at(_building_x("bakery") if _narrow else Game.zone_info("yard")["x"] + 240)


## The first restoration: scaffold goes up round the ruin, among bare beds, and comes down on the restored farmhouse.
func _shot_restore(after := 1.0, building := 2.4) -> void:
	for i in Game.plots.size():
		if Game.plots[i]["zone"] == "home":
			Game.plots[i]["crop"] = ""
			Game.plots[i]["growth"] = 0.0
	_shot_villa(after, building)


## The ruin held under the Google Play video's first two captions, then restored, so the story needs no cut or card.
func _shot_rebuild() -> void:
	_shot_restore(6.2, 1.8)
	_look_at(Estate.VILLA_BASE.x - 16.0)
	_pan(16.0, 6.0)


## The last stage: the scaffold comes down on the grand estate.
func _shot_grand() -> void:
	_shot_villa()


## The villa grows: the scaffold rises after `after` seconds and comes down on the next stage `building` seconds on.
func _shot_villa(after := 1.0, building := 2.4) -> void:
	_look_at(Estate.VILLA_BASE.x)
	# The demo farm builds five times faster than the game; here the scaffold has time to rise before the reveal.
	Game.build_speed = 1.0
	# The young farm's small storehouse holds no building materials, so the stage's stone, timber, tiles and bread are
	# brought in for it.
	for item in ["stone", "timber", "tiles", "bread"]:
		Game.add_item(item, 30, true)
	await _wait(after)
	Game.upgrade_villa()
	Game.build_speed = float(Game.villa_build["time_left"]) / building


func _shot_pasture() -> void:
	_look_at(Game.zone_info("pasture")["x"] + 240)


func _shot_vineyard() -> void:
	_look_at(_building_x("wine_press") if _narrow else Game.zone_info("vineyard")["x"] + 240)
	_pan(-12.0 if _narrow else -30.0, 6.0)


func _shot_grove() -> void:
	_look_at(Game.zone_info("grove")["x"] + 240)


## The hoopoe drops into the middle of the view, is clicked, calls and flies off.
func _shot_hoopoe() -> void:
	_look_at(Estate.HOME + 240)
	await _wait(1.0)
	var bird: Sprite2D = m._wildlife._hoopoe
	var middle: float = m.cam_x + m._view_size().x / 2.0
	m._wildlife.land_hoopoe(Rect2(middle - 40, 0, 80, 270))
	bird.position = Vector2(middle, 277)
	bird.flip_h = false
	await _wait(1.2)
	await _click_on(bird.position + Vector2(-2, -8))


## Inside the farmhouse by night, the fire lit and the dog stroked; the house's own top bar is hidden.
func _shot_inside() -> void:
	await _wait(0.2)
	m.interior._ui_root.get_child(0).modulate.a = 0.0


## The dog on the path is petted, and hearts rise. The camera finds the dog before the part the trailer uses.
func _shot_pet() -> void:
	# Close up, a helper walking past would stand in front of the dog.
	if _narrow:
		for helper in m._helpers.values():
			helper.visible = false
	await _wait(1.4)
	_look_at(m.dog.position.x)
	await _wait(0.6)
	await _click_on(m.dog.position + Vector2(0, -8), true, m.dog.pet)


## A whole day passes in a few seconds while the helpers keep at it.
func _shot_timelapse() -> void:
	_look_at(Estate.VILLA_BASE.x if _narrow else Estate.HOME + 240)
	Game.speed = 160.0


## The whole of one day at the villa, an hour of game time to each beat of the music, so the edit can caption the hours.
func _shot_full_day() -> void:
	_look_at(Estate.VILLA_BASE.x)
	Game.calendar.weather = "sun"
	Game.calendar.weather_left = 9999.0
	Game.speed = Game.day_seconds() / (24.0 * BEAT)


func _shot_staff_farmhand() -> void:
	_follow("farmhand")


func _shot_staff_beekeeper() -> void:
	_follow("beekeeper")


func _shot_staff_presser() -> void:
	_follow("presser")


func _shot_staff_stablehand() -> void:
	_follow("stablehand")


## Starts on a helper and stays with them as they go about their work.
func _follow(id: String) -> void:
	_followed = m._helpers[id]
	_look_at(_followed.position.x)


## The finished estate by night: lamplit windows, fireflies, the Milky Way.
func _shot_night() -> void:
	_look_at(Estate.VILLA_BASE.x + 30 if _narrow else Estate.HOME + 420)
	_pan(-30.0 if _narrow else -60.0, 9.0)


## The view behind the logo at the end: the vineyard hills at dusk.
func _shot_endcard() -> void:
	_look_at(Game.zone_info("vineyard")["x"] + 240)


## The farm as a strip along the bottom of a desktop, the villa in the middle and the helpers at work around it.
func _shot_desk() -> void:
	_look_at(Estate.VILLA_BASE.x)


# Dev log shots: each frames one part of the finished estate close up, for the narrated dev log shorts.

## The vineyard slope and the hills behind it at golden hour, drifting slowly to the left.
func _shot_dev_hills() -> void:
	_look_at(Game.zone_info("vineyard")["x"] + 260)
	_pan(-40.0, 8.0)


func _shot_dev_cellar() -> void:
	_look_at(_building_x("cellar"))
	_pan(-8.0, 6.0)


## The presser treading grapes in the wine press.
func _shot_dev_press() -> void:
	_look_at(_building_x("wine_press"))


func _shot_dev_bakery() -> void:
	_shot_bakery()


## The cart sets off for market loaded with the cellar's wine.
func _shot_dev_cart() -> void:
	_look_at(Estate.CART_HOME_X + 120)
	Game.market.favourites = []
	Game.storage = {"aged_wine": 14, "young_wine": 12}
	await _wait(1.6)
	Game.send_cart()


## The vineyard at dusk, the light going, as quiet as the estate gets.
func _shot_dev_dusk() -> void:
	_look_at(Game.zone_info("vineyard")["x"] + 200)
	_pan(-14.0, 10.0)


## Day 1 of the dev log, played out on the estate by day_one.gd on the narrator's words.
func _shot_dev_day1() -> void:
	_look_at(Estate.VILLA_BASE.x)
	var day: Node = load("res://tools/trailer/day_one.gd").new()
	day.m = m
	add_child(day)


## Day 2 of the dev log: the scaffold rises round the ruin and comes down on the restored farmhouse and its new roof.
func _shot_dev_roof() -> void:
	_shot_restore(3.6, 2.2)


## The dog trots along the path in front of the restored farmhouse, the camera with it, leaving paw prints behind it.
func _shot_dev_roof_dog() -> void:
	var dog: Node2D = m.dog
	dog.position.x = Estate.VILLA_BASE.x - 60.0
	_look_at(dog.position.x)
	await _wait(0.4)
	dog._state = "walk"
	dog._target_x = Estate.VILLA_BASE.x + 80.0
	dog.sprite.flip_h = false
	dog.sprite.play("walk")
	_followed = dog
	var last := dog.position.x
	var left := true
	while dog.position.x < dog._target_x - 1.0:
		await get_tree().process_frame
		if dog.position.x - last >= 9.0:
			last = dog.position.x
			left = not left
			_paw_print(dog, Vector2(dog.position.x - 4.0, dog.position.y + (-1.0 if left else 2.0)))


## A paw print pressed into the path, drawn under the dog that left it.
func _paw_print(dog: Node2D, at: Vector2) -> void:
	var img := Image.create(5, 4, false, Image.FORMAT_RGBA8)
	var mark := Color(0.17, 0.1, 0.06, 0.95)
	for px in [Vector2i(1, 0), Vector2i(3, 0), Vector2i(0, 1), Vector2i(4, 1), Vector2i(1, 2), Vector2i(2, 2), Vector2i(3, 2), Vector2i(1, 3), Vector2i(2, 3), Vector2i(3, 3)]:
		img.set_pixelv(px, mark)
	var paw := Sprite2D.new()
	paw.texture = ImageTexture.create_from_image(img)
	paw.centered = false
	paw.position = at.round() - Vector2(2, 3)
	dog.get_parent().add_child(paw)
	dog.get_parent().move_child(paw, dog.get_index())


## The dog sits in front of the restored farmhouse, framed from the first frame, and is petted after a few seconds.
func _shot_dev_roof_pet() -> void:
	for helper in m._helpers.values():
		helper.visible = false
	var dog: Node2D = m.dog
	dog.position.x = Estate.VILLA_BASE.x + 24.0
	dog.sprite.flip_h = true
	dog._sit()
	dog._timer = 60.0
	_look_at(Estate.VILLA_BASE.x)
	await _wait(3.0)
	await _click_on(dog.position + Vector2(0, -8), true, dog.pet)


## Day 3: the night sky over the farmhouse, the northern lights fading in six seconds into the shot.
func _shot_dev_aurora() -> void:
	_look_at(Estate.VILLA_BASE.x)
	_fade_aurora(6.0, 1.6)


## The sky sets the lights after every node has run, so the fade is laid over them just before each frame is drawn.
func _fade_aurora(at: float, seconds: float) -> void:
	var sky: Node = m._sky_view
	var first := Engine.get_frames_drawn()
	var lay_over := func() -> void:
		var fade := clampf(((Engine.get_frames_drawn() - first) / 30.0 - at) / seconds, 0.0, 1.0)
		(sky._aurora.material as ShaderMaterial).set_shader_parameter("amount", sky._aurora_amount * fade * fade)
		sky._aurora.visible = fade > 0.0 and sky._aurora_amount > 0.01
	RenderingServer.frame_pre_draw.connect(lay_over)
	# The sky goes before the server stops drawing, so the fade lets go of it first.
	tree_exiting.connect(func() -> void: RenderingServer.frame_pre_draw.disconnect(lay_over))


## Day 5: the yard, where the sundial drops into place six seconds into the shot.
func _shot_dev_sundial() -> void:
	var x := float(Game.decoration_info("sundial")["x"])
	_look_at(x)
	var decor: Node = _decor_view()
	var dial: Sprite2D = decor._shown["sundial"]["sprite"]
	var shade: Sprite2D = decor.get_child(dial.get_index() - 1)
	var base := Vector2(x, float(Game.decoration_info("sundial")["y"]))
	var homes := [dial.position, shade.position]
	for node in [dial, shade]:
		node.visible = false
	await _wait(6.0)
	for node in [dial, shade]:
		node.visible = true
	create_tween().tween_method(func(k: float) -> void:
		for i in 2:
			var node: Sprite2D = [dial, shade][i]
			node.scale = Vector2(k, k)
			node.position = base + (Vector2(homes[i]) - base) * k, 0.0, 1.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await _wait(0.3)
	m._dust(base, 12)


## The yard's day races by, the light swinging from morning to evening across the sundial.
func _shot_dev_sundial_day() -> void:
	_look_at(float(Game.decoration_info("sundial")["x"]))
	Game.calendar.weather = "sun"
	Game.calendar.weather_left = 9999.0
	Game.speed = 60.0


func _decor_view() -> Node:
	for c in m.world.get_children():
		if c.get_script() == preload("res://scripts/world/decor_view.gd"):
			return c
	return null


# "Did you know" short shots: small things the estate really does, each set up to happen in the first seconds.

## The hoopoe lands on the path up to the farmhouse door, is clicked, calls and flies off.
func _shot_dyk_hoopoe() -> void:
	for helper in m._helpers.values():
		helper.visible = false
	m.dog.position.x = Estate.VILLA_BASE.x - 70.0
	_look_at(Estate.VILLA_BASE.x)
	await _wait(0.8)
	var bird: Sprite2D = m._wildlife._hoopoe
	m._wildlife.land_hoopoe(Rect2(Estate.VILLA_BASE.x - 1, 0, 2, 270))
	bird.position = Vector2(Estate.VILLA_BASE.x + 2, 254)
	bird.flip_h = false
	await _wait(1.0)
	await _click_on(bird.position + Vector2(-2, -8))
	await _wait(0.6)
	_pointer.visible = false


## Rain over the farmhouse clears, and a rainbow gathers over the hills; the game shows one after some showers by day.
func _shot_dyk_rainbow() -> void:
	_look_at(Estate.VILLA_BASE.x)
	await _wait(1.8)
	Game.calendar.weather = "sun"
	Game.calendar.weather_left = 9999.0
	Game.calendar.wet_left = 0.0
	Game.weather_changed.emit("sun", "rain")
	var fx: Node = m._sky_view.fx
	fx.show_rainbow(0.0)
	# Its top over the left of the farmhouse, so one end comes down to the hills in the narrow view.
	fx._rainbow_x = 70.0
	# The bow gathers over ten seconds in the game; here it comes through in under three.
	create_tween().tween_method(func(age: float) -> void: fx._rainbow_age = age, 0.0, 10.0, 2.6)


## Nightfall at the farmhouse: the dog and the cat get up from the path and go indoors to sleep.
func _shot_dyk_bedtime() -> void:
	for helper in m._helpers.values():
		helper.visible = false
	_look_at(Estate.VILLA_BASE.x)
	m.dog.position.x = Estate.VILLA_BASE.x - 52.0
	m.dog.sprite.flip_h = false
	m.dog._sit()
	m.dog._timer = 60.0
	m.cat.position = Vector2(Estate.VILLA_BASE.x + 46.0, 268)
	m.world.move_child(m.cat, -1)
	m.cat._sit(60.0)
	# The evening is run on quickly until the light goes, then the pets keep their own pace.
	Game.speed = 40.0
	while not Game.is_night():
		await get_tree().process_frame
	Game.speed = 1.0


## A fox trots across the meadow at the estate's west end, and runs off when it is clicked.
const FOX_FIELD := 240.0
func _shot_dyk_fox() -> void:
	_look_at(FOX_FIELD)
	var w: Node = m._wildlife
	var fox: AnimatedSprite2D = w._fox
	w._rare_timer = 9999.0
	w._fox_dir = 1.0
	fox.flip_h = false
	fox.position = Vector2(m.cam_x + 30.0, 262)
	fox.visible = true
	fox.play()
	await _wait(2.6)
	await _click_on(fox.position + Vector2(14, -6), true, func() -> void: w.startle_fox(fox.position + Vector2(-20, 0)))
	await _wait(0.5)
	_pointer.visible = false


## The bakery in the dead of night, its oven still burning.
func _shot_bread_night() -> void:
	_shot_bakery()


## The cart sets off for market loaded with the bakery's bread.
func _shot_bread_cart() -> void:
	_look_at(Estate.CART_HOME_X + 120)
	Game.market.favourites = []
	Game.storage = {"bread": 16, "herb_bread": 10}
	# The finished estate keeps its bread back for building; here all of it is for sale.
	Game.keep_goods = {}
	await _wait(1.6)
	Game.send_cart()


## The square picture for the game's social media profiles: the finished villa centred, as it shows in a circle.
func _shot_profile() -> void:
	_look_at(Estate.VILLA_BASE.x)


## The bakery by hand: the pointer opens its window, loads the flour, and the oven fires and turns out bread. The miller
## is away, so the window shows its Load button rather than the helper who would keep it loaded.
func _shot_bakery_ui() -> void:
	Game.helpers.erase("miller")
	if m._helpers.has("miller"):
		m._helpers["miller"].queue_free()
		m._helpers.erase("miller")
	var b: Dictionary = Game.buildings["bakery"]
	b["state"] = "working"
	b["queue"] = []
	b["busy"] = false
	Game.building_changed.emit("bakery")
	# A storehouse with room for the bread, and the oven framed to the left of the window that opens over the middle.
	Game.levels["storage"] = 3
	Game.add_item("flour", 16, true)
	_look_at(_building_x("bakery") + WINDOW_CLEARANCE)
	await _wait(1.6)
	# The trader sets the cart off as the shot starts, and its message would fade out across the window about to open.
	if m.hud._toast_tween:
		m.hud._toast_tween.kill()
	m.hud._toast.modulate.a = 0.0
	await _click_on(_building_centre("bakery"), false)
	await _wait(0.7)
	await _press(m.hud._building._load)
	# A batch takes a minute; here it is all but baked once the oven is lit, so the bread comes out in view.
	await _wait(0.8)
	b["progress"] = float(Game.current_recipe("bakery").get("seconds", 60)) - 0.9


## Selling at the market stalls by hand: each sale rings up its coins.
func _shot_market_ui() -> void:
	Game.keep_goods = {}
	Game.market.pack_cart()
	await _wait(1.2)
	var stalls: Rect2 = m.market.SPOTS[0]["rect"]
	_pointer.visible = true
	_pointer.position = _town_screen(stalls.get_center() + Vector2(-40, 40))
	await _move_screen(_town_screen(stalls.get_center()))
	await _tap()
	m.market._open("Stalls")
	await _wait(0.8)
	for k in 3:
		var sell := _find_button(m.market._list, tr("Sell all"))
		if sell == null:
			break
		await _press(sell)
		await _wait(0.5)


## An offering at the household shrine: the bell rings and a god blesses the estate.
func _shot_shrine_ui() -> void:
	Game.blessing = {}
	_look_at(_building_x("lararium") + WINDOW_CLEARANCE)
	await _wait(1.6)
	await _click_on(_building_centre("lararium"), false)
	await _wait(0.8)
	await _press(_find_button(m.hud._building, tr("Offer")))


## The farm from ruin to grand estate in a few seconds: each stage arrives with its dust, its flash and its sound,
## and the beds fill and bloom as it grows.
func _shot_stages() -> void:
	for i in Game.plots.size():
		if Game.plots[i]["zone"] == "home":
			Game.plots[i]["crop"] = ""
			Game.plots[i]["growth"] = 0.0
	_look_at(Estate.VILLA_BASE.x)
	await _wait(2.0)
	var crops := ["lavender", "lavender_violet", "lavender", "lavender_white", "lavender_bluegrey", "wheat"]
	var decor := {5: ["planters", "lanterns"], 6: ["bench", "birdbath"], 7: ["statue", "fountain"]}
	for stage in range(2, Game.villa_stages().size() + 1):
		Game.villa_stage = stage
		var k := 0
		for i in Game.plots.size():
			var p: Dictionary = Game.plots[i]
			if p["zone"] != "home":
				continue
			k += 1
			# Each stage brings more of the beds into use, and the earlier ones closer to bloom.
			if k % 7 < stage:
				p["unlocked"] = true
				if p["crop"] == "":
					p["crop"] = crops[k % crops.size()]
				p["growth"] = minf(1.0, float(stage - 1) / 5.0) * Game.time_to_ready(p)
		for d in decor.get(stage, []):
			Game.decorations[d] = true
			Game.decoration_bought.emit(d)
		m._on_villa_finished()
		await _wait(STAGE_SECONDS)


## Strokes the cat, brought onto the path clear of the dog, and drawn in front of the plants it now stands before.
func _shot_cat() -> void:
	await _wait(1.4)
	m.cat.position = Vector2(Estate.VILLA_BASE.x - 80, 268)
	m.world.move_child(m.cat, -1)
	_look_at(m.cat.position.x)
	await _wait(0.4)
	await _click_on(m.cat.position + Vector2(0, -6), true, m.cat.pet)


## The donkey at the cart brays when patted.
func _shot_donkey() -> void:
	await _wait(1.4)
	_look_at(m._donkey.position.x)
	await _wait(0.4)
	await _click_on(m._donkey.position + Vector2(4, -16))


## A goat in the pasture bleats when patted.
func _shot_goat() -> void:
	await _wait(1.4)
	var goat: Node2D = m._pasture._goats[0]
	_look_at(goat.position.x)
	await _wait(0.4)
	# The goat's body, not its feet, where a click would fall between its legs onto whatever stands behind.
	await _click_on(goat.position + Vector2(0, -22))


## The stork on the villa roof clatters its bill when clicked.
func _shot_stork() -> void:
	await _wait(1.4)
	var middle: Vector2 = m._stork.position + m._stork.texture.get_size() / 2.0
	_look_at(middle.x)
	await _wait(0.4)
	await _click_on(middle, true, m._call_out.bind("stork", middle))


# Camera and pointer ------------------------------------------------------

## The middle of a building's doorway, for framing it in the narrow view.
func _building_x(id: String) -> float:
	for v in m.building_views:
		if v.id == id:
			return m._door_x(v)
	return m.cam_x + m._view_size().x / 2.0


func _look_at(x: float) -> void:
	m.cam_x = x - m._view_size().x / 2.0
	m._update_view()


func _pan(dx: float, seconds: float) -> void:
	var from: float = m.cam_x
	create_tween().tween_method(func(x): m.cam_x = x; m._update_view(), from, from + dx, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _screen(world: Vector2) -> Vector2:
	return ((world - Vector2(m.cam_x, m._camera.position.y)) * Windowing.scale).round()


## Beds in the middle of the view whose state matches, front row first, from left to right.
func _beds_in_view(wanted: Callable) -> Array:
	var margin := 20.0 if _narrow else 60.0
	var left: float = m.cam_x + margin
	var right: float = m.cam_x + m._view_size().x - margin
	var beds: Array = m.plot_views.filter(func(v): return v.position.x > left and v.position.x < right and wanted.call(v.index))
	beds.sort_custom(func(a, b): return a.position.y > b.position.y if a.position.y != b.position.y else a.position.x < b.position.x)
	return beds


## The pointer comes in along the path from the lower left, clicks, then drifts back down out of the way, so it never
## passes over the beds or covers what the click sets off. A click that opens a window leaves the pointer where it is.
## With answer, the click calls that animal's own response rather than leaving the game to find it under the pointer.
func _click_on(at: Vector2, drift := true, answer := Callable()) -> void:
	if not _pointer.visible:
		_pointer.visible = true
		_pointer.position = _screen(at + Vector2(-40, 10))
	await _move_to(at)
	await _tap()
	if answer.is_valid():
		answer.call()
	else:
		m._click(at)
	# A finger lifts away rather than drifting off.
	if drift and not _touch:
		await _wait(0.15)
		_move_to(at + Vector2(-26, 12))


## Moves the pointer onto a button in a window and presses it, as a player would.
func _press(button: BaseButton) -> void:
	if button == null:
		return
	_pointer.visible = true
	# The interface is drawn enlarged, so the button's centre is taken through its full transform to the screen.
	await _move_screen((button.get_global_transform_with_canvas() * (button.size / 2.0)).round())
	await _tap()
	button.pressed.emit()


## The first button under a node with the given label, or null.
func _find_button(root: Node, label: String) -> Button:
	for child in root.find_children("*", "Button", true, false):
		if child is Button and child.text == label and child.is_visible_in_tree():
			return child
	return null


func _building_centre(id: String) -> Vector2:
	for v in m.building_views:
		if v.id == id:
			return v.world_rect().get_center()
	return Vector2(m.cam_x, 200)


## A point in the market town's painting, on screen.
func _town_screen(at: Vector2) -> Vector2:
	return (at * m.market._scene.scale.x + m.market._scene.position).round()


## A bed in bloom is clicked on its flowers, an empty one on the soil of the bed itself.
func _click_plot(v: Node2D) -> void:
	await _move_to(v.position + Vector2(15, -6 if Game.plot_visual(v.index) == "bloom" else -1))
	await _tap()
	m._click_plot(v.index)
	await _wait(0.25)


func _move_to(world: Vector2) -> void:
	await _move_screen(_screen(world))


func _move_screen(to: Vector2) -> void:
	# A finger is off the glass between taps, so it is not seen travelling.
	if _touch:
		_pointer.position = to
		await _wait(0.25)
		return
	var t := create_tween()
	t.tween_property(_pointer, "position", to, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await t.finished


## The pointer dips a pixel and a small ring spreads from its tip, so a click reads on screen.
func _tap() -> void:
	if _touch:
		_touch_down()
		await _wait(0.08)
		return
	_pointer.position.y += Windowing.scale
	_ring.position = _pointer.position
	_ring.scale = Vector2.ONE * Windowing.scale * 0.5
	_ring.modulate.a = 1.0
	var t := create_tween().set_parallel()
	t.tween_property(_ring, "scale", Vector2.ONE * Windowing.scale * 1.2, 0.3)
	t.tween_property(_ring, "modulate:a", 0.0, 0.3)
	await _wait(0.08)
	_pointer.position.y -= Windowing.scale


## The fingertip shows where the screen is touched and a ring spreads from it a whole pixel at a time, then both fade.
func _touch_down() -> void:
	_pointer.visible = true
	_pointer.modulate.a = 1.0
	_ring.position = _pointer.position
	_ring.scale = Vector2.ONE * Windowing.scale
	var spread := create_tween()
	for k in _ripples.size():
		spread.tween_callback(func() -> void:
			_ring.texture = _ripples[k]
			_ring.modulate.a = 1.0 - float(k) / _ripples.size())
		spread.tween_interval(0.05)
	spread.tween_callback(func() -> void: _ring.modulate.a = 0.0)
	create_tween().tween_property(_pointer, "modulate:a", 0.0, 0.2).set_delay(0.15)


## A fingertip pressed on the glass: a pale disc ringed in cream and then ink, so it shows on light and dark alike.
static func _fingertip() -> Texture2D:
	var img := Image.create(11, 11, false, Image.FORMAT_RGBA8)
	for y in 11:
		for x in 11:
			var d := Vector2(x - 5, y - 5).length()
			if d < 3.5:
				img.set_pixel(x, y, Color(0.99, 0.95, 0.86, 0.45))
			elif d < 4.5:
				img.set_pixel(x, y, Color(0.99, 0.95, 0.86, 0.95))
			elif d < 5.5:
				img.set_pixel(x, y, Color(0.29, 0.18, 0.14, 0.6))
	return ImageTexture.create_from_image(img)


static func _ripple_texture(radius: int) -> Texture2D:
	var side := radius * 2 + 3
	var img := Image.create(side, side, false, Image.FORMAT_RGBA8)
	var middle := float(radius + 1)
	for y in side:
		for x in side:
			var d := Vector2(x - middle, y - middle).length()
			if absf(d - radius) < 0.5:
				img.set_pixel(x, y, Color(0.99, 0.95, 0.86, 0.9))
			elif absf(d - radius - 1.0) < 0.5:
				img.set_pixel(x, y, Color(0.29, 0.18, 0.14, 0.45))
	return ImageTexture.create_from_image(img)


## The familiar arrow pointer, drawn in the interface's ink and parchment.
static func _arrow() -> Texture2D:
	var rows := [
		"X.........",
		"XX........",
		"XoX.......",
		"XooX......",
		"XoooX.....",
		"XooooX....",
		"XoooooX...",
		"XooooooX..",
		"XoooooooX.",
		"XooooooooX",
		"XoooooXXXX",
		"XooXooX...",
		"XoX.XooX..",
		"XX..XooX..",
		"X....XooX.",
		".....XooX.",
		"......XX..",
	]
	var img := Image.create(10, rows.size(), false, Image.FORMAT_RGBA8)
	for y in rows.size():
		for x in 10:
			var c: String = rows[y][x]
			if c == "X":
				img.set_pixel(x, y, Color(0.29, 0.18, 0.14))
			elif c == "o":
				img.set_pixel(x, y, Color(0.99, 0.95, 0.86))
	return ImageTexture.create_from_image(img)


static func _ring_texture() -> Texture2D:
	var img := Image.create(11, 11, false, Image.FORMAT_RGBA8)
	for y in 11:
		for x in 11:
			var d := Vector2(x - 5, y - 5).length()
			if d > 3.6 and d < 4.8:
				img.set_pixel(x, y, Color(0.99, 0.95, 0.86, 0.9))
	return ImageTexture.create_from_image(img)
