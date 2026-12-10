class_name RestoreBox
extends PanelContainer
## The website build's Restore purchase, opened from Settings: the email address the full game was bought with, Send
## code, the code the server emails to it, and Unlock. A try that fails says why in the box, and the box closes once the
## full game is open.

## The line for each way a try can fail.
const LINES := {
	"wrong_code": "That code isn't right, or it has run out. Please check it, or send a new one.",
	"not_bought": "That email address hasn't bought the full game. Please use the address you paid with.",
	"busy": "That was a lot of tries in a short time. Please wait a few minutes and try again.",
	"unavailable": "The store cannot be reached right now. Please try again later.",
}

const WIDTH := 200
const CODE_LENGTH := 6

var _email: LineEdit
var _code: LineEdit
var _send: Button
var _unlock: Button
var _sent: Label
var _failed: Label
var _asking := false
var _close: Callable


## Fills the box; `close` takes the box away. Its first button is the X, which Escape and B press.
func build(close: Callable) -> void:
	_close = close
	var col := Ui.column(self)
	var head := Ui.row(col)
	var title := Ui.label(head, tr("Restore purchase"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Ui.close_button(head, close)
	Ui.para(col, tr("Type the email address you bought the full game with, and we will send a code to it."), WIDTH)
	var row := Ui.row(col)
	_email = _field(row, "RestoreEmail", tr("Email address"), 254)
	_send = Ui.button(row, tr("Send code"), _send_code)
	_sent = Ui.para(col, tr("If that address bought the full game, a code is on its way to it. It works for 15 minutes."), WIDTH)
	_sent.add_theme_color_override("font_color", UiTheme.MUTED)
	_sent.visible = false
	_failed = Ui.para(col, "", WIDTH)
	_failed.add_theme_color_override("font_color", UiTheme.RED)
	_failed.visible = false
	var code_row := Ui.row(col)
	_code = _field(code_row, "RestoreCode", tr("6-digit code"), CODE_LENGTH)
	_unlock = Ui.button(code_row, tr("Unlock"), _restore)
	_email.text_changed.connect(func(_t: String) -> void: _refresh())
	_code.text_changed.connect(func(_t: String) -> void: _refresh())
	_email.text_submitted.connect(func(_t: String) -> void: _send_code())
	_code.text_submitted.connect(func(_t: String) -> void: _restore())
	FullGame.finished.connect(_on_finished)
	tree_exited.connect(func() -> void: FullGame.finished.disconnect(_on_finished))
	_refresh()
	_email.grab_focus.call_deferred()


func _field(parent: Node, id: String, hint: String, longest: int) -> LineEdit:
	var field := LineEdit.new()
	field.name = id
	field.placeholder_text = hint
	field.max_length = longest
	field.custom_minimum_size = Vector2(100, 0)
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(field)
	return field


func _email_ok() -> bool:
	var email := _email.text.strip_edges()
	var at := email.find("@")
	return at > 0 and email.find(".", at) > at + 1 and not email.ends_with(".") and not email.contains(" ")


func _code_ok() -> bool:
	var code := _code.text.strip_edges()
	return code.length() == CODE_LENGTH and code.is_valid_int()


func _refresh() -> void:
	_send.disabled = _asking or not _email_ok()
	_unlock.disabled = _asking or not _email_ok() or not _code_ok()


func _send_code() -> void:
	if _asking or not _email_ok():
		return
	_asking = true
	_refresh()
	FullGame.send_code(_email.text)


func _restore() -> void:
	if _asking or not _email_ok() or not _code_ok():
		return
	_asking = true
	_refresh()
	FullGame.restore_with_code(_email.text, _code.text)


func _on_finished(result: String) -> void:
	_asking = false
	_failed.visible = result in LINES
	if _failed.visible:
		_failed.text = tr(LINES[result])
	if result == "restored":
		_close.call()
		return
	if result == "code_sent":
		_sent.visible = true
		_code.grab_focus()
	_refresh()
