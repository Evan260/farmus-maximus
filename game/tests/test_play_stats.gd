extends "res://tests/test_case.gd"
## The anonymous play stats: which copies send them and as which channel, the player's code, the report's fields and
## limits, the time counted, the milestones and when they count as sent, and the setting that turns it all off.

const CACHE := "user://test_play.cfg"
const STORE_CACHE := "user://test_play_store.cfg"
const MILESTONE := "^[a-z0-9][a-z0-9:_-]{0,59}$"

## Each report sent, with the function that answers it.
var _sent: Array = []
## Whether the fake website store says the full game is bought.
var _bought := false


## A PlayStats outside the tree, with a cache of its own and a fake server that holds each report until it is answered.
func _stats() -> PlayStats:
	_forget()
	_sent.clear()
	var stats := PlayStats.new()
	stats.cache_path = CACHE
	stats.allowed = func() -> bool: return true
	stats.send = func(body: Dictionary, done: Callable) -> void: _sent.append([body, done])
	return stats


## A PlayStats started in the tree as the game starts it, following the real setting.
func _started() -> PlayStats:
	var stats := _stats()
	stats.allowed = func() -> bool: return Settings.play_stats
	root.add_child(stats)
	return stats


func _answer(code: int) -> void:
	_sent[-1][1].call(code)


func _forget() -> void:
	for path in [CACHE, STORE_CACHE]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


## Lets a frame pass, since the first frame after tests that ran without one counts all that time and fires timers early.
func _settle() -> void:
	await process_frame
	await process_frame


func _features(names: Array) -> Callable:
	return func(feature: String) -> bool: return feature in names


func _same(a: Array, b: Array) -> bool:
	return str(a) == str(b)


func _well_formed(milestone: String) -> bool:
	return RegEx.create_from_string(MILESTONE).search(milestone) != null


func test_only_computer_copies_report_and_never_the_editor_or_the_tests() -> void:
	check(PlayStats.active_here(_features(["windows", "template", "release"]), ""), "a released copy on a computer reports")
	for phone in ["android", "ios", "web"]:
		check(not PlayStats.active_here(_features([phone, "template", "release"]), ""), "a copy on %s never does" % phone)
	check(not PlayStats.active_here(_features(["windows", "editor", "debug"]), ""), "nor the editor or a debug copy")
	check(PlayStats.active_here(_features(["windows", "editor", "debug"]), "http://localhost/api/slowsunday/"), "unless --play-stats-url= names a server")
	check(not PlayStats.active_here(), "so this test run sends nothing")
	check(PlayStats.url() == "https://slowsundaygames.com/api/slowsunday/", "reports go to slowsundaygames.com (%s)" % PlayStats.url())


func test_the_channel_follows_the_export_and_the_itch_marker() -> void:
	_forget()
	var marked := func() -> bool: return true
	var unmarked := func() -> bool: return false
	check(PlayStats.channel(_features(["web_store"]), unmarked, CACHE) == "website", "the website copy says website")
	check(PlayStats.channel(_features(["demo"]), marked, CACHE) == "steam_demo", "the Steam demo says steam_demo, since only a website copy can be itch")
	check(PlayStats.channel(_features([]), marked, CACHE) == "steam", "a plain computer copy is the Steam game")
	check(not FileAccess.file_exists(CACHE), "and none of them writes anything")
	check(PlayStats.channel(_features(["web_store"]), marked, CACHE) == "itch", "the website copy with itch.txt beside it is the itch copy")
	var cfg := ConfigFile.new()
	cfg.load(CACHE)
	check(cfg.get_value("play", "channel", "") == "itch", "which play.cfg remembers")
	check(PlayStats.channel(_features(["web_store"]), unmarked, CACHE) == "itch", "so it stays itch once an update has replaced its files")
	check(PlayStats.channel(_features(["demo"]), unmarked, CACHE) == "steam_demo", "while a copy without the website store never is")
	check(PlayStats.channel() == "steam", "this run is the Steam game")
	_forget()


func test_the_itch_marker_is_beside_the_game_or_its_mac_app() -> void:
	var folder := ProjectSettings.globalize_path("user://test_itch")
	var exe := folder.path_join("Farmus Maximus.exe")
	var mac_exe := folder.path_join("Farmus Maximus.app/Contents/MacOS/Farmus Maximus")
	DirAccess.make_dir_recursive_absolute(mac_exe.get_base_dir())
	check(not PlayStats.itch_marker(exe, false) and not PlayStats.itch_marker(mac_exe, true), "a download without itch.txt is not marked")
	FileAccess.open(folder.path_join("itch.txt"), FileAccess.WRITE).store_string("itch.io")
	check(PlayStats.itch_marker(exe, false), "itch.txt beside the game marks it")
	check(PlayStats.itch_marker(mac_exe, true), "as it does beside a Mac's .app")
	check(not PlayStats.itch_marker(mac_exe, false), "which only a Mac looks for")
	check(not PlayStats.itch_marker(), "and this run has none")
	DirAccess.remove_absolute(folder.path_join("itch.txt"))
	for dir in ["Farmus Maximus.app/Contents/MacOS", "Farmus Maximus.app/Contents", "Farmus Maximus.app", ""]:
		DirAccess.remove_absolute(folder.path_join(dir))


func test_the_player_is_a_one_way_code_of_a_key_kept_between_runs() -> void:
	var stats := _stats()
	var code := stats.player()
	var cfg := ConfigFile.new()
	cfg.load(CACHE)
	var key := str(cfg.get_value("play", "key", ""))
	check(key.length() == 64 and key == key.to_lower() and key.is_valid_hex_number(), "the key is 64 lower-case hex characters (%s)" % key)
	check(code == ("play|" + key).sha256_text(), "the player is the SHA-256 of play| and the key")
	check(code.length() == 64 and code == code.to_lower() and code != key, "so the key itself never leaves the computer")
	var later := PlayStats.new()
	later.cache_path = CACHE
	check(later.player() == code, "a later run is the same player")
	cfg.set_value("play", "key", "not a key")
	cfg.save(CACHE)
	check(later.player() != code and later.player() == later.player(), "a damaged key is made again once")
	stats.free()
	later.free()
	_forget()


func test_a_report_has_the_contract_fields_within_their_limits() -> void:
	var stats := _stats()
	for i in 60:
		stats.reach("ach:test_%d" % i)
	stats.count(1)
	for i in 500:
		stats.count(1 + (i + 1) * 9_000_000)
	stats.report()
	var body: Dictionary = _sent[0][0]
	var keys := body.keys()
	keys.sort()
	check(_same(keys, ["channel", "focused", "game", "milestones", "player", "seconds", "start", "version"]), "a report has exactly the contract's fields (%s)" % str(keys))
	check(body["game"] == "farmus" and body["channel"] == "steam" and body["player"] == stats.player(), "it names the game, the channel and the player")
	var version := str(body["version"])
	check(version == str(ProjectSettings.get_setting("application/config/version")) and RegEx.create_from_string("^[0-9A-Za-z.+-]{1,20}$").search(version) != null, "and the game's version (%s)" % version)
	check(body["start"] is bool and body["start"], "the first report of a run says so")
	check(body["seconds"] is int and body["seconds"] == PlayStats.MAX_SECONDS, "time waiting is kept to an hour (%s)" % str(body["seconds"]))
	check(body["focused"] is int and body["focused"] <= body["seconds"], "and the focused time is never more than it")
	check(body["milestones"].size() == PlayStats.MAX_MILESTONES and body["milestones"][0] == "ach:test_0", "at most 50 milestones go at once, the earliest first")
	_answer(200)
	check(stats.pending().size() == 10 and stats.seconds() == 0.0, "and the rest wait for the next report")
	stats.free()
	_forget()


func test_the_start_flag_holds_until_a_report_is_accepted() -> void:
	var stats := _stats()
	stats.report()
	check(_sent[0][0]["start"] and _sent[0][0]["seconds"] == 0, "the first report is the start, with no time yet")
	stats.report()
	check(_sent.size() == 1, "no second report goes while one is unanswered")
	_answer(0)
	stats.report()
	check(_sent.size() == 2 and _sent[1][0]["start"], "a report that did not get through leaves the start for the next")
	_answer(429)
	stats.report()
	check(_sent[2][0]["start"], "as does one the server turned away")
	_answer(200)
	stats.report()
	check(not _sent[3][0]["start"], "once one is accepted, the rest of the run is not the start")
	stats.free()
	_forget()


func test_time_counts_real_ticks_and_skips_the_computer_asleep() -> void:
	var stats := _stats()
	var now := 5_000_000
	stats.count(now)
	now += 2_000_000
	stats.count(now)
	check(is_equal_approx(stats.seconds(), 2.0), "the time between two ticks counts (%.2f)" % stats.seconds())
	now += 3600 * 1_000_000
	stats.count(now)
	check(is_equal_approx(stats.seconds(), 2.0), "a gap over ten seconds is the computer asleep and does not count (%.2f)" % stats.seconds())
	now += 1_000_000
	stats.count(now)
	check(is_equal_approx(stats.seconds(), 3.0), "and the count carries on after it")
	stats.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	now += 4_000_000
	stats.count(now)
	check(is_equal_approx(stats.seconds(), 7.0) and is_equal_approx(stats.focused(), 3.0), "time in another window counts as played but not focused")
	stats.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	now += 1_000_000
	stats.count(now)
	check(is_equal_approx(stats.focused(), 4.0), "and focused time counts again once the window has the focus")
	stats.report()
	_answer(200)
	now += 5_000_000
	stats.count(now)
	stats.report()
	check(_sent[1][0]["seconds"] == 5 and _sent[1][0]["focused"] == 5, "each report has only the time since the last accepted one")
	stats.free()
	_forget()


func test_a_report_that_fails_keeps_its_time_for_the_next() -> void:
	var stats := _stats()
	stats.count(1_000_000)
	stats.count(9_000_000)
	stats.report()
	stats.count(12_000_000)
	_answer(0)
	stats.report()
	check(_sent[1][0]["seconds"] == 11, "the time of a report that did not get through goes with the next (%s)" % str(_sent[1][0]["seconds"]))
	stats.count(14_000_000)
	_answer(200)
	check(is_equal_approx(stats.seconds(), 2.0), "and time counted while a report was on its way stays for the one after")
	stats.free()
	_forget()


func test_milestones_count_as_sent_only_once_the_server_accepts_them() -> void:
	var stats := _stats()
	stats.reach("ach:first_harvest")
	stats.reach("ach:first_harvest")
	stats.report()
	check(_same(_sent[0][0]["milestones"], ["ach:first_harvest"]), "a milestone reached twice goes once")
	_answer(500)
	check(_same(stats.pending(), ["ach:first_harvest"]), "one the server did not accept waits for the next report")
	stats.report()
	check(_same(_sent[1][0]["milestones"], ["ach:first_harvest"]), "and goes with it")
	stats.reach("stage:01-first-harvest")
	_answer(200)
	check(_same(stats.pending(), ["stage:01-first-harvest"]), "an accepted one is done with, while one reached meanwhile still waits")
	stats.reach("ach:first_harvest")
	check(not "ach:first_harvest" in stats.pending(), "an accepted milestone is not queued again")
	var later := PlayStats.new()
	later.cache_path = CACHE
	later.allowed = func() -> bool: return true
	later.reach("ach:first_harvest")
	check(later.pending().is_empty(), "even in a later run, since play.cfg remembers it")
	stats.free()
	later.free()
	_forget()


func test_turning_the_setting_off_sends_nothing_and_drops_what_waits() -> void:
	var stats := _started()
	check(Settings.play_stats and _sent.size() == 1 and _sent[0][0]["start"], "the setting is on by default and the game reports as it starts")
	_answer(200)
	var now := Time.get_ticks_usec()
	stats.count(now + 5_000_000)
	stats.reach("ach:first_harvest")
	Settings.set_value("play_stats", false)
	check(stats.pending().is_empty() and stats.seconds() == 0.0, "turning it off drops the time and the milestones waiting")
	stats.count(now + 9_000_000)
	stats.reach("ach:harvest_100")
	stats.gather()
	stats.report()
	var before := Time.get_ticks_msec()
	await stats.last_report()
	check(_sent.size() == 1 and Time.get_ticks_msec() - before < 100, "and nothing more is sent, not even as the game quits, which waits for nothing")
	check(stats.pending().is_empty() and stats.seconds() == 0.0, "or kept for later")
	Settings.set_value("play_stats", true)
	stats.free()
	_forget()
	var off := _stats()
	off.allowed = func() -> bool: return false
	off.report()
	check(_sent.is_empty() and not FileAccess.file_exists(CACHE), "a run with it off sends nothing and makes no key")
	off.free()


func test_quitting_waits_for_the_last_report_until_it_is_answered() -> void:
	await _settle()
	var stats := _started()
	_answer(200)
	stats.send = func(body: Dictionary, done: Callable) -> void:
		_sent.append([body, done])
		create_timer(0.2).timeout.connect(done.bind(200))
	var before := Time.get_ticks_msec()
	await stats.last_report()
	var took := Time.get_ticks_msec() - before
	check(_sent.size() == 2 and not _sent[1][0]["start"], "quitting sends one last report")
	check(took >= 150 and took < 1000, "and quits as soon as it is answered (%d ms)" % took)
	stats.free()
	_forget()


func test_quitting_never_waits_more_than_two_seconds() -> void:
	var stats := _started()
	_answer(200)
	check(is_equal_approx(stats.last_wait, 2.0), "quitting waits two seconds at most for the last report")
	stats.last_wait = 0.4
	var before := Time.get_ticks_msec()
	await stats.last_report()
	var took := Time.get_ticks_msec() - before
	check(_sent.size() == 2 and took >= 350 and took < 1500, "so a server that never answers holds quitting only that long (%d ms)" % took)
	stats.free()
	_forget()


func test_quitting_waits_for_a_report_already_on_its_way() -> void:
	await _settle()
	var stats := _started()
	create_timer(0.2).timeout.connect(func() -> void: _answer(200))
	var before := Time.get_ticks_msec()
	await stats.last_report()
	var took := Time.get_ticks_msec() - before
	check(_sent.size() == 1 and took >= 150 and took < 1000, "the report on its way is waited for rather than sent again (%d ms)" % took)
	stats.free()
	var loose := _stats()
	before = Time.get_ticks_msec()
	await loose.last_report()
	check(_sent.is_empty() and Time.get_ticks_msec() - before < 100, "and a PlayStats the game has not started waits for nothing")
	loose.free()
	_forget()


func test_every_way_of_quitting_goes_through_the_last_report() -> void:
	check(not (Engine.get_main_loop() as SceneTree).auto_accept_quit, "closing the window leaves quitting to the game")
	check(root.close_requested.is_connected(Awards.quit), "which quits once the last report is answered")
	check(Updater.quit_game == Awards.quit, "as an update's restart does")
	check(FileAccess.get_file_as_string("res://scripts/ui/title_screen.gd").contains("Awards.quit()"), "and the title's Quit button")
	check(Awards.play == null, "the tests have no play stats, so nothing there waits")


func test_achievement_milestones_are_their_ids_made_safe() -> void:
	check(PlayStats.achievement("villa_2") == "ach:villa_2", "an achievement id goes as it is")
	check(PlayStats.achievement("Year of Feasts!") == "ach:year_of_feasts_", "lower-cased, with other letters made underscores (%s)" % PlayStats.achievement("Year of Feasts!"))
	for a in Data.get_value("achievements", []):
		var milestone := PlayStats.achievement(String(a["id"]))
		check(_well_formed(milestone), "every achievement makes a well-formed milestone (%s)" % milestone)


func test_the_stages_are_numbered_in_the_order_every_player_passes_them() -> void:
	var stages: Array = Data.get_value("play_stats.stages", [])
	check(stages.size() >= 5 and stages.size() <= 12, "there are 5 to 12 stages (%d)" % stages.size())
	var stats := _stats()
	Game.new_game()
	check(stats.reached().is_empty(), "a new farm has reached none of them")
	for i in stages.size():
		var id := String(stages[i]["id"])
		check(id.begins_with("%02d-" % (i + 1)) and _well_formed("stage:" + id), "stage %d is numbered in order (%s)" % [i + 1, id])
	Game.stats["harvested"] = 1
	check(_same(stats.reached(), ["stage:01-first-harvest"]), "the first harvest is the first stage")
	Game.stats["earned"] = 30
	Game.villa_stage = 2
	check(_same(stats.reached(), ["stage:01-first-harvest", "stage:02-first-sale", "stage:03-restored-farmhouse"]), "then the first sale and the restored farmhouse")
	Game.villa_stage = Game.villa_stages().size()
	check(stats.reached().size() == stages.size() and stats.reached()[-1] == "stage:08-grand-estate", "and the grand estate is the last")
	stats.free()
	Game.new_game()
	_forget()


func test_the_first_report_carries_what_the_save_already_reached() -> void:
	Game.new_game()
	Game.journal.achievements["first_harvest"] = true
	Game.stats["harvested"] = 3
	var stats := _started()
	var sent: Array = _sent[0][0]["milestones"]
	check(_sent[0][0]["start"] and "ach:first_harvest" in sent and "stage:01-first-harvest" in sent, "achievements and stages from an older save go with the first report (%s)" % str(sent))
	_answer(200)
	Game.achievement_unlocked.emit({"id": "harvest_100"})
	check(_same(stats.pending(), ["ach:harvest_100"]), "and an achievement earned while playing is queued at once")
	stats.free()
	Game.new_game()
	_forget()


func test_a_redeemed_giveaway_code_is_bought() -> void:
	var stats := _stats()
	var web := WebStore.new()
	web.cache_path = STORE_CACHE
	web.send = func(endpoint: String, _body: Dictionary, done: Callable) -> void: done.call(200, {"owned": endpoint == "redeem"})
	web.open_url = func(_url: String) -> void: pass
	root.add_child(web)
	FullGame.cache_path = STORE_CACHE
	FullGame.use_store(web, web.game)
	check(FullGame.locked() and not "bought" in stats.reached(), "a website copy without the full game has bought nothing")
	FullGame.redeem_code("QX7P-29HD-MM4F")
	check(FullGame.owned() and "bought" in stats.reached(), "a giveaway code redeemed is bought, as a restored purchase is")
	FullGame.use_store(null)
	FullGame.cache_path = "user://store.cfg"
	web.free()
	stats.free()
	_forget()


func test_the_end_of_the_free_part_and_buying_are_milestones() -> void:
	_forget()
	_bought = false
	var web := WebStore.new()
	web.cache_path = STORE_CACHE
	web.send = func(_endpoint: String, _body: Dictionary, done: Callable) -> void: done.call(200, {"owned": _bought})
	web.open_url = func(_url: String) -> void: pass
	root.add_child(web)
	FullGame.cache_path = STORE_CACHE
	FullGame.use_store(web, web.game)
	var stats := _stats()
	Game.new_game()
	Game.villa_stage = 2
	check(FullGame.locked() and not "trial_end" in stats.reached(), "the website copy has not reached the end of its free part before the villa rustica")
	Game.villa_stage = 3
	check("trial_end" in stats.reached() and not "demo_end" in stats.reached(), "and reaches it with the villa rustica")
	check(not "bought" in stats.reached(), "nothing is bought yet")
	_bought = true
	FullGame.restore()
	check(FullGame.owned() and "bought" in stats.reached() and not "trial_end" in stats.reached(), "buying or restoring the full game is bought")
	FullGame.use_store(null)
	FullGame.cache_path = "user://store.cfg"
	web.free()
	Game.acts_as_demo = true
	stats.has_feature = _features(["demo"])
	check("demo_end" in stats.reached() and not "trial_end" in stats.reached() and not "bought" in stats.reached(), "the Steam demo at its last villa stage is the demo's end")
	Game.acts_as_demo = false
	stats.free()
	Game.new_game()
	_forget()
