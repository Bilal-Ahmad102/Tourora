extends Node

# Global auth/session singleton (see project.godot [autoload]). Owns the only
# HTTPRequest/Timer that talk to the backend and the only code that reads or
# writes the local session file. Everything else (LoginScreen, UIController)
# only ever talks to this node, never to the network or user:// directly.

const BASE_URL := "http://localhost:4000"
const CONFIG_PATH := "user://session.cfg"
const REFRESH_SAFETY_MARGIN_SECONDS := 60.0

signal login_succeeded(user: Dictionary)
signal login_failed(code: String, message: String)
signal register_succeeded(user: Dictionary)
signal register_failed(code: String, message: String, details: Variant)
signal logged_out()
signal session_restored(user: Dictionary)
signal session_restore_failed()
signal session_expired()
signal token_refreshed(expires_in: float)
signal preferences_updated(user: Dictionary)
signal network_error(context: String)

var access_token: String = ""
var refresh_token: String = ""
var current_user: Dictionary = {}

var _http: HTTPRequest
var _refresh_timer: Timer
var _busy: bool = false


func _ready() -> void:
	_http = HTTPRequest.new()
	_http.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_http)

	_refresh_timer = Timer.new()
	_refresh_timer.process_mode = Node.PROCESS_MODE_ALWAYS
	_refresh_timer.one_shot = true
	_refresh_timer.timeout.connect(_on_refresh_timer_timeout)
	add_child(_refresh_timer)


func is_logged_in() -> bool:
	return access_token != ""


func get_access_token() -> String:
	return access_token


# Called once by LoginScreen on startup: try to silently resume a session
# from the refresh token saved on a previous run, if any.
func try_restore_session() -> void:
	refresh_token = _load_refresh_token()
	if refresh_token == "":
		session_restore_failed.emit()
		return

	_do_refresh(
		func(user: Dictionary): session_restored.emit(user),
		func(): session_restore_failed.emit()
	)


func register(email: String, password: String, display_name: String) -> void:
	var body := {"email": email, "password": password}
	if display_name != "":
		body["displayName"] = display_name

	_request(HTTPClient.METHOD_POST, "/auth/register", body, false,
		func(data: Dictionary): register_succeeded.emit(data),
		func(code: String, message: String, details): register_failed.emit(code, message, details)
	)


func login(email: String, password: String) -> void:
	_request(HTTPClient.METHOD_POST, "/auth/login", {"email": email, "password": password}, false,
		func(data: Dictionary): _on_login_ok(data),
		func(code: String, message: String, _details): login_failed.emit(code, message)
	)


func _on_login_ok(data: Dictionary) -> void:
	access_token = data.accessToken
	refresh_token = data.refreshToken
	current_user = data.user
	_save_refresh_token(refresh_token)
	_schedule_refresh(float(data.expiresIn))
	login_succeeded.emit(current_user)


func logout() -> void:
	var captured_access_token := access_token
	var captured_refresh_token := refresh_token
	_clear_local_session()

	if captured_access_token != "" and captured_refresh_token != "":
		_request_with_token(HTTPClient.METHOD_POST, "/auth/logout", {"refreshToken": captured_refresh_token},
			captured_access_token, func(_d): pass, func(_c, _m, _d): pass)

	logged_out.emit()


func update_preferences(prefs: Dictionary) -> void:
	_request(HTTPClient.METHOD_PATCH, "/auth/me/preferences", {"preferences": prefs}, true,
		func(data: Dictionary):
			current_user = data
			preferences_updated.emit(current_user),
		func(code: String, message: String, details):
			if code == "TOKEN_EXPIRED":
				_do_refresh(
					func(_u): update_preferences(prefs),
					func(): session_expired.emit()
				)
	)


# --- Refresh -----------------------------------------------------------

func _schedule_refresh(expires_in: float) -> void:
	var delay: float = max(expires_in - REFRESH_SAFETY_MARGIN_SECONDS, 5.0)
	_refresh_timer.start(delay)


func _on_refresh_timer_timeout() -> void:
	_do_refresh(
		func(_user: Dictionary): token_refreshed.emit(0.0),
		func(): pass
	)


# Shared by try_restore_session(), the proactive timer, and the reactive
# 401 retry path. On success, overwrites refresh_token with the ROTATED
# value from the response -- the old one is now dead server-side.
func _do_refresh(on_ok: Callable, on_fail: Callable) -> void:
	if refresh_token == "":
		on_fail.call()
		return

	_request(HTTPClient.METHOD_POST, "/auth/refresh", {"refreshToken": refresh_token}, false,
		func(data: Dictionary):
			access_token = data.accessToken
			refresh_token = data.refreshToken
			current_user = data.user
			_save_refresh_token(refresh_token)
			_schedule_refresh(float(data.expiresIn))
			on_ok.call(current_user),
		func(code: String, _message: String, _details):
			if code == "SESSION_INVALID":
				_clear_local_session()
			on_fail.call()
	)


# --- Local persistence ---------------------------------------------------
# Only the refresh token is ever written to disk -- never the access token,
# never the password.

func _save_refresh_token(token: String) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("session", "refresh_token", token)
	cfg.save(CONFIG_PATH)


func _load_refresh_token() -> String:
	var cfg := ConfigFile.new()
	if cfg.load(CONFIG_PATH) != OK:
		return ""
	return cfg.get_value("session", "refresh_token", "")


func _clear_local_session() -> void:
	access_token = ""
	refresh_token = ""
	current_user = {}
	if FileAccess.file_exists(CONFIG_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(CONFIG_PATH))


# --- HTTP plumbing ---------------------------------------------------------

func _request(method: int, path: String, body: Dictionary, auth: bool, on_success: Callable, on_error: Callable) -> void:
	_request_with_token(method, path, body, access_token if auth else "", on_success, on_error)


func _request_with_token(method: int, path: String, body: Dictionary, bearer_token: String, on_success: Callable, on_error: Callable) -> void:
	if _busy:
		on_error.call("BUSY", "Another request is already in progress", null)
		return
	_busy = true

	var headers := ["Content-Type: application/json"]
	if bearer_token != "":
		headers.append("Authorization: Bearer " + bearer_token)

	var body_json := "" if body.is_empty() else JSON.stringify(body)

	var err := _http.request(BASE_URL + path, headers, method, body_json)
	if err != OK:
		_busy = false
		network_error.emit(path)
		on_error.call("NETWORK_ERROR", "Could not reach server", null)
		return

	var response: Array = await _http.request_completed
	_busy = false

	var http_result: int = response[0]
	var response_code: int = response[1]
	var response_body: PackedByteArray = response[3]

	if http_result != HTTPRequest.RESULT_SUCCESS or response_code == 0:
		network_error.emit(path)
		on_error.call("NETWORK_ERROR", "Could not reach server", null)
		return

	var parsed: Variant = {}
	var text := response_body.get_string_from_utf8()
	if text != "":
		var json := JSON.new()
		if json.parse(text) == OK:
			parsed = json.get_data()

	if response_code >= 200 and response_code < 300:
		on_success.call(parsed if parsed is Dictionary else {})
	else:
		var code: String = parsed.get("error", "UNKNOWN") if parsed is Dictionary else "UNKNOWN"
		var message: String = parsed.get("message", "") if parsed is Dictionary else ""
		var details: Variant = parsed.get("details") if parsed is Dictionary else null
		on_error.call(code, message, details)
