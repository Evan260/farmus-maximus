extends RefCounted
## A dev log episode and its timeline: when each take of the narration starts and when each word is said, so the edit and
## a shot that acts on the narrator's words find the same moment for a cue.

## Seconds of quiet before the first take, between a take and the gap after it, between a gap and the next take, and
## after the last word.
const LEAD_IN := 0.25
const GAP_LEAD := 0.25
const GAP_TAIL := 0.15
const END_HOLD := 1.9
## How long something takes to drop into place on the estate, and when the donkey brays after he lands.
const DROP := 0.3
const BRAY := 0.55

## One episode's edit. Times are given as cues: "start", "gap:0" for the pause after the first take, or a take and a
## word, such as "0:lead#2" for the second "lead" in the first take. `gaps` are the pauses after each take but the last;
## `segments` are the pictures, each from `from` seconds into its recording, or with `sync` [cue, seconds] started so
## that moment of the recording falls on the cue; `pops` are the pictures laid over them, each shown from `at` until
## `until`; `sounds` play at their cue, `after` seconds later.
const LEAD_WINE := {
	"day": 4,
	"follow": "Follow for day 5",
	"gaps": [3.7],
	"segments": [
		{"shot": "dev_hills", "at": "start", "from": 1.2, "amb": "day"},
		{"shot": "dev_press", "at": "0:Today", "from": 1.0, "zoom": 2.0, "centre": Vector2(540, 1300)},
		{"shot": "dev_cellar", "at": "0:Romans", "from": 0.8},
		{"shot": "dev_hills", "at": "0:They", "from": 5.0, "zoom": 2.0, "centre": Vector2(560, 1300)},
		{"shot": "dev_bakery", "at": "0:They#2", "from": 1.5, "zoom": 2.0, "centre": Vector2(540, 1300), "amb": "night"},
		{"shot": "dev_cart", "at": "0:So", "from": 1.2, "amb": "day"},
		{"commit": true, "at": "gap:0"},
		{"shot": "dev_dusk", "at": "1:Anyway", "from": 1.0, "amb": "night"},
	],
	"dim": ["0:Lead#3", "0:They"],
	"pops": [
		{"kind": "tile", "at": "0:lead", "until": "0:They"},
		{"kind": "stamp", "at": "0:poison", "until": "0:They"},
		{"kind": "icon", "icon": "young_wine", "sound": "cork", "at": "0:wine#2", "until": "0:They#2"},
		{"kind": "icon", "icon": "bread", "sound": "tab_2", "at": "0:food", "until": "0:So"},
		{"kind": "coins", "at": "0:sells", "until": "gap:0", "from_value": 120, "to_value": 480},
	],
	"end": "1:Follow",
}
## The estate starts as bare ground on an empty grey screen; `reveals` say when each part of it arrives, and `flood` when
## the herd starts to rain down, when it is complete, and when all but one donkey are deleted.
const DAY_1 := {
	"day": 1,
	"follow": "Follow for day 2",
	"gaps": [1.2, 1.0],
	"shot_sound": false,
	"ambience_from": "0:sky",
	"segments": [{"shot": "dev_day1", "at": "start", "from": 1.0, "amb": "day"}],
	"reveals": {"sky": "0:sky", "hills": "0:hills", "house": "0:farmhouse", "donkey": "0:donkey", "bray": "gap:1"},
	"flood": {"start": "0:added#2", "full": "1:ran", "gone": "1:deleted", "count": 500},
	"pops": [
		{"kind": "icon", "icon": "laurel", "label": "EMPRESS", "sound": "tab_1", "at": "0:empress", "until": "0:just"},
		{"kind": "icon", "icon": "milk", "label": "MILK BATH", "sound": "tab_2", "at": "0:milk", "until": "0:added#2"},
		{"kind": "counter", "at": "0:added#2", "until": "2:Follow"},
	],
	"sounds": [
		{"at": "0:sky", "sound": "unlock", "db": -6.0},
		{"at": "0:hills", "sound": "thump_1", "pitch": 0.7, "after": DROP},
		{"at": "0:farmhouse", "sound": "built", "db": -6.0},
		{"at": "0:farmhouse", "sound": "thump_2", "pitch": 0.8, "after": DROP},
		{"at": "0:donkey", "sound": "thump_2", "after": DROP},
		{"at": "0:donkey", "sound": "donkey_1", "after": DROP + BRAY},
		{"at": "gap:1", "sound": "donkey_1", "pitch": 0.85},
	],
	"end": "2:Follow",
}
const ROOF := { "day": 2, "follow": "Follow for day 3", "gaps": [0.35, 0.1],
	"segments": [ {"shot": "dev_roof", "at": "start", "sync": ["0:roof", 5.87], "amb": "day"},
		{"shot": "dev_roof_dog", "at": "0:Dogs", "sync": ["0:Dogs", 0.6]},
		{"shot": "dev_roof_pet", "at": "1:So", "sync": ["1:quality", 3.45]} ],
	"pops": [ {"kind": "icon", "icon": "tiles", "label": "3 TILES", "sound": "tab_2", "at": "0:Three", "until": "0:Then"},
		{"kind": "paw_tile", "label": "ROMAN ROOF TILE", "at": "0:roof#2", "until": "0:Dogs"},
		{"kind": "label", "text": "QUALITY CONTROL", "at": "1:quality", "until": "2:Follow"} ],
	"end": "2:Follow" }
const NORTHERN_LIGHTS := { "day": 3, "follow": "Follow for day 4", "gaps": [0.6, 0.1],
	"segments": [ {"shot": "dev_aurora", "at": "start", "sync": ["0:northern", 6.0], "amb": "night"},
		{"shot": "dev_aurora", "at": "0:But", "sync": ["0:northern", 6.0], "zoom": 1.5, "centre": Vector2(360, 800)},
		{"shot": "dev_aurora", "at": "1:It", "sync": ["0:northern", 6.0]} ],
	"pops": [ {"kind": "label", "text": "OSTIA", "under": "ROME'S PORT TOWN", "at": "0:port", "until": "1:It"},
		{"kind": "stat", "value": "7%", "unit": "OF CLEAR NIGHTS", "at": "1:Seven", "until": "2:Follow"} ],
	"sounds": [ {"at": "0:northern", "sound": "unlock", "db": -6.0} ],
	"end": "2:Follow" }
const SUNDIAL := { "day": 5, "follow": "Follow for day 6", "gaps": [0.4, 0.1],
	"segments": [ {"shot": "dev_sundial", "at": "start", "sync": ["0:sundial", 6.0], "amb": "day", "zoom": 2.0, "centre": Vector2(540, 1300)},
		{"shot": "dev_sundial_day", "at": "1:So", "from": 1.0} ],
	"pops": [ {"kind": "label", "text": "SICILY", "under": "330 MILES SOUTH", "at": "0:Sicily", "until": "0:Everyone"},
		{"kind": "stat", "value": "99", "unit": "YEARS", "at": "0:ninety-nine", "until": "1:So"},
		{"kind": "label", "text": "FIX COMING", "under": "IN 99 YEARS", "at": "1:fix", "until": "2:Follow"} ],
	"sounds": [ {"at": "0:sundial", "sound": "thump_2", "after": 0.25} ],
	"end": "2:Follow" }
## The ads in the dev log's voice: no day number, bigger captions, and an end card with only the logo and the website.
## "last" is the moment the last word ends; a `desk` segment lays the strip's shot over a desktop, and `speed` plays a
## shot faster than it was recorded.
const GONNA_FLOP := { "title": "", "follow": "slowsundaygames.com", "site": false, "caption_size": 32, "gaps": [0.35, 1.3],
	"segments": [ {"shot": "helper", "at": "start", "from": 1.5, "amb": "day"},
		{"shot": "pasture", "at": "0:You", "from": 1.5},
		{"shot": "vineyard", "at": "0:And", "from": 1.5},
		{"shot": "desk", "desk": true, "at": "1:So", "from": 1.0},
		{"shot": "staff_farmhand", "at": "1:While", "from": 2.0, "zoom": 2.0, "centre": Vector2(540, 1440)},
		{"shot": "bakery", "at": "1:While#2", "from": 1.5, "zoom": 2.0, "centre": Vector2(640, 1300), "amb": "night"},
		{"shot": "pet", "at": "1:The", "from": 1.6, "zoom": 2.0, "centre": Vector2(540, 1440), "amb": "day"},
		{"shot": "timelapse", "at": "1:Close", "from": 1.5, "mute": true},
		{"shot": "stages", "at": "1:And#2", "from": 0.4, "mute": true},
		{"shot": "stages", "at": "1:farmhouse", "sync": ["1:this", 10.75], "speed": 8.0, "mute": true},
		{"shot": "stages", "at": "1:this", "from": 10.75, "mute": true},
		{"shot": "desk", "desk": true, "at": "2:So", "from": 6.2} ],
	"pops": [ {"kind": "bubble", "text": "Nobody needs\nanother farming\ngame.", "at": "start", "until": "0:You", "y": 110},
		{"kind": "arrow", "label": "MY GAME", "at": "1:lives", "until": "1:While", "y": 396} ],
	"end": "last" }
const ROMAN_BREAD := { "title": "", "follow": "slowsundaygames.com", "site": false, "caption_size": 32, "gaps": [0.45, 0.35],
	"segments": [ {"shot": "dev_bakery", "at": "start", "from": 1.0, "zoom": 2.0, "centre": Vector2(640, 1300), "amb": "night"},
		{"shot": "dev_hills", "at": "0:volcano", "from": 2.0, "amb": "day"},
		{"shot": "dev_bakery", "at": "0:When", "from": 2.5, "zoom": 2.0, "centre": Vector2(640, 1300), "amb": "night"},
		{"shot": "bread_night", "at": "0:Burnt", "from": 1.0, "zoom": 2.0, "centre": Vector2(640, 1300)},
		{"shot": "dev_bakery", "at": "0:see", "from": 3.5, "zoom": 2.0, "centre": Vector2(480, 1300)},
		{"shot": "bread_night", "at": "0:so", "from": 3.0},
		{"shot": "bakery", "at": "1:So", "from": 1.5},
		{"shot": "bread_night", "at": "1:It", "from": 2.5, "zoom": 2.0, "centre": Vector2(640, 1300)},
		{"shot": "bread_cart", "at": "2:And", "from": 1.2, "zoom": 2.0, "centre": Vector2(540, 1600), "amb": "day"} ],
	"dim": [["0:volcano", "0:When"], ["0:Burnt", "1:So"]],
	"pops": [ {"kind": "loaf", "label": "ROMAN BREAD", "at": "start", "until": "0:eighteen"},
		{"kind": "stat", "value": "1,800", "unit": "YEARS", "at": "0:eighteen", "until": "0:volcano"},
		{"kind": "volcano", "label": "A VOLCANO", "at": "0:volcano", "until": "0:When"},
		{"kind": "label", "text": "POMPEII", "under": "A ROMAN TOWN", "at": "0:town", "until": "0:When", "y": 330},
		{"kind": "stat", "value": "81", "unit": "LOAVES INSIDE", "at": "0:eighty-one", "until": "0:Burnt"},
		{"kind": "loaf", "label": "SCORED INTO SLICES", "at": "0:Burnt", "until": "1:So"},
		{"kind": "icon", "icon": "bread", "label": "TO MARKET", "sound": "tab_2", "at": "2:market", "until": "last"} ],
	"end": "last" }
const EPISODES := {"lead_wine": LEAD_WINE, "day_1": DAY_1, "roof": ROOF, "northern_lights": NORTHERN_LIGHTS, "sundial": SUNDIAL,
	"gonna_flop": GONNA_FLOP, "roman_bread": ROMAN_BREAD}

var ep: Dictionary
## Each take's words, with their times in the take.
var words: Array = []
var take_start: Array[float] = []
var gap_start: Array[float] = []
var total := 0.0
var _cues := {}


func _init(name: String, voice_dir: String) -> void:
	ep = EPISODES[name]
	while FileAccess.file_exists(voice_dir.path_join("take_%d.json" % words.size())):
		words.append(JSON.parse_string(FileAccess.get_file_as_string(voice_dir.path_join("take_%d.json" % words.size()))))
	var at := LEAD_IN
	for i in words.size():
		take_start.append(at)
		var end := at + float(words[i][-1]["end"])
		if i < words.size() - 1:
			gap_start.append(end + GAP_LEAD)
			at = gap_start[-1] + float(ep["gaps"][i]) + GAP_TAIL
		else:
			total = end + END_HOLD


## When a cue falls, in seconds into the video.
func cue(c: String) -> float:
	if not _cues.has(c):
		_cues[c] = _find(c)
	return _cues[c]


func _find(c: String) -> float:
	if c == "start":
		return 0.0
	if c == "last":
		return total - END_HOLD
	if c.begins_with("gap:"):
		return gap_start[int(c.trim_prefix("gap:"))]
	var take := int(c.get_slice(":", 0))
	var word := c.get_slice(":", 1)
	var nth := int(word.get_slice("#", 1)) if word.contains("#") else 1
	word = word.get_slice("#", 0).to_lower()
	for w in words[take]:
		if bare(String(w["text"])).to_lower() == word:
			nth -= 1
			if nth == 0:
				return take_start[take] + float(w["start"])
	push_error("devlog: no cue %s" % c)
	return 0.0


static func bare(text: String) -> String:
	return text.rstrip(".,!?")


## How many donkeys stand on the estate at a moment: one, then more and more until the whole herd, then one again.
func herd(t: float) -> int:
	var flood: Dictionary = ep["flood"]
	var start := cue(flood["start"])
	if t < start or t >= cue(flood["gone"]):
		return 1
	var k := clampf((t - start) / (cue(flood["full"]) - start), 0.0, 1.0)
	return 1 + int(ceil((int(flood["count"]) - 1) * k * k))


## The frame rate the estate manages with the donkeys on it at that moment.
func fps(t: float) -> int:
	var n := herd(t)
	return 60 if n <= 40 else clampi(roundi(60.0 * pow(40.0 / n, 1.2)), 3, 60)
