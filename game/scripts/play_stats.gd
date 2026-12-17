class_name PlayStats
extends Node
## Anonymous play stats for slowsundaygames.com: how long the game ran and had the focus, and which milestones the
## player reached, posted as JSON to <base url>play.php at start, every EVERY seconds and once more as the game quits
## (last_report()). The player is only the SHA-256 of a random key kept in play.cfg. Settings > Gameplay turns it off.

const EVERY := 300.0
const MAX_SECONDS := 3600
const MAX_GAP_USEC := 10_000_000
const MAX_MILESTONES := 50
const REQUEST_SECONDS := 20.0

## This game's id on the server, such as farmus.
var game: String = ProjectSettings.get_setting("slowsunday/store_game", "")
## The server's address, ending in a slash.
var base_url := url()
## Where the key and the milestones already accepted are kept.
var cache_path := "user://play.cfg"
## Sends one report and answers done(code), with 0 when the server cannot be reached; the tests swap in a fake server.
var send: Callable = _post
## Whether the player lets the stats be sent.
var allowed := func() -> bool: return Settings.play_stats
## Whether this copy was exported with a feature; the tests pretend to be other copies.
var has_feature: Callable = OS.has_feature
## Whether the itch.io download's itch.txt is beside the game; empty means itch_marker(), and the tests give their own.
var itch_marked := Callable()
## The longest quitting waits for the last report's answer, in seconds.
var last_wait := 2.0

var _seconds := 0.0
var _focused := 0.0
## The clock at the last tick in microseconds, or 0 before the first.
var _last_tick := 0
var _has_focus := true
var _start_pending := true
var _sending := false
var _pending: Array[String] = []
var _timer := Timer.new()


func _init() -> void:
	_timer.wait_time = EVERY
	_timer.timeout.connect(_on_timer)
	add_child(_timer)


func _ready() -> void:
	_timer.start()
	Game.achievement_unlocked.connect(_on_achievement)
	FullGame.changed.connect(gather)
	Settings.changed.connect(_on_settings)
	count(Time.get_ticks_usec())
	gather()
	report()


## False on phones and the web, and in the editor and the tests unless --play-stats-url= names a server.
static func active_here(has: Callable = OS.has_feature, override := override_url()) -> bool:
	if has.call("android") or has.call("ios") or has.call("web"):
		return false
	if has.call("editor") or has.call("debug"):
		return override != ""
	return true


static func override_url() -> String:
	for arg in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if arg.begins_with("--play-stats-url="):
			return arg.trim_prefix("--play-stats-url=")
	return ""


## The server's address: --play-stats-url=, else the website store's, which --store-url= also changes.
static func url() -> String:
	var address := override_url()
	if address == "":
		address = WebStore.store_url()
	return address if address.ends_with("/") else address + "/"


## Where this copy came from: itch or the website for a copy with the website store, else the Steam demo or Steam.
static func channel(has: Callable = OS.has_feature, marked := Callable(), cache := "user://play.cfg") -> String:
	if has.call("web_store"):
		var cfg := ConfigFile.new()
		cfg.load(cache)
		if str(cfg.get_value("play", "channel", "")) == "itch":
			return "itch"
		var found: bool = marked.call() if marked.is_valid() else itch_marker()
		if found:
			# An update replaces the game's files, so the copy remembers it came from itch.
			cfg.set_value("play", "channel", "itch")
			cfg.save(cache)
			return "itch"
		return "website"
	if has.call("demo"):
		return "steam_demo"
	return "steam"


## Whether itch.txt, which only the itch.io download has, sits beside the game, or on a Mac beside its .app.
static func itch_marker(exe := OS.get_executable_path(), mac := OS.has_feature("macos")) -> bool:
	var dir := exe.get_base_dir()
	if FileAccess.file_exists(dir.path_join("itch.txt")):
		return true
	return mac and FileAccess.file_exists(dir.get_base_dir().get_base_dir().get_base_dir().path_join("itch.txt"))


## The one-way code that stands for this copy, from a key made once from 32 random bytes and kept in play.cfg.
func player() -> String:
	var cfg := ConfigFile.new()
	cfg.load(cache_path)
	var key := str(cfg.get_value("play", "key", ""))
	if key.length() != 64 or not key.is_valid_hex_number():
		key = Crypto.new().generate_random_bytes(32).hex_encode()
		cfg.set_value("play", "key", key)
		cfg.save(cache_path)
	return ("play|" + key).sha256_text()


## An achievement's milestone, its id lower-cased with every letter outside a-z, 0-9, _ and - made an underscore.
static func achievement(id: String) -> String:
	var out := ""
	for c in id.to_lower():
		out += c if (c >= "a" and c <= "z") or (c >= "0" and c <= "9") or c == "_" or c == "-" else "_"
	return ("ach:" + out).left(60)


## Every milestone reached so far: the achievements earned, the stages passed, the end of the free part and buying.
func reached() -> Array[String]:
	var all: Array[String] = []
	for id in Game.journal.achievements:
		all.append(achievement(String(id)))
	for stage in Data.get_value("play_stats.stages", []):
		if Game.journal.met(stage["when"]):
			all.append("stage:" + String(stage["id"]))
	if Game.demo_capped_villa():
		if FullGame.locked():
			all.append("trial_end")
		elif has_feature.call("demo"):
			all.append("demo_end")
	if FullGame.website() and FullGame.owned():
		all.append("bought")
	return all


## Queues every milestone reached and not yet accepted, which also counts the ones an older save already had.
func gather() -> void:
	if not allowed.call():
		return
	for milestone in reached():
		reach(milestone)


func reach(milestone: String) -> void:
	if not allowed.call() or milestone in _pending or milestone in _sent():
		return
	_pending.append(milestone)


## Adds the time since the last tick, except a gap long enough to be the computer asleep.
func count(now_usec: int) -> void:
	var gap := now_usec - _last_tick
	var first := _last_tick == 0
	_last_tick = now_usec
	if first or gap > MAX_GAP_USEC or gap < 0 or not allowed.call():
		return
	_seconds = minf(_seconds + gap / 1e6, MAX_SECONDS)
	if _has_focus:
		_focused = minf(_focused + gap / 1e6, MAX_SECONDS)


func report() -> void:
	if _sending or not allowed.call():
		return
	var seconds := mini(int(_seconds), MAX_SECONDS)
	var focused := mini(int(_focused), seconds)
	var milestones := _pending.slice(0, MAX_MILESTONES)
	var body := {
		"game": game, "channel": channel(has_feature, itch_marked, cache_path), "player": player(),
		"version": str(ProjectSettings.get_setting("application/config/version", "")),
		"start": _start_pending, "seconds": seconds, "focused": focused, "milestones": milestones,
	}
	_sending = true
	send.call(body, func(code: int) -> void:
		_sending = false
		if code != 200:
			return
		_start_pending = false
		_seconds = maxf(_seconds - seconds, 0.0)
		_focused = maxf(_focused - focused, 0.0)
		_mark_sent(milestones))


## Sends the run's last report and returns once it is answered, or after last_wait seconds, so quitting never hangs.
func last_report() -> void:
	if not allowed.call() or not is_inside_tree():
		return
	if not _sending:
		count(Time.get_ticks_usec())
		gather()
		report()
	var until := Time.get_ticks_msec() + int(last_wait * 1000.0)
	while _sending and Time.get_ticks_msec() < until:
		await get_tree().process_frame


## Drops the time and milestones waiting, for a player who has just turned the stats off.
func forget() -> void:
	_pending.clear()
	_seconds = 0.0
	_focused = 0.0


func pending() -> Array[String]:
	return _pending.duplicate()


func seconds() -> float:
	return _seconds


func focused() -> float:
	return _focused


func _process(_delta: float) -> void:
	count(Time.get_ticks_usec())


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_IN:
			_has_focus = true
		NOTIFICATION_APPLICATION_FOCUS_OUT:
			_has_focus = false


func _on_timer() -> void:
	gather()
	report()


func _on_achievement(a: Dictionary) -> void:
	reach(achievement(String(a["id"])))


func _on_settings() -> void:
	if not allowed.call():
		forget()


func _sent() -> Array:
	var cfg := ConfigFile.new()
	cfg.load(cache_path)
	return cfg.get_value("play", "sent", [])


func _mark_sent(milestones: Array) -> void:
	var cfg := ConfigFile.new()
	cfg.load(cache_path)
	var sent: Array = cfg.get_value("play", "sent", [])
	for milestone in milestones:
		if not milestone in sent:
			sent.append(milestone)
		_pending.erase(milestone)
	cfg.set_value("play", "sent", sent)
	cfg.save(cache_path)


func _post(body: Dictionary, done: Callable) -> void:
	var http := HTTPRequest.new()
	http.timeout = REQUEST_SECONDS
	add_child(http)
	http.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, _data: PackedByteArray) -> void:
		http.queue_free()
		print_verbose("Play stats: report answered %d (result %d)" % [code, result])
		done.call(code if result == HTTPRequest.RESULT_SUCCESS else 0))
	if http.request(base_url + "play.php", ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(body)) != OK:
		http.queue_free()
		done.call(0)
