extends Node
## The link to the store and the desktop: Steam achievements and rich presence when the game runs through Steam, the
## phone's own achievements (Google Play Games or Game Center), the demo's store page, taskbar alerts, and on a computer
## the anonymous play stats (PlayStats).

## How often, in seconds, the rich presence is looked at; Steam is only told when it has changed.
const PRESENCE_EVERY := 2.0

var _steam: Object = null
## The phone's achievement services this build reaches, by singleton name; none on a computer.
var phones := {}
## The rich presence keys last sent to Steam.
var _presence := {}
var _presence_wait := 0.0
## The anonymous play stats, on a computer that sends them; null elsewhere.
var play: PlayStats = null
var _quitting := false


func _ready() -> void:
	if Engine.has_singleton("Steam"):
		var steam: Object = Engine.get_singleton("Steam")
		var started: Dictionary = steam.call("steamInitEx")
		# Without the Steam client running the game plays on, and achievements stay in the save until a later start.
		if int(started.get("status", -1)) == 0:
			_steam = steam
		else:
			print_verbose("Steam unavailable: ", started.get("verbal", ""))
	phones = PhoneAchievements.found()
	PhoneAchievements.start(phones)
	Game.achievement_unlocked.connect(_on_achievement)
	Game.cart_returned.connect(func(_c): alert())
	Game.storage_full.connect(alert)
	Game.order_added.connect(alert)
	sync_achievements.call_deferred()
	# Trial runs such as the maxed farm are not players, so they report only to a server named on the command line.
	if PlayStats.active_here() and (not Dev.no_save() or PlayStats.override_url() != ""):
		play = PlayStats.new()
		add_child(play)
	# The game quits itself, after the play stats' last report, when the window is closed or an update restarts it.
	get_tree().set_auto_accept_quit(false)
	get_tree().root.close_requested.connect(quit)
	Updater.quit_game = quit


func _process(delta: float) -> void:
	if _steam:
		_steam.call("run_callbacks")
		_presence_wait -= delta
		if _presence_wait <= 0.0:
			_presence_wait = PRESENCE_EVERY
			update_presence()


## What a Steam friend sees the player doing, as tokens of tools/steam/rich_presence.vdf and the values they fill in.
func presence() -> Dictionary:
	var hud := get_tree().get_first_node_in_group("hud")
	if hud and hud.title_open():
		return {"steam_display": "#Title"}
	if is_instance_valid(Dev.m) and Dev.m.market.visible:
		return {"steam_display": "#Town"}
	if is_instance_valid(Dev.m) and Dev.m.interior.visible:
		return {"steam_display": "#Inside"}
	# The values come before steam_display, which Steam shows as soon as it is set.
	return {"stage": str(clampi(Game.villa_stage, 1, Game.villa_stages().size())), "day": str(Game.calendar.day + 1),
		"steam_display": "#Estate"}


## Sends Steam only the rich presence keys that changed since the last time.
func update_presence() -> void:
	if not _steam:
		return
	var now := presence()
	for key in now:
		if _presence.get(key) != now[key]:
			_steam.call("setRichPresence", key, now[key])
	_presence = now


## Sends every achievement in the save to Steam and the phone's service, so ones earned offline or before either was available still count.
func sync_achievements() -> void:
	for id in Game.journal.achievements:
		_unlock(String(id))


func _on_achievement(a: Dictionary) -> void:
	_unlock(String(a["id"]))


func _unlock(id: String, trial := Dev.no_save()) -> void:
	# The demo and maxed farms, tests and other trial runs grant achievements freely, so none of theirs reach a store.
	if trial:
		return
	if _steam:
		_steam.call("setAchievement", id)
		_steam.call("storeStats")
	send_to_phone(id)


## Unlocks an achievement on the phone's service: Game Center by the game's own id, and Play Games by its Play Console id
## in balance.json once it has one.
func send_to_phone(id: String) -> void:
	PhoneAchievements.unlock(id, Data.get_value("play_games.achievements", {}), phones)


## Whether the game is connected to a running Steam client, which opens store pages in Steam itself.
func steam_running() -> bool:
	return _steam != null


## The full game's Steam app id, which the demo's wishlist buttons open; 0, which hides them, until Steamworks gives it.
func full_game_app_id() -> int:
	return int(Dev.get_arg("app-id", str(Data.get_value("demo.full_game_app_id", 0))))


## The full game's store page: in the Steam client when Steam is running, otherwise on the Steam website.
func store_url() -> String:
	return ("steam://store/%d" if steam_running() else "https://store.steampowered.com/app/%d/") % full_game_app_id()


func open_store() -> void:
	OS.shell_open(store_url())


## Quits once the play stats' last report is answered, or after two seconds at most.
func quit() -> void:
	if _quitting:
		return
	_quitting = true
	if play:
		await play.last_report()
	get_tree().quit()


## Flashes the taskbar button when something happens while the player is in another window.
func alert() -> void:
	if Settings.notifications and not get_window().has_focus():
		DisplayServer.window_request_attention()
