class_name VODeckPlayer
extends Node
## Voice-over player with automatic Music/Ambience bus ducking and lip-sync signals for Godot 4.

signal line_started(line_id: String)
signal line_finished(line_id: String)
signal mouth_open_changed(amount: float)
signal viseme_changed(shape: String)
signal word_spoken(word_index: int, word: String)
signal interrupt_cue_reached(line_id: String)

@export_dir var vo_root_dir: String = "res://audio/vo/mastered"
@export var auto_index_on_ready: bool = true

@export_group("Audio Buses")
@export var dialogue_bus_name: StringName = &"Dialogue"
@export var music_bus_name: StringName = &"Music"
@export var ambience_bus_name: StringName = &"Ambience"

@export_group("Bus Ducking")
@export_range(0.05, 1.0, 0.01) var music_duck_gain: float = 0.68
@export_range(0.05, 1.0, 0.01) var ambience_duck_gain: float = 0.84
@export_range(0.01, 2.0, 0.01) var fade_in_seconds: float = 0.14
@export_range(0.01, 2.0, 0.01) var release_seconds: float = 0.28
@export_range(30.0, 120.0, 1.0) var duck_update_hz: float = 60.0

var _index: Dictionary = {} # normalized line_id -> res:// path
var _mouth_curves: Dictionary = {} # normalized line_id -> Array[float]
var _viseme_cues: Dictionary = {} # normalized line_id -> Array[Dictionary]
var _word_cues: Dictionary = {} # normalized line_id -> Array[Dictionary]
var _subtitle_texts: Dictionary = {} # normalized line_id -> String
var _interrupt_cues_s: Dictionary = {} # normalized line_id -> float
var _bark_pools: Dictionary = {} # normalized bark_group -> Array[String]
var _bark_bags: Dictionary = {} # normalized bark_group -> Array[String]
var _last_bark_by_group: Dictionary = {} # normalized bark_group -> String
var _active_language: String = ""
var _last_mouth_open: float = -1.0
var _last_viseme: String = "X"
var _last_word_index: int = -1
var _interrupt_emitted: bool = false
var _manifest_fps: int = 30
var _player: AudioStreamPlayer
var _current_line_id: String = ""
var _is_playing_line: bool = false

var _target_ducked: bool = false
var _blend: float = 0.0
var _tick_accumulator: float = 0.0

var _baselines_captured: bool = false
var _music_bus_idx: int = -1
var _music_base_db: float = 0.0
var _ambience_bus_idx: int = -1
var _ambience_base_db: float = 0.0


func _ready() -> void:
	_ensure_player()
	if auto_index_on_ready:
		rebuild_index()


func _ensure_player() -> void:
	if _player != null:
		return
	_player = AudioStreamPlayer.new()
	_player.name = "DialogueStreamPlayer"
	var dialogue_idx := AudioServer.get_bus_index(dialogue_bus_name)
	if dialogue_idx >= 0:
		_player.bus = dialogue_bus_name
	else:
		_player.bus = &"Master"
	_player.finished.connect(_on_audio_finished)
	add_child(_player)


func _clear_index_data() -> void:
	_index.clear()
	_mouth_curves.clear()
	_viseme_cues.clear()
	_word_cues.clear()
	_subtitle_texts.clear()
	_interrupt_cues_s.clear()
	_bark_pools.clear()
	_bark_bags.clear()
	_last_bark_by_group.clear()


## Loads vodeck_manifest[_lang].json when present (with mouth-flap curves, visemes, word timings, and subtitles),
## otherwise scans vo_root_dir recursively and strips .import/.remap suffixes for exported PCK builds.
func rebuild_index() -> void:
	_clear_index_data()
	if vo_root_dir.is_empty():
		return
	if not _active_language.is_empty():
		if _try_load_manifest(vo_root_dir.path_join("vodeck_manifest_%s.json" % _active_language)):
			return
	if _try_load_manifest(vo_root_dir.path_join("vodeck_manifest.json")):
		return
	_scan_dir_recursive(vo_root_dir)


## Switches active localization language (e.g. "ja", "fr", "de") at runtime.
## Returns false if the requested language manifest does not exist (pass "" to reset to default).
func set_language(lang_code: String) -> bool:
	stop_line()
	var normalized := lang_code.strip_edges().to_lower()
	if normalized.is_empty():
		_active_language = ""
		rebuild_index()
		return not _index.is_empty()

	var lang_manifest := vo_root_dir.path_join("vodeck_manifest_%s.json" % normalized)
	if not FileAccess.file_exists(lang_manifest):
		return false

	_active_language = normalized
	_clear_index_data()
	return _try_load_manifest(lang_manifest)


func _try_load_manifest(manifest_path: String) -> bool:
	if not FileAccess.file_exists(manifest_path):
		return false
	var f := FileAccess.open(manifest_path, FileAccess.READ)
	if f == null:
		return false
	var json := JSON.new()
	var err := json.parse(f.get_as_text())
	if err != OK or typeof(json.data) != TYPE_DICTIONARY:
		push_warning("[VODeckPlayer] Failed to parse manifest '%s': %s" % [manifest_path, json.get_error_message()])
		return false
	var parsed: Dictionary = json.data
	var entries: Variant = parsed.get("entries", [])
	if typeof(entries) != TYPE_ARRAY or entries.is_empty():
		return false
	_manifest_fps = int(parsed.get("fps", 30))
	if _manifest_fps <= 0:
		_manifest_fps = 30
	for item in entries:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var lid := str(item.get("line_id", "")).strip_edges().to_lower()
		var rel := str(item.get("rel_path", "")).strip_edges()
		if lid.is_empty() or rel.is_empty():
			continue
		_index[lid] = vo_root_dir.path_join(rel)
		var curve: Variant = item.get("mouth_flap_30hz", [])
		if typeof(curve) == TYPE_ARRAY:
			_mouth_curves[lid] = curve
		var vis: Variant = item.get("visemes", [])
		if typeof(vis) == TYPE_ARRAY:
			_viseme_cues[lid] = vis
		var wrds: Variant = item.get("words", [])
		if typeof(wrds) == TYPE_ARRAY:
			_word_cues[lid] = wrds
		var txt: String = str(item.get("text", "")).strip_edges()
		if not txt.is_empty():
			_subtitle_texts[lid] = txt
		var icue: Variant = item.get("interrupt_cue_ms", null)
		if icue != null and (typeof(icue) == TYPE_INT or typeof(icue) == TYPE_FLOAT):
			_interrupt_cues_s[lid] = maxf(0.0, float(icue) / 1000.0)
		var bgrp: String = str(item.get("bark_group", "")).strip_edges().to_lower()
		if not bgrp.is_empty():
			if not _bark_pools.has(bgrp):
				_bark_pools[bgrp] = []
			_bark_pools[bgrp].append(str(item.get("line_id", "")).strip_edges())
	return not _index.is_empty()


func _scan_dir_recursive(dir_path: String) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return

	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		var full_path := dir_path.path_join(entry)
		if dir.current_is_dir():
			_scan_dir_recursive(full_path)
		else:
			var clean_name := _strip_godot_export_suffixes(entry)
			var ext := clean_name.get_extension().to_lower()
			if ext == "ogg" or ext == "wav":
				var line_id := clean_name.get_basename().strip_edges().to_lower()
				if not line_id.is_empty():
					_index[line_id] = dir_path.path_join(clean_name)

		entry = dir.get_next()
	dir.list_dir_end()


static func _strip_godot_export_suffixes(filename: String) -> String:
	var clean := filename
	if clean.ends_with(".import"):
		clean = clean.substr(0, clean.length() - 7)
	if clean.ends_with(".remap"):
		clean = clean.substr(0, clean.length() - 6)
	return clean


func register_line(line_id: String, resource_path: String) -> void:
	var key := line_id.strip_edges().to_lower()
	if not key.is_empty() and not resource_path.is_empty():
		_index[key] = resource_path


func has_line(line_id: String) -> bool:
	return _index.has(line_id.strip_edges().to_lower())


func get_subtitle_text(line_id: String) -> String:
	return str(_subtitle_texts.get(line_id.strip_edges().to_lower(), ""))


func is_playing() -> bool:
	return _is_playing_line and _player != null and _player.playing


func get_current_line_id() -> String:
	return _current_line_id if _is_playing_line else ""


## Plays a random line from a bark_group without repeating until all lines in the group have played.
func play_bark_pool(bark_group: String) -> bool:
	var key := bark_group.strip_edges().to_lower()
	if key.is_empty() or not _bark_pools.has(key):
		return false
	var pool: Array = _bark_pools[key]
	if pool.is_empty():
		return false
	var bag: Array = _bark_bags.get(key, [])
	if bag.is_empty():
		bag = pool.duplicate()
		bag.shuffle()
		var last_played: String = str(_last_bark_by_group.get(key, ""))
		if bag.size() > 1 and str(bag[bag.size() - 1]) == last_played:
			var tmp: Variant = bag[0]
			bag[0] = bag[bag.size() - 1]
			bag[bag.size() - 1] = tmp
	var chosen: String = str(bag.pop_back())
	_bark_bags[key] = bag
	_last_bark_by_group[key] = chosen
	return play_line(chosen)


func play_line(line_id: String) -> bool:
	_ensure_player()
	var key := line_id.strip_edges().to_lower()
	if key.is_empty() or not _index.has(key):
		push_warning("[VODeckPlayer] No audio clip indexed for line_id: '%s'" % line_id)
		return false

	var res_path: String = _index[key]
	var stream := ResourceLoader.load(res_path) as AudioStream
	if stream == null:
		push_warning("[VODeckPlayer] Failed to load AudioStream at '%s'" % res_path)
		return false

	if _player.playing:
		_player.stop()
	if _is_playing_line:
		var interrupted_id := _current_line_id
		_is_playing_line = false
		_current_line_id = ""
		_reset_lip_sync_state()
		line_finished.emit(interrupted_id)

	_current_line_id = line_id.strip_edges()
	_is_playing_line = true
	_last_mouth_open = -1.0
	_last_viseme = "X"
	_last_word_index = -1
	_interrupt_emitted = false
	_player.stream = stream
	_player.play()

	_begin_duck()
	line_started.emit(_current_line_id)
	return true


func stop_line() -> void:
	if _player != null and _player.playing:
		_player.stop()
	_complete_playback()


func _on_audio_finished() -> void:
	_complete_playback()


func _reset_lip_sync_state() -> void:
	_last_word_index = -1
	_interrupt_emitted = false
	if _last_mouth_open != 0.0:
		_last_mouth_open = 0.0
		mouth_open_changed.emit(0.0)
	if _last_viseme != "X":
		_last_viseme = "X"
		viseme_changed.emit("X")


func _complete_playback() -> void:
	if not _is_playing_line:
		return
	var finished_id := _current_line_id
	_is_playing_line = false
	_current_line_id = ""
	_reset_lip_sync_state()
	_end_duck()
	line_finished.emit(finished_id)


func _begin_duck() -> void:
	if not _target_ducked and _blend <= 0.0001:
		_baselines_captured = false
	_capture_baselines_once()
	_target_ducked = true


func _end_duck() -> void:
	_target_ducked = false


func refresh_baselines() -> void:
	if _target_ducked or _blend > 0.0001:
		return
	_baselines_captured = false
	_capture_baselines_once()


func _capture_baselines_once() -> void:
	if _baselines_captured:
		return

	_music_bus_idx = AudioServer.get_bus_index(music_bus_name)
	if _music_bus_idx >= 0:
		_music_base_db = AudioServer.get_bus_volume_db(_music_bus_idx)

	_ambience_bus_idx = AudioServer.get_bus_index(ambience_bus_name)
	if _ambience_bus_idx >= 0:
		_ambience_base_db = AudioServer.get_bus_volume_db(_ambience_bus_idx)

	_baselines_captured = true


func _process(delta: float) -> void:
	if _is_playing_line and _player != null and _player.playing:
		var active_id := _current_line_id
		var key := active_id.strip_edges().to_lower()
		var pos := maxf(0.0, _player.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency())

		if _mouth_curves.has(key):
			var curve: Array = _mouth_curves[key]
			if not curve.is_empty():
				var idx := clampi(int(pos * float(_manifest_fps)), 0, curve.size() - 1)
				var amount := float(curve[idx])
				if absf(amount - _last_mouth_open) > 0.001:
					_last_mouth_open = amount
					mouth_open_changed.emit(amount)

		if _is_playing_line and _current_line_id == active_id and _viseme_cues.has(key):
			var v_list: Array = _viseme_cues[key]
			var shape := "X"
			for cue in v_list:
				if typeof(cue) == TYPE_DICTIONARY and pos >= float(cue.get("start_s", 0.0)) and pos < float(cue.get("end_s", 0.0)):
					shape = str(cue.get("shape", "X"))
					break
			if shape != _last_viseme:
				_last_viseme = shape
				viseme_changed.emit(shape)

		if _is_playing_line and _current_line_id == active_id and _word_cues.has(key):
			var w_list: Array = _word_cues[key]
			for wi in range(w_list.size()):
				var wc: Variant = w_list[wi]
				if typeof(wc) == TYPE_DICTIONARY and pos >= float(wc.get("start_s", 0.0)) and pos <= float(wc.get("end_s", 0.0)):
					if wi != _last_word_index:
						_last_word_index = wi
						word_spoken.emit(wi, str(wc.get("word", "")))
					break

		if _is_playing_line and _current_line_id == active_id and not _interrupt_emitted and _interrupt_cues_s.has(key):
			if pos >= float(_interrupt_cues_s[key]):
				_interrupt_emitted = true
				interrupt_cue_reached.emit(active_id)

	if not _target_ducked and _blend <= 0.0:
		return

	var step_interval := 1.0 / duck_update_hz if duck_update_hz > 0.0 else delta
	_tick_accumulator += delta
	if _tick_accumulator < step_interval:
		return

	while _tick_accumulator >= step_interval:
		_tick_accumulator -= step_interval
		var target := 1.0 if _target_ducked else 0.0
		var duration := maxf(fade_in_seconds if _target_ducked else release_seconds, 0.01)
		_blend = move_toward(_blend, target, step_interval / duration)

	_apply_duck_blend()


func _apply_duck_blend() -> void:
	var curve := smoothstep(0.0, 1.0, clampf(_blend, 0.0, 1.0))
	var music_gain := lerpf(1.0, music_duck_gain, curve)
	var ambience_gain := lerpf(1.0, ambience_duck_gain, curve)

	if _music_bus_idx >= 0:
		AudioServer.set_bus_volume_db(
			_music_bus_idx,
			_music_base_db + linear_to_db(maxf(music_gain, 0.0001))
		)

	if _ambience_bus_idx >= 0:
		AudioServer.set_bus_volume_db(
			_ambience_bus_idx,
			_ambience_base_db + linear_to_db(maxf(ambience_gain, 0.0001))
		)


func _exit_tree() -> void:
	_target_ducked = false
	_blend = 0.0
	if _baselines_captured:
		_apply_duck_blend()
