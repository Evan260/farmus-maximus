extends Node
## A narrated dev log short: the estate shots cut on the narrator's words, captions that light up word by word,
## pictures that pop up as the narrator names things, a staged commit in a terminal, and the end card. The episodes and
## their timing are in devlog_plan.gd. tools/trailer/make_devlog.py renders it in movie mode, so this runs once per frame.

const DevlogPlan := preload("res://tools/trailer/devlog_plan.gd")

const FPS := 30.0
const SIZE := Vector2(1080, 1920)
## Screen pixels to each pixel of the captions, pictures and end card, which are drawn small and scaled up like the game.
const PIXEL := 3
const CREAM := Color(0.99, 0.95, 0.86)
const INK := Color(0.29, 0.18, 0.14)
const GOLD := Color(1.0, 0.8, 0.35)
const POISON_RED := Color(0.8, 0.16, 0.14)
## A Roman roof tile's fired clay, its raised edges, and the prints pressed into it.
const TERRACOTTA := Color(0.78, 0.42, 0.26)
const TERRACOTTA_DARK := Color(0.66, 0.33, 0.2)
const TERRACOTTA_DEEP := Color(0.45, 0.21, 0.13)
const SITE_LEAD := "Free to try at"
const SITE_LINE := "slowsundaygames.com"
## The scroll's dark edge, tan band and shadow, which the website's plate repeats so it looks part of the card.
const SCROLL_EDGE := Color8(58, 34, 26)
const SCROLL_BAND := Color8(214, 186, 140)
const SCROLL_SHADOW := Color8(40, 24, 18)
const MUSIC := "res://assets/audio/music/enchanted_forest.ogg"
const VOICE_DB := 0.0
const MUSIC_DB := -17.5
const AMBIENCE_DB := -15.0
## The shots' own effects are recorded at a quarter of full volume.
const SOUND_DB := 2.0
const POP_DB := -8.0
const KEY_DB := -6.0
## When the commit is typed and sent, in seconds into the terminal.
const TYPE_AT := 0.55
const TYPE_RATE := 24.0
const ENTER_GAP := 0.25
const COMMAND := "git commit -am \"Remove lead from wine\""
## The terminal's text size and line height in screen pixels.
const TEXT := 38
const LINE := 60.0
## The frame counter's colours: smooth, then struggling.
const FPS_GOOD := Color(0.55, 0.95, 0.45)
const FPS_BAD := Color(1.0, 0.35, 0.3)
## How many brays and thuds the falling herd makes, and how low the music sinks while the estate struggles.
const HERD_BRAYS := 22
const HERD_THUDS := 30
const SLOW_PITCH := 0.88
## How much louder the herd is while the narrator is quiet, and how much quieter while he talks over it.
const HERD_LIFT := 6.0
const HERD_DUCK := -6.0
## How long the last of the herd takes to land once all of it has been dropped.
const HERD_FALL := 0.6

var _plan: DevlogPlan
var _ep: Dictionary
var _shots_dir := ""
var _music_on := true
var _frame := 0
var _takes: Array[AudioStreamPlayer] = []
var _chunks: Array = []
var _segments: Array = []
var _pops: Array = []
var _current := -1

var _picture: TextureRect
var _texture: ImageTexture
var _overlay: SubViewport
var _title: Label
var _caption: RichTextLabel
var _logo: TextureRect
var _scroll: TextureRect
var _line: Label
## The website, under the scroll, for viewers who never open the description.
var _site: Control
var _terminal: Control
var _typed: Label
var _output: Label
var _cursor: ColorRect
var _prompt: Label
var _mono_font: SystemFont
var _music: AudioStreamPlayer
var _sound: AudioStreamPlayer
var _beds := {}
var _bed := "day"
var _keys: Array[AudioStream] = []
var _key_rng := RandomNumberGenerator.new()
var _typed_count := 0
var _entered := false
var _music_stopped := false
var _music_back := false
var _shake := 0.0
## The episode's sounds still to play, each with when it falls.
var _due: Array = []
## The falling herd's brays and thuds, all cut off when the herd is deleted.
var _herd_sounds: Array[AudioStreamPlayer] = []
var _herd_quiet := false
var _fps_label: Label
## While the estate struggles, the picture holds on one moment of the shot until the next frame would be drawn.
var _held := 0.0
var _next_picture := 0.0


func _ready() -> void:
	Saves.enabled = false
	RenderingServer.set_default_clear_color(Color.BLACK)
	for bus in ["Music", "Ambience", "Effects"]:
		AudioServer.set_bus_mute(AudioServer.get_bus_index(bus), true)
	var voice_dir := ""
	var episode := "lead_wine"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			_shots_dir = arg.trim_prefix("--shots=")
		elif arg.begins_with("--voice="):
			voice_dir = arg.trim_prefix("--voice=")
		elif arg.begins_with("--episode="):
			episode = arg.trim_prefix("--episode=")
		elif arg == "--no-music":
			_music_on = false
	_key_rng.seed = 3
	_plan = DevlogPlan.new(episode, voice_dir)
	_ep = _plan.ep
	for i in _plan.words.size():
		var p := AudioStreamPlayer.new()
		p.stream = AudioStreamWAV.load_from_file(voice_dir.path_join("take_%d.wav" % i))
		p.volume_db = VOICE_DB
		add_child(p)
		_takes.append(p)
	_build()
	_build_terminal()
	_lay_out()
	_music = AudioStreamPlayer.new()
	_music.stream = load(MUSIC)
	_music.volume_db = MUSIC_DB
	add_child(_music)
	if _music_on:
		_music.play()
	_sound = AudioStreamPlayer.new()
	add_child(_sound)
	for name in ["day", "night"]:
		var loop: AudioStream = load("res://assets/audio/ambience/%s.ogg" % name).duplicate()
		loop.loop = true
		var bed := AudioStreamPlayer.new()
		bed.stream = loop
		bed.volume_db = AMBIENCE_DB if name == _bed else -80.0
		add_child(bed)
		bed.play()
		_beds[name] = bed
	for k in 3:
		_keys.append(load("res://assets/audio/sfx/click_%d.ogg" % (k + 1)))
	if _ep.has("flood"):
		_plan_herd_sounds()


## Turns the cues into times and the words into caption lines of a few words each.
func _lay_out() -> void:
	for seg in _ep["segments"]:
		var s: Dictionary = seg.duplicate()
		s["time"] = _plan.cue(String(seg["at"]))
		# A shot can be lined up so the moment it was recorded for, given in seconds into it, falls on a word.
		if seg.has("sync"):
			s["from"] = float(seg["sync"][1]) - (_plan.cue(String(seg["sync"][0])) - float(s["time"]))
		_segments.append(s)
	for pop in _ep["pops"]:
		var p: Dictionary = pop.duplicate()
		p["time"] = _plan.cue(String(pop["at"]))
		p["end"] = _plan.cue(String(pop["until"]))
		p["node"] = _pop_node(p)
		p["played"] = false
		_pops.append(p)
	for sound in _ep.get("sounds", []):
		_due.append({"time": _plan.cue(String(sound["at"])) + float(sound.get("after", 0.0)), "sound": sound["sound"],
			"db": float(sound.get("db", 0.0)), "pitch": float(sound.get("pitch", 1.0))})
	for take in _plan.words.size():
		var chunk: Array = []
		for w in _plan.words[take]:
			chunk.append({"text": String(w["text"]), "start": _plan.take_start[take] + float(w["start"]),
				"end": _plan.take_start[take] + float(w["end"])})
			var text := String(w["text"])
			var length := 0
			for c in chunk:
				length += String(c["text"]).length() + 1
			if text.ends_with(".") or text.ends_with(",") or chunk.size() == 3 or length >= 14:
				_chunks.append(chunk)
				chunk = []
		if not chunk.is_empty():
			_chunks.append(chunk)
	# A line stays up until the next begins, through the narrator's pauses.
	for k in _chunks.size():
		var until := float(_chunks[k][-1]["end"]) + 0.5
		if k + 1 < _chunks.size():
			until = float(_chunks[k + 1][0]["start"])
		_chunks[k] = {"words": _chunks[k], "start": float(_chunks[k][0]["start"]), "end": until}


## The herd's brays and thuds, more of them as more donkeys fall, each with its own pitch.
func _plan_herd_sounds() -> void:
	var flood: Dictionary = _ep["flood"]
	var start := _plan.cue(flood["start"])
	var span := _plan.cue(flood["full"]) + HERD_FALL - start
	var rng := RandomNumberGenerator.new()
	rng.seed = 500
	for i in HERD_BRAYS + HERD_THUDS:
		var bray := i < HERD_BRAYS
		# The thuds come as fast as the herd lands, which is fastest at the end; the brays go up from the first.
		var time := start + span * (rng.randf() if bray else sqrt(rng.randf()))
		var db := rng.randf_range(-15.0, -9.0) if bray else rng.randf_range(-18.0, -12.0)
		_due.append({"time": time, "herd": true, "sound": "donkey_1" if bray else "thump_%d" % rng.randi_range(1, 2),
			"db": db + (HERD_DUCK if _speaking(time) else HERD_LIFT),
			"pitch": rng.randf_range(0.7, 1.35) if bray else rng.randf_range(0.6, 1.1)})


## Whether the narrator is talking at a moment of the edit.
func _speaking(time: float) -> bool:
	for i in _takes.size():
		if time >= _plan.take_start[i] and time < _plan.take_start[i] + _takes[i].stream.get_length():
			return true
	return false


# Building --------------------------------------------------------------------

func _build() -> void:
	_texture = ImageTexture.create_from_image(Image.create(int(SIZE.x), int(SIZE.y), false, Image.FORMAT_RGB8))
	_picture = TextureRect.new()
	_picture.texture = _texture
	_picture.size = SIZE
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_picture)
	var area := SIZE / PIXEL
	_overlay = SubViewport.new()
	_overlay.size = Vector2i(area)
	_overlay.transparent_bg = true
	_overlay.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	add_child(_overlay)
	var shown := TextureRect.new()
	shown.texture = _overlay.get_texture()
	shown.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	shown.size = SIZE
	shown.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(shown)
	_title = _label("DAY %d" % int(_ep["day"]), 32, Vector2(0, 74), area.x)
	_caption = RichTextLabel.new()
	_caption.bbcode_enabled = true
	_caption.fit_content = true
	_caption.scroll_active = false
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption.add_theme_font_override("normal_font", UiTheme._crisp(UiTheme.FONT))
	_caption.add_theme_font_size_override("normal_font_size", 24)
	_caption.add_theme_color_override("default_color", CREAM)
	_caption.add_theme_color_override("font_outline_color", INK)
	_caption.add_theme_constant_override("outline_size", 4)
	_caption.add_theme_constant_override("line_separation", -10)
	_caption.position = Vector2(14, 236)
	_caption.size = Vector2(area.x - 28, 80)
	_overlay.add_child(_caption)
	_logo = TextureRect.new()
	_logo.texture = load("res://tools/trailer/logo.png")
	_logo.position = Vector2(roundf((area.x - _logo.texture.get_width()) / 2.0), 150)
	_overlay.add_child(_logo)
	_scroll = TextureRect.new()
	_scroll.texture = load("res://tools/trailer/scroll.png")
	_scroll.position = Vector2(roundf((area.x - _scroll.texture.get_width()) / 2.0), 262)
	_overlay.add_child(_scroll)
	_line = _label(String(_ep["follow"]), 16, _scroll.position + Vector2(0, -1), _scroll.texture.get_width(), 54)
	_line.add_theme_color_override("font_color", INK)
	_line.add_theme_constant_override("outline_size", 0)
	_site = _site_plate()
	# A frame counter like the one a game shows while it is being made, for the episode that overloads the estate.
	_fps_label = _label("", 16, Vector2(10, 124), 120)
	_fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_fps_label.visible = false


## The website on an ink plate just under the scroll's rollers, so it reads on a phone over any shot.
func _site_plate() -> Control:
	var font := UiTheme._crisp(UiTheme.FONT)
	var plate := Control.new()
	plate.size = Vector2(ceilf(font.get_string_size(SITE_LINE, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x) + 24, 28)
	plate.position = Vector2(roundf((SIZE.x / PIXEL - plate.size.x) / 2.0), _scroll.position.y + 52)
	plate.draw.connect(func() -> void:
		var w := plate.size.x
		var h := plate.size.y
		plate.draw_rect(Rect2(0, h, w, 1), Color(SCROLL_SHADOW, 0.35))
		plate.draw_rect(Rect2(0, h + 1, w, 1), Color(SCROLL_SHADOW, 0.16))
		plate.draw_rect(Rect2(Vector2.ZERO, plate.size), SCROLL_EDGE)
		plate.draw_rect(Rect2(1, 1, w - 2, h - 2), INK)
		plate.draw_rect(Rect2(4, 2, w - 8, 1), SCROLL_BAND)
		plate.draw_rect(Rect2(4, h - 3, w - 8, 1), SCROLL_BAND)
		# Each line is drawn from its baseline, on whole pixels, so the pixel font stays sharp.
		for line in [[SITE_LEAD, 8, 10.0], [SITE_LINE, 16, 23.0]]:
			var x := floorf((w - font.get_string_size(line[0], HORIZONTAL_ALIGNMENT_LEFT, -1, line[1]).x) / 2.0)
			plate.draw_string(font, Vector2(x, line[2]), line[0], HORIZONTAL_ALIGNMENT_LEFT, -1, line[1], CREAM))
	_overlay.add_child(plate)
	return plate


func _label(text: String, size: int, at: Vector2, width: float, height := 0.0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", UiTheme._crisp(UiTheme.FONT))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", CREAM)
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", 4)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.position = at
	l.size = Vector2(width, height if height > 0.0 else size + 8)
	_overlay.add_child(l)
	return l


## The picture each pop shows, built hidden in the middle of the sky between the title and the captions.
func _pop_node(p: Dictionary) -> Control:
	var area := SIZE / PIXEL
	var middle := Vector2(area.x / 2.0, 168)
	var node := Control.new()
	match String(p["kind"]):
		"tile":
			# The square lead has in the periodic table, so "lead" reads as the metal.
			node.size = Vector2(84, 96)
			node.draw.connect(func() -> void:
				node.draw_rect(Rect2(Vector2.ZERO, node.size), CREAM)
				node.draw_rect(Rect2(Vector2(1, 1), node.size - Vector2(2, 2)), INK, false, 2.0))
			_child_label(node, "82", 8, Vector2(6, 5), 30, HORIZONTAL_ALIGNMENT_LEFT)
			# The pixel font has no small letters, so the symbol is set in the one that does.
			_child_label(node, "Pb", 30, Vector2(0, 26), 84).add_theme_font_override("font", UiTheme.ten_pixel_font())
			_child_label(node, "LEAD", 16, Vector2(0, 68), 84)
		"stamp":
			node.size = Vector2(120, 34)
			node.draw.connect(func() -> void:
				node.draw_rect(Rect2(Vector2(1, 1), node.size - Vector2(2, 2)), POISON_RED, false, 3.0))
			var l := _child_label(node, "POISON", 24, Vector2(0, 1), 120)
			l.add_theme_color_override("font_color", POISON_RED)
			l.add_theme_color_override("font_outline_color", CREAM)
			l.add_theme_constant_override("outline_size", 2)
			node.rotation = -0.21
			middle += Vector2(0, 26)
		"icon":
			var tex := TextureRect.new()
			tex.texture = load("res://assets/sprites/icons32/%s.png" % p["icon"])
			tex.size = Vector2(32, 32)
			tex.scale = Vector2(2, 2)
			node.size = Vector2(64, 64)
			node.add_child(tex)
			if p.has("label"):
				node.size = Vector2(160, 86)
				tex.position.x = 48
				_light(_child_label(node, String(p["label"]), 16, Vector2(0, 66), 160))
		"coins":
			node.size = Vector2(160, 64)
			var tex := TextureRect.new()
			tex.texture = load("res://assets/sprites/icons32/sestertius.png")
			tex.scale = Vector2(2, 2)
			node.add_child(tex)
			var l := _child_label(node, "", 32, Vector2(70, 12), 120, HORIZONTAL_ALIGNMENT_LEFT)
			l.name = "Value"
		"counter", "stat":
			node.size = Vector2(160, 64)
			_light(_child_label(node, String(p.get("value", "")), 32, Vector2(0, 0), 160)).name = "Value"
			_light(_child_label(node, String(p.get("unit", "DONKEYS")), 16, Vector2(0, 40), 160)).name = "Unit"
		"label":
			# A title on the sky, made smaller if it would not fit the frame, with a line of small words under it.
			var width := area.x - 28.0
			var font := UiTheme._crisp(UiTheme.FONT)
			var size := 32 if font.get_string_size(String(p["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x <= width else 24
			node.size = Vector2(width, 64)
			_light(_child_label(node, String(p["text"]), size, Vector2(0, 0), width))
			if p.has("under"):
				_light(_child_label(node, String(p["under"]), 16, Vector2(0, size + 8), width))
		"paw_tile":
			# A Roman roof tile, flat with raised edges, with a dog's paw prints pressed into its clay.
			node.size = Vector2(108, 92)
			node.draw.connect(func() -> void:
				var tile := Rect2(Vector2(10, 4), Vector2(88, 60))
				node.draw_rect(tile, TERRACOTTA)
				node.draw_rect(Rect2(tile.position, Vector2(6, tile.size.y)), TERRACOTTA_DARK)
				node.draw_rect(Rect2(Vector2(tile.end.x - 6, tile.position.y), Vector2(6, tile.size.y)), TERRACOTTA_DARK)
				node.draw_rect(tile, INK, false, 2.0)
				for at in [Vector2(36, 48), Vector2(54, 28), Vector2(72, 48)]:
					_paw(node, at))
			_light(_child_label(node, String(p.get("label", "")), 16, Vector2(0, 72), 108))
	node.pivot_offset = node.size / 2.0
	node.position = (middle - node.size / 2.0).round()
	node.visible = false
	_overlay.add_child(node)
	return node


func _child_label(parent: Control, text: String, size: int, at: Vector2, width: float,
		align := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", UiTheme._crisp(UiTheme.FONT))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", INK)
	l.horizontal_alignment = align
	l.position = at
	l.size = Vector2(width, size + 4)
	parent.add_child(l)
	return l


## A paw print pressed into clay: the pad with four toes above it.
func _paw(node: Control, at: Vector2) -> void:
	node.draw_rect(Rect2(at + Vector2(-5, -2), Vector2(10, 8)), TERRACOTTA_DEEP)
	for toe in [Vector2(-8, -9), Vector2(-3, -13), Vector2(3, -13), Vector2(8, -9)]:
		node.draw_rect(Rect2(at + toe - Vector2(2, 2), Vector2(4, 4)), TERRACOTTA_DEEP)


## Cream letters outlined in ink, for words standing on the sky rather than on a card.
func _light(l: Label) -> Label:
	l.add_theme_color_override("font_color", CREAM)
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", 4)
	return l


## A dark terminal filling the frame, in an ordinary coding font, so the cut to it reads as the developer's own screen.
func _build_terminal() -> void:
	_terminal = Control.new()
	_terminal.size = SIZE
	_terminal.visible = false
	add_child(_terminal)
	var back := ColorRect.new()
	back.color = Color("101114")
	back.size = SIZE
	_terminal.add_child(back)
	var win := ColorRect.new()
	win.color = Color("1b1d22")
	win.position = Vector2(24, 470)
	win.size = Vector2(1032, 980)
	_terminal.add_child(win)
	var bar := ColorRect.new()
	bar.color = Color("2a2d33")
	bar.position = win.position
	bar.size = Vector2(win.size.x, 64)
	_terminal.add_child(bar)
	for i in 3:
		var light := ColorRect.new()
		light.color = [Color("ff5f57"), Color("febc2e"), Color("28c840")][i]
		light.position = win.position + Vector2(28 + i * 36, 22)
		light.size = Vector2(20, 20)
		_terminal.add_child(light)
	var mono := SystemFont.new()
	mono.font_names = PackedStringArray(["Cascadia Mono", "Consolas", "Courier New"])
	mono.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	_mono_font = mono
	var title := _mono("Terminal  -  farmus-maximus", 28, Color("9aa0a6"), win.position + Vector2(0, 14))
	title.size.x = win.size.x
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var x := win.position.x + 32.0
	var y := win.position.y + 96.0
	var lines := [
		["$ git diff", "d4d4d4"],
		["--- a/game/data/balance.json", "e5e5e5"],
		["+++ b/game/data/balance.json", "e5e5e5"],
		["@@ -264,6 +264,5 @@", "56b6c2"],
		["     \"young_wine\": {", "abb2bf"],
		["         \"name\": \"Young wine\",", "abb2bf"],
		["-        \"sweetener\": \"lead\",", "ef6b73"],
		["         \"price\": 24", "abb2bf"],
		["     },", "abb2bf"],
	]
	var removed := ColorRect.new()
	removed.color = Color(0.88, 0.42, 0.46, 0.18)
	removed.position = Vector2(win.position.x, y + LINE * 6.0 - 6.0)
	removed.size = Vector2(win.size.x, LINE)
	_terminal.add_child(removed)
	for i in lines.size():
		_mono(lines[i][0], TEXT, Color(lines[i][1]), Vector2(x, y + LINE * i))
	_typed = _mono("$ ", TEXT, Color("d4d4d4"), Vector2(x, y + LINE * 10.0))
	_output = _mono("", TEXT, Color("d4d4d4"), Vector2(x, y + LINE * 11.0))
	_output.add_theme_constant_override("line_spacing", int(LINE - mono.get_height(TEXT)))
	_prompt = _mono("$ ", TEXT, Color("d4d4d4"), Vector2(x, y + LINE * 13.0))
	_prompt.visible = false
	_cursor = ColorRect.new()
	_cursor.color = Color("d4d4d4")
	_cursor.size = Vector2(20, 44)
	_terminal.add_child(_cursor)


func _mono(text: String, size: int, colour: Color, at: Vector2) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", _mono_font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", colour)
	l.position = at
	_terminal.add_child(l)
	return l


# Each frame ------------------------------------------------------------------

func _process(_delta: float) -> void:
	var t := float(_frame) / FPS
	if t >= _plan.total:
		get_tree().quit()
		return
	for i in _takes.size():
		var at := _plan.take_start[i]
		if t >= at and t - 1.0 / FPS < at:
			_takes[i].play()
	var k := _segments.size() - 1
	while k > 0 and float(_segments[k]["time"]) > t + 0.0001:
		k -= 1
	var seg: Dictionary = _segments[k]
	if k != _current:
		_current = k
		_start_segment(seg, t)
	var local := t - float(seg["time"])
	var committing: bool = seg.get("commit", false)
	_terminal.visible = committing
	if committing:
		_draw_terminal(local)
	else:
		_draw_shot(seg, _picture_time(t, local))
	_draw_overlay(t, committing)
	_play_due(t)
	_mix(t, committing)
	_frame += 1


## While the estate struggles under the herd, the picture only moves on when its next frame would have been drawn.
func _picture_time(t: float, local: float) -> float:
	var fps := _plan.fps(t) if _ep.has("flood") else 60
	if t >= _next_picture or fps >= FPS:
		_held = local
		_next_picture = t + 1.0 / fps
		if _fps_label:
			_fps_label.text = "FPS: %d" % fps
			_fps_label.add_theme_color_override("font_color", FPS_GOOD if fps >= FPS else FPS_BAD)
	return _held


func _start_segment(seg: Dictionary, t: float) -> void:
	_sound.stop()
	if seg.has("amb"):
		_bed = String(seg["amb"])
	if seg.get("commit", false) or not _ep.get("shot_sound", true):
		return
	var wav := _shots_dir.path_join(String(seg["shot"])).path_join("f.wav")
	if FileAccess.file_exists(wav):
		_sound.stream = AudioStreamWAV.load_from_file(wav)
		_sound.play(float(seg["from"]) + t - float(seg["time"]))


func _draw_shot(seg: Dictionary, local: float) -> void:
	var dir := _shots_dir.path_join(String(seg["shot"]))
	var index := int(round((float(seg["from"]) + local) * FPS))
	# A shot shorter than its part of the edit holds on its last frame.
	while index > 0 and not FileAccess.file_exists(dir.path_join("f%08d.png" % index)):
		index -= 1
	var img := Image.load_from_file(dir.path_join("f%08d.png" % index))
	if img:
		img.convert(Image.FORMAT_RGB8)
		_texture.update(img)
	var zoom := float(seg.get("zoom", 1.0))
	var centre: Vector2 = seg.get("centre", SIZE / 2.0)
	_picture.scale = Vector2(zoom, zoom)
	var at := (SIZE / 2.0 - centre * zoom).clamp(SIZE * (1.0 - zoom), Vector2.ZERO)
	if _shake > 0.0:
		at += Vector2(_key_rng.randi_range(-2, 2), _key_rng.randi_range(-2, 2)) * PIXEL
		_shake -= 1.0 / FPS
	_picture.position = at
	var t := float(_frame) / FPS
	var dim: Array = _ep.get("dim", [])
	var dark := not dim.is_empty() and t >= _plan.cue(String(dim[0])) and t < _plan.cue(String(dim[1]))
	_picture.modulate = Color(0.42, 0.42, 0.46) if dark else Color.WHITE


func _draw_terminal(local: float) -> void:
	var count := clampi(int((local - TYPE_AT) * TYPE_RATE), 0, COMMAND.length()) if local >= TYPE_AT else 0
	while _typed_count < count:
		_typed_count += 1
		_play_key(false)
	_typed.text = "$ " + COMMAND.substr(0, count)
	var enter_at := TYPE_AT + COMMAND.length() / TYPE_RATE + ENTER_GAP
	if local >= enter_at and not _entered:
		_entered = true
		_play_key(true)
	var done := local >= enter_at + 0.15
	if done:
		_output.text = "[main 4c7e1a9] Remove lead from wine
 1 file changed, 1 deletion(-)"
	_prompt.visible = done
	# The cursor sits after the command being typed, then on the fresh prompt once the commit is made.
	var line := _prompt if done else _typed
	var width := _mono_font.get_string_size(line.text, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT).x
	_cursor.position = line.position + Vector2(width + 2.0, 8.0)
	# It blinks while waiting and stays lit while typing.
	var typing := local >= TYPE_AT and local < enter_at
	_cursor.visible = typing or fmod(local, 0.9) < 0.5


func _draw_overlay(t: float, committing: bool) -> void:
	var end_at := _plan.cue(String(_ep["end"]))
	var ending := t >= end_at
	_title.visible = not committing and not ending
	_fps_label.visible = _ep.has("flood") and not ending
	var chunk := {}
	for c in _chunks:
		if t >= float(c["start"]) and t < float(c["end"]):
			chunk = c
	_caption.visible = not committing and not ending and not chunk.is_empty()
	if _caption.visible:
		var parts: Array[String] = []
		var lit := -1
		for i in chunk["words"].size():
			if t >= float(chunk["words"][i]["start"]):
				lit = i
		for i in chunk["words"].size():
			var text := String(chunk["words"][i]["text"])
			if not text.ends_with("..."):
				text = text.rstrip(".,")
			parts.append("[color=#%s]%s[/color]" % [(GOLD if i == lit else CREAM).to_html(false), text])
		_caption.text = "[center]%s[/center]" % " ".join(parts)
		var since := t - float(chunk["start"])
		_caption.pivot_offset = _caption.size / 2.0
		_caption.scale = Vector2.ONE * (1.0 + 0.12 * clampf(1.0 - since / 0.1, 0.0, 1.0))
	for p in _pops:
		_draw_pop(p, t, committing)
	_logo.visible = ending
	_scroll.visible = ending
	_line.visible = ending
	_site.visible = ending
	if ending:
		var local := t - end_at
		_logo.modulate.a = clampf(local / 0.6, 0.0, 1.0)
		_logo.position.y = 150.0 + roundf(4.0 * (1.0 - _logo.modulate.a))
		var s := clampf((local - 0.5) / 0.5, 0.0, 1.0)
		_scroll.modulate.a = s
		_line.modulate.a = s
		_site.modulate.a = s


func _draw_pop(p: Dictionary, t: float, committing: bool) -> void:
	var node: Control = p["node"]
	var start := float(p["time"])
	var stop := float(p["end"])
	node.visible = not committing and t >= start and t < stop
	if not node.visible:
		return
	var local := t - start
	var kind := String(p["kind"])
	if not p["played"]:
		p["played"] = true
		match kind:
			"stamp":
				_play_effect("hammer", POP_DB + 2.0, 0.8)
				_shake = 0.2
			"icon":
				_play_effect(String(p["sound"]), POP_DB, 1.0)
			"coins":
				_play_effect("coins_1", POP_DB, 1.0)
			"counter":
				pass
			"stat", "label":
				_play_effect(String(p.get("sound", "tab_1")), POP_DB, 1.0)
			"paw_tile":
				_play_effect("thump_1", POP_DB, 1.2)
			_:
				_play_effect("tab_1", POP_DB, 1.0)
	if kind == "stamp":
		# The stamp slams down from over twice its size.
		var land := clampf(local / 0.1, 0.0, 1.0)
		node.scale = Vector2.ONE * lerpf(2.4, 1.0, land)
		node.modulate.a = land
	else:
		# Everything else pops up past its size and settles.
		var grow := clampf(local / 0.16, 0.0, 1.0)
		var settle := clampf((local - 0.16) / 0.1, 0.0, 1.0)
		node.scale = Vector2.ONE * (lerpf(0.0, 1.15, grow) if grow < 1.0 else lerpf(1.15, 1.0, settle))
		node.modulate.a = 1.0
	node.modulate.a *= clampf((stop - t) / 0.15, 0.0, 1.0)
	if kind == "coins":
		var value: Label = node.get_node("Value")
		var count := clampf((local - 0.2) / 1.0, 0.0, 1.0)
		var shown := int(lerpf(float(p["from_value"]), float(p["to_value"]), count))
		value.text = "+%d" % shown
		if count >= 1.0 and not p.get("rang", false):
			p["rang"] = true
			_play_effect("coins_2", POP_DB, 1.0)
	elif kind == "counter":
		var herd := _plan.herd(t)
		(node.get_node("Value") as Label).text = str(herd)
		(node.get_node("Unit") as Label).text = "DONKEY" if herd == 1 else "DONKEYS"


func _play_effect(name: String, db: float, pitch: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = load("res://assets/audio/sfx/%s.ogg" % name)
	p.volume_db = db
	p.pitch_scale = pitch
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)
	return p


## Plays the episode's sounds as their moments come, each `db` louder or quieter than a pop.
func _play_due(t: float) -> void:
	for d in _due.duplicate():
		if t >= float(d["time"]):
			_due.erase(d)
			var p := _play_effect(String(d["sound"]), POP_DB + float(d["db"]), float(d["pitch"]))
			if d.get("herd", false):
				_herd_sounds.append(p)
	# Deleting the herd silences it at once.
	if _ep.has("flood") and not _herd_quiet and t >= _plan.cue(_ep["flood"]["gone"]):
		_herd_quiet = true
		for p in _herd_sounds:
			if is_instance_valid(p):
				p.stop()


func _play_key(enter: bool) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = _keys[_key_rng.randi() % _keys.size()]
	p.volume_db = KEY_DB + (3.0 if enter else 0.0)
	p.pitch_scale = 0.85 if enter else _key_rng.randf_range(1.25, 1.6)
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)


## The terminal cuts the music, the farm and its sounds dead; after it they come back quietly with the last take. The
## farm's sounds can also wait for a cue, and the music drags while the estate struggles.
func _mix(t: float, committing: bool) -> void:
	if committing and not _music_stopped:
		_music_stopped = true
		_music.stop()
		_sound.stop()
	var back := _plan.take_start[-1]
	var returning := _music_stopped and t >= back
	if _music_on and returning and not _music_back:
		_music_back = true
		_music.play(0.0)
	var fade_out := clampf((_plan.total - t) / 2.5, 0.0001, 1.0)
	var fade_in := clampf((t - back) / 0.8, 0.0001, 1.0) if returning else 1.0
	_music.volume_db = MUSIC_DB + linear_to_db(fade_out * fade_in)
	if _ep.has("flood"):
		_music.pitch_scale = lerpf(SLOW_PITCH, 1.0, clampf((_plan.fps(t) - 3.0) / (FPS - 3.0), 0.0, 1.0))
	var farm_in := clampf((t - _plan.cue(_ep["ambience_from"])) / 0.6, 0.0001, 1.0) if _ep.has("ambience_from") else 1.0
	for name in _beds:
		var on: bool = not committing and name == _bed
		var gain := fade_out * fade_in * farm_in if on else 0.0001
		_beds[name].volume_db = AMBIENCE_DB + linear_to_db(maxf(gain, 0.0001))
	if not committing and _sound.playing:
		var seg: Dictionary = _segments[_current]
		var local := t - float(seg["time"])
		_sound.volume_db = SOUND_DB + linear_to_db(clampf(local / 0.08, 0.0001, 1.0))
