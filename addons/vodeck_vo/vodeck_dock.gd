@tool
extends VBoxContainer
## Editor bottom panel for checking line QA status and jumping to a line in a running VODeck desktop instance.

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
	_line_edit.text_submitted.connect(_on_line_submitted)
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
	_status_label.text = "Enter a line ID to check QA status or focus it in VODeck."
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_status_label)

	_http = HTTPRequest.new()
	add_child(_http)
	_http.request_completed.connect(_on_http_completed)


func _validated_base_url() -> String:
	var base := _url_edit.text.strip_edges().trim_suffix("/")
	if not (base.begins_with("http://") or base.begins_with("https://")):
		_status_label.text = "URL must start with http:// or https://."
		return ""
	return base


func focus_line_in_vodeck(line_id: String, auto_play: bool = true) -> void:
	var lid := line_id.strip_edges()
	if lid.is_empty():
		return
	var base := _validated_base_url()
	if base.is_empty():
		return
	var payload := JSON.stringify({"line_id": lid, "play": auto_play})
	_http.cancel_request()
	var err := _http.request(base + "/api/bridge/focus-line", ["Content-Type: application/json"], HTTPClient.METHOD_POST, payload)
	if err != OK:
		_status_label.text = "Failed to start request (error %d)." % err


func _on_line_submitted(_text: String) -> void:
	_on_focus_in_vodeck()


func _on_focus_in_vodeck() -> void:
	focus_line_in_vodeck(_line_edit.text, true)


func _on_check_qa() -> void:
	var lid := _line_edit.text.strip_edges()
	if lid.is_empty():
		return
	var base := _validated_base_url()
	if base.is_empty():
		return
	_http.cancel_request()
	var err := _http.request(base + "/api/bridge/line/" + lid.uri_encode())
	if err != OK:
		_status_label.text = "Failed to start request (error %d)." % err


func _on_http_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response_code == 0:
		_status_label.text = "Could not reach VODeck at %s (is VODeck running?)." % _url_edit.text.strip_edges()
		return
	if response_code == 404:
		_status_label.text = "Line not found in active VODeck project."
		return
	if response_code < 200 or response_code >= 300:
		_status_label.text = "VODeck returned HTTP %d." % response_code
		return

	var text := body.get_string_from_utf8()
	var json := JSON.new()
	if json.parse(text) == OK and typeof(json.data) == TYPE_DICTIONARY:
		var d: Dictionary = json.data
		var parts: Array[String] = []
		for key in ["line_id", "speaker", "status", "qa_status", "active_take", "ok"]:
			if d.has(key) and str(d[key]) != "":
				parts.append("%s=%s" % [key, str(d[key])])
		if not parts.is_empty():
			_status_label.text = "VODeck: " + ", ".join(parts)
			return
	_status_label.text = "VODeck [%d]: %s" % [response_code, text]
