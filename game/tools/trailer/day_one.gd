extends Node
## Day 1 of the dev log, played out on the estate: everything but the bare ground is hidden on an empty grey screen, then
## the sky, the hills, the ruined farmhouse and a donkey arrive on the narrator's words; a herd of donkeys rains down and
## piles up, and all but one vanish at once. The dev_day1 shot starts it with the narration's word timings.

const DevlogPlan := preload("res://tools/trailer/devlog_plan.gd")
const FPS := 30.0
## The grey an empty Godot project shows.
const EMPTY := Color(0.3, 0.3, 0.3)
## Where the first donkey stands, in front of the farmhouse, and how far above it he falls from.
const DONKEY := Vector2(Estate.VILLA_BASE.x - 6.0, 245.0)
const FALL := 330.0
## How far below its place the far scenery starts as it rises, in screen pixels.
const RISE := 700.0
## How high the middle of the pile stands once the whole herd has landed, and how far into it each donkey settles, in game
## pixels.
const PILE := 150.0
const SETTLE := 12.0
const GRAVITY := 900.0

var m: Node
var _plan: DevlogPlan
var _from := 0.0
var _kept: Array = []
var _house: Array = []
var _house_home: Array[Vector2] = []
var _pivot := Vector2.ZERO
var _far_y := 0.0
var _frames: SpriteFrames
var _offset := Vector2.ZERO
var _donkey: AnimatedSprite2D
var _herd: Node2D
var _falling: Array = []
var _rng := RandomNumberGenerator.new()
var _done := {}


func _ready() -> void:
	_plan = DevlogPlan.new(Dev.get_arg("episode"), Dev.get_arg("voice"))
	_from = float(_plan.ep["segments"][0]["from"])
	_rng.seed = 79
	RenderingServer.set_default_clear_color(EMPTY)
	m._traveller_timer = 1000.0
	for c in m.world.get_children():
		if c is Sprite2D and c.texture and c.texture.resource_path.ends_with("/ground.png"):
			_kept.append(c)
	_kept.append_array([m._road, m._kerb, m._road_works, m._camera, m._daylight])
	var villa: Sprite2D = m._villa
	var rect := Rect2(villa.position, villa.region_rect.size)
	_pivot = Vector2(rect.get_center().x, rect.end.y)
	for c in [m._villa_shadow, villa, m.world.get_child(villa.get_index() + 1), m._villa_outline]:
		if c.visible:
			_house.append(c)
	# The weeds and brambles the ruin stands in arrive with it.
	for c in m.world.get_children():
		if c is Node2D and c.get_script() == null and c.get_child_count() in range(1, 40) and not c in _house and _within(c, rect.grow(12)):
			_house.append(c)
	for c in _house:
		_house_home.append(c.position)
	_far_y = m._far_view.position.y
	_frames = m.rig.donkey_frames()
	_offset = Vector2(-32, -Frames.feet_line(load("res://assets/sprites/donkey/walk_east/frame_00.png")))
	_donkey = _new_donkey()
	_donkey.animation_finished.connect(func(): _donkey.play("stand"))
	m.world.add_child(_donkey)
	_herd = Node2D.new()
	m.world.add_child(_herd)
	_kept.append_array([_donkey, _herd])
	_step()


func _process(_delta: float) -> void:
	_step()


static func _within(node: Node, rect: Rect2) -> bool:
	for k in node.get_children():
		if not (k is Node2D and rect.has_point(k.position)):
			return false
	return true


func _new_donkey() -> AnimatedSprite2D:
	var d := AnimatedSprite2D.new()
	d.sprite_frames = _frames
	d.centered = false
	d.offset = _offset
	d.play("stand")
	return d


## Seconds since a cue of the episode, negative before it.
func _since(t: float, cue: String) -> float:
	return t - _plan.cue(cue)


## Rises past 1 and settles back, for things that pop into place.
static func _pop(u: float) -> float:
	if u <= 0.0:
		return 0.0
	if u >= 1.0:
		return 1.0
	var v := u - 1.0
	return 1.0 + 2.70158 * v * v * v + 1.70158 * v * v


func _once(key: String) -> bool:
	if _done.has(key):
		return false
	_done[key] = true
	return true


func _step() -> void:
	# The movie writer draws one frame per process step, so the frame count is the recording's own clock.
	var t := Engine.get_frames_drawn() / FPS - _from
	var reveals: Dictionary = _plan.ep["reveals"]
	for c in m.world.get_children():
		if c is CanvasLayer:
			c.visible = false
		elif c is CanvasItem and not (c in _kept or c in _house or c is CPUParticles2D):
			c.visible = false
	m._sky_view.modulate.a = clampf(_since(t, reveals["sky"]) / 0.4, 0.0, 1.0)
	var hills := _since(t, reveals["hills"])
	m._far_view.visible = hills >= 0.0
	m._far_view.position.y = _far_y + RISE * (1.0 - _pop(hills / DevlogPlan.DROP))
	var house := _since(t, reveals["house"])
	var s := _pop(house / DevlogPlan.DROP)
	for i in _house.size():
		_house[i].visible = house > 0.0
		_house[i].scale = Vector2(s, s)
		_house[i].position = _pivot + (_house_home[i] - _pivot) * s
	if house >= DevlogPlan.DROP and _once("house"):
		for dx in [-70.0, 0.0, 70.0]:
			m._dust(_pivot + Vector2(dx, 0), 12)
	_step_donkey(t, reveals)
	_step_herd(t)


func _step_donkey(t: float, reveals: Dictionary) -> void:
	var d := _since(t, reveals["donkey"])
	_donkey.visible = d > 0.0
	var u := clampf(d / DevlogPlan.DROP, 0.0, 1.0)
	_donkey.position = Vector2(DONKEY.x, roundf(DONKEY.y - FALL * (1.0 - u * u)))
	# He squashes a little as he lands.
	_donkey.scale.y = 1.0 - 0.2 * clampf(1.0 - (d - DevlogPlan.DROP) / 0.12, 0.0, 1.0) if d >= DevlogPlan.DROP else 1.0
	if d >= DevlogPlan.DROP and _once("donkey"):
		m._dust(DONKEY, 10)
	if (d >= DevlogPlan.DROP + DevlogPlan.BRAY and _once("bray")) or (_since(t, reveals["bray"]) >= 0.0 and _once("bray_again")):
		_donkey.play("bray")


func _step_herd(t: float) -> void:
	var flood: Dictionary = _plan.ep["flood"]
	if _since(t, flood["gone"]) >= 0.0:
		_herd.visible = false
		return
	while _herd.get_child_count() < _plan.herd(t) - 1:
		_drop_one()
	for f in _falling.duplicate():
		var a: AnimatedSprite2D = f["node"]
		f["v"] += GRAVITY / FPS
		a.position.y = minf(a.position.y + f["v"] / FPS, f["land"])
		if a.position.y >= f["land"]:
			_falling.erase(f)


## Drops one more donkey from above the view onto the pile, which grows into a mound as the herd lands.
func _drop_one() -> void:
	var half: float = m._view_size().x / 2.0
	var reach := half + 30.0
	var middle: float = m.cam_x + half
	# Two dice make more of them land in the middle, where the mound is highest.
	var x := roundf(middle + (_rng.randf() + _rng.randf() - 1.0) * reach)
	var across := (x - middle) / reach
	var landed := float(_herd.get_child_count()) / float(_plan.ep["flood"]["count"])
	var top := 284.0 - PILE * landed * maxf(0.0, 1.0 - across * across)
	# The first ones scatter over the yard and the road; the rest climb the pile.
	var land := roundf(minf(_rng.randf_range(250.0, 284.0), top + _rng.randf_range(0.0, SETTLE)))
	var a := _new_donkey()
	a.flip_h = _rng.randf() < 0.5
	a.frame = _rng.randi_range(0, 3)
	a.speed_scale = _rng.randf_range(0.8, 1.3)
	a.position = Vector2(x, -40.0 - _rng.randf_range(0.0, 80.0))
	_herd.add_child(a)
	_falling.append({"node": a, "land": land, "v": _rng.randf_range(0.0, 80.0)})
