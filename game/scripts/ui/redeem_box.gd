class_name RedeemBox
extends PanelContainer
## The website build's Redeem a code, opened from Settings: the code a creator gave away, and Redeem. A try the server
## turns down shows its reason in the box, and the box closes once the full game is open.

const WIDTH := 200
const CODE_LENGTH := 12

var _code: LineEdit
var _redeem: Button
var _failed: Label
var _asking := false
var _close: Callable


## Fills the box; `close` takes the box away. Its first button is the X, which Escape and B press.
func build(close: Callable) -> void:
	_close = close
	var col := Ui.column(self)
	var head := Ui.row(col)
	var title := Ui.label(head, tr("Redeem a code"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Ui.close_button(head, close)
	Ui.para(col, tr("Type the code you were given to unlock the full game."), WIDTH)
	var row := Ui.row(col)
	_code = LineEdit.new()
	_code.name = "RedeemCode"
	_code.placeholder_text = "XXXX-XXXX-XXXX"
	_code.max_length = 20
	_code.custom_minimum_size = Vector2(100, 0)
	_code.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_code)
	_redeem = Ui.button(row, tr("Redeem"), _try)
	_failed = Ui.para(col, "", WIDTH)
	_failed.add_theme_color_override("font_color", UiTheme.RED)
	_failed.visible = false
	_code.text_changed.connect(func(_t: String) -> void: _refresh())
	_code.text_submitted.connect(func(_t: String) -> void: _try())
	FullGame.finished.connect(_on_finished)
	tree_exited.connect(func() -> void: FullGame.finished.disconnect(_on_finished))
	_refresh()
	_code.grab_focus.call_deferred()


## Twelve letters and digits once the dashes and spaces are gone; which ones make a real code is the server's to say.
func _code_ok() -> bool:
	var code := FullGame.normalize(_code.text)
	for c in code:
		if not ((c >= "A" and c <= "Z") or (c >= "0" and c <= "9")):
			return false
	return code.length() == CODE_LENGTH


func _refresh() -> void:
	_redeem.disabled = _asking or not _code_ok()


func _try() -> void:
	if _asking or not _code_ok():
		return
	_asking = true
	_refresh()
	FullGame.redeem_code(_code.text)


func _on_finished(result: String) -> void:
	if result == "redeemed":
		_close.call()
		return
	if result not in ["refused", "unavailable"]:
		return
	_asking = false
	_failed.text = FullGame.refusal if result == "refused" else tr(RestoreBox.LINES["unavailable"])
	_failed.visible = true
	_refresh()
