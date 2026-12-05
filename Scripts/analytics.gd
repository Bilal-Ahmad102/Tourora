extends Node

## Analytics tracker (Module 11). Times each tour, notes the POIs visited and the view used,
## and sends one record to the backend when the tour ends. Also holds the like state and the
## recommendations shown on the map cards. Guests (not logged in) are never tracked.
##
## A finished session is written to QUEUE_PATH before it is sent and removed once the backend
## has it, so a failed send or a quit mid-tour is resent at the next launch or session end.

signal recommendations_changed
signal like_changed(destination_id: String, liked: bool)
signal report_received(rows: Array)
signal report_failed(code: String)

const QUEUE_PATH := "user://analytics_queue.json"
## Shorter tours are not sent (the backend ignores them too)
const MIN_SESSION_SECONDS := 10

## Destination id of the tour in progress, or "" between tours
var destination := ""
## destination id -> true, for the logged-in user
var liked := {}
## Destination ids, best recommendation first. Empty until fetched.
var recommended: Array[String] = []

var _seconds := 0.0
var _mode_seconds := {"first_person": 0.0, "third_person": 0.0, "vr": 0.0}
var _pois: Array[String] = []
var _device := "desktop"
var _sending := false


func _ready() -> void:
	# Paused time (pause menu open) doesn't count, so the default pausable mode is kept
	get_tree().auto_accept_quit = false
	AuthManager.login_succeeded.connect(func(_u): _on_logged_in())
	AuthManager.session_restored.connect(func(_u): _on_logged_in())
	AuthManager.logged_out.connect(func():
		liked.clear()
		recommended.clear()
		recommendations_changed.emit())


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		# Saved now, sent at the next launch: the app is gone before a request could finish
		end_session(false)
		get_tree().quit()


func _process(delta: float) -> void:
	if destination == "":
		return
	_seconds += delta
	_mode_seconds[_current_mode()] += delta
	if _vr_active():
		_device = "vr"


## Called when a map starts loading.
func start_session(destination_id: String) -> void:
	end_session()
	if not AuthManager.is_logged_in():
		return
	destination = destination_id
	_seconds = 0.0
	for mode in _mode_seconds:
		_mode_seconds[mode] = 0.0
	_pois.clear()
	_device = "vr" if _vr_active() else "desktop"


## Called when leaving a map (main menu, quit). send=false only saves it to the queue.
func end_session(send := true) -> void:
	if destination == "":
		return
	if _seconds >= MIN_SESSION_SECONDS and AuthManager.is_logged_in():
		var mode: String = _mode_seconds.keys().reduce(func(a, b): return a if _mode_seconds[a] >= _mode_seconds[b] else b)
		var queue := _load_queue()
		queue.append({
			"user_id": str(AuthManager.current_user.get("id", "")),
			"body": {
				"destinationId": destination,
				"timeSpentSeconds": int(_seconds),
				"visitedPois": _pois.duplicate(),
				"navigationMode": mode,
				"device": _device,
			},
		})
		_save_queue(queue)
	destination = ""
	if send:
		flush()


## A narration point the player walked into, e.g. "lighthouse".
func visit_poi(poi_id: String) -> void:
	if destination != "" and poi_id not in _pois:
		_pois.append(poi_id)


func is_liked(destination_id: String) -> bool:
	return liked.has(destination_id)


## FR1.7: one like per destination, a second press removes it. Shown at once, undone if the send fails.
func toggle_like(destination_id: String) -> void:
	if not AuthManager.is_logged_in():
		return
	var now_liked := not is_liked(destination_id)
	_set_liked(destination_id, now_liked)
	var method := HTTPClient.METHOD_PUT if now_liked else HTTPClient.METHOD_DELETE
	var result := await _send(method, "/analytics/likes/" + destination_id)
	if result.code != OK:
		_set_liked(destination_id, not now_liked)


## Fetches the recommendation order and like state for the logged-in user.
func fetch_recommendations() -> void:
	if not AuthManager.is_logged_in():
		return
	var result := await _send(HTTPClient.METHOD_GET, "/analytics/recommendations")
	if result.code != OK:
		return
	recommended.clear()
	liked.clear()
	for r in result.data.get("recommendations", []):
		recommended.append(r.destinationId)
		if r.liked:
			liked[r.destinationId] = true
	recommendations_changed.emit()


## Administrators only: rows of {destinationId, likes, totalTimeSeconds, sessions, popularity}.
func fetch_report() -> void:
	var result := await _send(HTTPClient.METHOD_GET, "/analytics/report")
	if result.code == OK:
		report_received.emit(result.data.get("destinations", []))
	else:
		report_failed.emit(result.error)


## Sends the queued sessions of the logged-in user, oldest first; stops at the first failure.
func flush() -> void:
	if _sending or not AuthManager.is_logged_in():
		return
	_sending = true
	var user_id := str(AuthManager.current_user.get("id", ""))
	for entry in _load_queue():
		if entry.get("user_id") != user_id:
			continue
		var result := await _send(HTTPClient.METHOD_POST, "/analytics/sessions", entry.body)
		# A 400 would fail forever, so it is dropped like a sent one
		if result.code != OK and result.status != 400:
			break
		var queue := _load_queue()
		queue.erase(entry)
		_save_queue(queue)
	_sending = false


func _on_logged_in() -> void:
	flush()
	fetch_recommendations()


func _set_liked(destination_id: String, value: bool) -> void:
	if value:
		liked[destination_id] = true
	else:
		liked.erase(destination_id)
	like_changed.emit(destination_id, value)


func _current_mode() -> String:
	if _vr_active():
		return "vr"
	var scene := get_tree().current_scene
	var camera := scene.find_child("Cam_pivot", true, false) if scene else null
	if camera and camera.get("first_person"):
		return "first_person"
	return "third_person"


func _vr_active() -> bool:
	var xr := XRServer.primary_interface
	return xr != null and xr.is_initialized()


# --- Network ---------------------------------------------------------------
# Each request gets its own HTTPRequest so it never collides with AuthManager's.

## Returns {code: OK or FAILED, status: HTTP status, data: Dictionary, error: String}.
func _send(method: int, path: String, body: Variant = null, retried := false) -> Dictionary:
	var http := HTTPRequest.new()
	http.process_mode = Node.PROCESS_MODE_ALWAYS
	http.timeout = 10.0
	add_child(http)
	var headers := ["Content-Type: application/json", "Authorization: Bearer " + AuthManager.get_access_token()]
	var err := http.request(AuthManager.BASE_URL + path, headers, method, "" if body == null else JSON.stringify(body))
	var response: Array = [HTTPRequest.RESULT_CANT_CONNECT, 0, [], PackedByteArray()]
	if err == OK:
		response = await http.request_completed
	http.queue_free()

	var status: int = response[1]
	var text: String = response[3].get_string_from_utf8()
	var data: Variant = JSON.parse_string(text) if text != "" else {}
	if not data is Dictionary:
		data = {}
	if response[0] == HTTPRequest.RESULT_SUCCESS and status >= 200 and status < 300:
		return {"code": OK, "status": status, "data": data, "error": ""}
	var error: String = data.get("error", "NETWORK_ERROR")
	if error == "TOKEN_EXPIRED" and not retried:
		var refreshed := [false]
		await _refresh(refreshed)
		if refreshed[0]:
			return await _send(method, path, body, true)
	return {"code": FAILED, "status": status, "data": data, "error": error}


func _refresh(out: Array) -> void:
	var done := [false]
	AuthManager._do_refresh(
		func(_u):
			out[0] = true
			done[0] = true,
		func(): done[0] = true)
	while not done[0]:
		await get_tree().process_frame


func _load_queue() -> Array:
	if not FileAccess.file_exists(QUEUE_PATH):
		return []
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(QUEUE_PATH))
	return data if data is Array else []


func _save_queue(queue: Array) -> void:
	var file := FileAccess.open(QUEUE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(queue))
