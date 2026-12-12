extends "res://tests/test_case.gd"
## Asking Google Play for a rating at two happy moments: the first restored building and a whole year of festivals. Each
## asks once per player, only on a calm screen, and a computer asks nothing.

const FILE := "user://test_review.cfg"


class FakePhone extends Object:
	var asked := 0

	func ask_for_review() -> void:
		asked += 1


## A farm with the interface up and nothing on the screen, with a fake phone that counts the requests.
func _calm_farm() -> Dictionary:
	var game: Node = root.get_node("Game")
	root.get_node("Saves").enabled = false
	game.new_game()
	game.pets_chosen = true
	game.day_time = 8.0
	var main: Node2D = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	if main.hud._title != null:
		main.hud._title.queue_free()
		main.hud._title = null
	root.get_node("Settings").show_tutorial = false
	main.hud.close_windows()
	# The farm's first message is still on its way out.
	var waited := 0
	while waited < 600 and not main.hud._review_is_calm():
		main.hud._toast_queue.clear()
		await process_frame
		waited += 1
	var phone := FakePhone.new()
	DirAccess.remove_absolute(FILE)
	var was := [PhoneReview.phone, PhoneReview.path]
	PhoneReview.phone = phone
	PhoneReview.path = FILE
	return {"main": main, "phone": phone, "was": was}


func _restore(farm: Dictionary) -> void:
	PhoneReview.phone = farm["was"][0]
	PhoneReview.path = farm["was"][1]
	DirAccess.remove_absolute(FILE)
	farm["phone"].free()
	farm["main"].queue_free()
	root.get_node("Settings").show_tutorial = true
	root.get_node("Game").new_game()
	# The farm goes at the end of the frame, and the next test must not start while it is still listening to the game.
	await process_frame


func _earn(hud: Node, id: String) -> void:
	hud._note_review_moment({"id": id})


func _calm_for(hud: Node, seconds: float) -> void:
	hud._update_review(seconds)


func test_the_first_restored_building_asks_once_when_the_screen_is_calm() -> void:
	var farm := await _calm_farm()
	var hud: Node = farm["main"].hud
	var phone: FakePhone = farm["phone"]
	_calm_for(hud, 10.0)
	check(phone.asked == 0, "nothing is asked before the first building is restored")
	_earn(hud, "first_building")
	hud._toast_queue.append("The grove is yours")
	_calm_for(hud, 10.0)
	check(phone.asked == 0, "nothing is asked while a message is waiting to be read")
	hud._toast_queue.clear()
	_calm_for(hud, 1.0)
	check(phone.asked == 0, "nor before the screen has been calm for a few seconds")
	_calm_for(hud, 10.0)
	check(phone.asked == 1, "the first restored building asks for a rating once the screen is calm")
	_earn(hud, "first_building")
	_calm_for(hud, 10.0)
	check(phone.asked == 1, "reaching it again does not ask again")
	await _restore(farm)


func test_a_year_of_feasts_asks_once() -> void:
	var farm := await _calm_farm()
	var hud: Node = farm["main"].hud
	var phone: FakePhone = farm["phone"]
	_earn(hud, "villa_2")
	_earn(hud, "first_deed")
	_calm_for(hud, 10.0)
	check(phone.asked == 0, "other achievements ask for nothing")
	_earn(hud, "all_festivals")
	_calm_for(hud, 10.0)
	check(phone.asked == 1, "a whole year of festivals asks for a rating")
	_earn(hud, "all_festivals")
	_calm_for(hud, 10.0)
	check(phone.asked == 1, "reaching it again does not ask again")
	await _restore(farm)


func test_a_window_or_advice_holds_the_request_back() -> void:
	var farm := await _calm_farm()
	var hud: Node = farm["main"].hud
	var phone: FakePhone = farm["phone"]
	_earn(hud, "first_building")
	hud._open(hud._journal)
	_calm_for(hud, 10.0)
	check(phone.asked == 0, "an open window holds the request back")
	hud.close_windows()
	root.get_node("Settings").show_tutorial = true
	await process_frame
	await process_frame
	_calm_for(hud, 10.0)
	check(phone.asked == 0, "so does Uncle Marcus's advice")
	root.get_node("Settings").show_tutorial = false
	var waited := 0
	while waited < 600 and not hud._review_is_calm():
		await process_frame
		waited += 1
	_calm_for(hud, 10.0)
	check(phone.asked == 1, "and it is asked once they are gone")
	await _restore(farm)


func test_a_computer_asks_for_nothing() -> void:
	var was := [PhoneReview.phone, PhoneReview.path]
	PhoneReview.phone = null
	PhoneReview.path = FILE
	DirAccess.remove_absolute(FILE)
	check(not PhoneReview.ask("first_building"), "without the phone plugin nothing is asked")
	check(not PhoneReview.ask("year_of_feasts"), "at either moment")
	check(not FileAccess.file_exists(FILE), "and nothing is remembered")
	PhoneReview.phone = was[0]
	PhoneReview.path = was[1]
