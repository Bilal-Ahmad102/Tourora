extends Control

class_name LoginScreen

## Scene opened once the player is logged in
const DESTINATION := "res://Scenes/MainMenu.tscn"

@export var email_label: Label
@export var email_field: LineEdit
@export var password_label: Label
@export var password_field: LineEdit
@export var confirm_password_label: Label
@export var confirm_password_field: LineEdit
@export var display_name_label: Label
@export var display_name_field: LineEdit
@export var status_label: Label
@export var submit_button: Button
@export var toggle_mode_button: Button
@export var guest_button: Button

var _mode_is_register := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	AuthManager.session_restored.connect(_on_session_restored)
	AuthManager.session_restore_failed.connect(_on_session_restore_failed)
	AuthManager.login_succeeded.connect(_on_login_succeeded)
	AuthManager.login_failed.connect(_on_login_failed)
	AuthManager.register_succeeded.connect(_on_register_succeeded)
	AuthManager.register_failed.connect(_on_register_failed)
	AuthManager.network_error.connect(_on_network_error)
	AuthManager.session_expired.connect(_on_session_expired)
	AuthManager.logged_out.connect(_on_logged_out)

	# submit_button/toggle_mode_button "pressed" signals are wired via the
	# scene file's [connection] blocks, matching this project's existing
	# convention (see UI.tscn) rather than connecting them here in code.

	_open_modal("Checking session...")
	_hide_form()
	AuthManager.try_restore_session()


func _on_session_restored(_user: Dictionary) -> void:
	_close_modal()
	get_tree().change_scene_to_file(DESTINATION)


func _on_session_restore_failed() -> void:
	status_label.text = ""
	_show_form()


func _on_submit_pressed() -> void:
	if password_field.text == "":
		status_label.text = "Password required"
		return

	if _mode_is_register:
		if password_field.text != confirm_password_field.text:
			status_label.text = "Passwords do not match"
			return
		_set_busy(true)
		status_label.text = ""
		AuthManager.register(email_field.text, password_field.text, display_name_field.text)
	else:
		_set_busy(true)
		status_label.text = ""
		AuthManager.login(email_field.text, password_field.text)


func _on_login_succeeded(_user: Dictionary) -> void:
	_close_modal()
	get_tree().change_scene_to_file(DESTINATION)


func _on_login_failed(code: String, message: String) -> void:
	_set_busy(false)
	status_label.text = _error_text_for(code, message)


func _on_register_succeeded(_user: Dictionary) -> void:
	_set_busy(false)
	status_label.text = "Account created -- please log in."
	_mode_is_register = false
	_apply_mode()
	password_field.text = ""


func _on_register_failed(code: String, message: String, _details: Variant) -> void:
	_set_busy(false)
	status_label.text = _error_text_for(code, message)


func _on_network_error(_context: String) -> void:
	_set_busy(false)
	status_label.text = "Cannot reach server. Is the backend running?"


# Mid-session forced logout (e.g. a reused/revoked refresh token) -- the
# player was already in the game, so re-open over the running scene.
func _on_session_expired() -> void:
	_open_modal("Your session expired. Please log in again.")
	_show_form()


func _on_logged_out() -> void:
	email_field.text = ""
	password_field.text = ""
	_open_modal("")
	_show_form()


## Plays without an account. Live weather and synced settings need a login, so they stay off.
func _on_guest_pressed() -> void:
	_close_modal()
	get_tree().change_scene_to_file(DESTINATION)


func _on_toggle_mode() -> void:
	_mode_is_register = !_mode_is_register
	status_label.text = ""
	_apply_mode()


func _apply_mode() -> void:
	confirm_password_label.visible = _mode_is_register
	confirm_password_field.visible = _mode_is_register
	display_name_label.visible = _mode_is_register
	display_name_field.visible = _mode_is_register
	submit_button.text = "Register" if _mode_is_register else "Log In"
	toggle_mode_button.text = "Have an account? Log In" if _mode_is_register else "Need an account? Register"


func _open_modal(status_text: String) -> void:
	status_label.text = status_text
	show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true


# Deliberately does not touch Input.mouse_mode here -- the Human-For-Scale
# controller's own _physics_process re-applies MOUSE_MODE_CAPTURED on its
# next unpaused tick based on its own untouched internal capture state.
func _close_modal() -> void:
	get_tree().paused = false
	hide()


func _set_busy(busy: bool) -> void:
	submit_button.disabled = busy
	guest_button.disabled = busy
	toggle_mode_button.disabled = busy


func _show_form() -> void:
	_set_busy(false)
	email_label.visible = true
	email_field.visible = true
	password_label.visible = true
	password_field.visible = true
	submit_button.visible = true
	toggle_mode_button.visible = true
	guest_button.visible = true
	_apply_mode()


func _hide_form() -> void:
	email_label.visible = false
	email_field.visible = false
	password_label.visible = false
	password_field.visible = false
	confirm_password_label.visible = false
	confirm_password_field.visible = false
	display_name_label.visible = false
	display_name_field.visible = false
	submit_button.visible = false
	toggle_mode_button.visible = false
	guest_button.visible = false


func _error_text_for(code: String, message: String) -> String:
	match code:
		"INVALID_CREDENTIALS":
			return "Incorrect email or password."
		"EMAIL_TAKEN":
			return "An account with that email already exists."
		"VALIDATION_ERROR":
			return message if message != "" else "Please check your input."
		"SESSION_INVALID":
			return "Session expired. Please log in again."
		_:
			return message if message != "" else "Something went wrong."
