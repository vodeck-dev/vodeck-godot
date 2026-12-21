@tool
extends VBoxContainer
## MIT License — VODeck Godot 4 Editor Live Bridge Dock

var _url_edit: LineEdit
var _line_edit: LineEdit
var _status_label: Label
var _http: HTTPRequest


func _ready() -> void:
	name = "VODeck Bridge"
	var row := HBoxContainer.new()
	add_child(row)

	_url_edit = LineEdit.new()
	_url_edit.text = "http://127.0.0.1:17835"
	_url_edit.placeholder_text = "VODeck Localhost URL"
	_url_edit.custom_minimum_size.x = 180.0
	row.add_child(_url_edit)

	_line_edit = LineEdit.new()
	_line_edit.placeholder_text = "line_id (e.g. tav_01)"
	_line_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_line_edit)

	var inspect_btn := Button.new()
	inspect_btn.text = "Check QA"
	inspect_btn.pressed.connect(_on_check_qa)
	row.add_child(inspect_btn)

	var focus_btn := Button.new()
	focus_btn.text = "Open in VODeck"
	focus_btn.pressed.connect(_on_focus_in_vodeck)
	row.add_child(focus_btn)

	_status_label = Label.new()
	_status_label.text = "Ready — jump from any Godot dialogue ID straight to VODeck's waveform dock."
	add_child(_status_label)

	_http = HTTPRequest.new()
	add_child(_http)
	_http.request_completed.connect(_on_http_completed)


func focus_line_in_vodeck(line_id: String, auto_play: bool = true) -> void:
	var lid := line_id.strip_edges()
	if lid.is_empty():
		return
	var base := _url_edit.text.strip_edges().trim_suffix("/")
	var payload := JSON.stringify({"line_id": lid, "play": auto_play})
	_http.cancel_request()
	_http.request(base + "/api/bridge/focus-line", ["Content-Type: application/json"], HTTPClient.METHOD_POST, payload)


func _on_focus_in_vodeck() -> void:
	focus_line_in_vodeck(_line_edit.text, true)


func _on_check_qa() -> void:
	var lid := _line_edit.text.strip_edges()
	if lid.is_empty():
		return
	var base := _url_edit.text.strip_edges().trim_suffix("/")
	_http.cancel_request()
	_http.request(base + "/api/bridge/line/" + lid.uri_encode())


func _on_http_completed(_result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if response_code >= 200 and response_code < 300:
		_status_label.text = "VODeck [" + str(response_code) + "]: " + body.get_string_from_utf8()
	else:
		_status_label.text = "VODeck bridge offline or line not found (HTTP " + str(response_code) + ")."
