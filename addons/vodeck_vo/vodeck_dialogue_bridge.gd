class_name VODeckDialogueBridge
extends Node
## Connects VODeckPlayer to Godot Dialogue Manager and Dialogic 2 signals.

# Preloaded to avoid class_name load-order errors before the editor's initial script scan.
const _VODeckPlayer = preload("res://addons/vodeck_vo/vodeck_player.gd")

@export var vodeck_player: _VODeckPlayer
@export var auto_connect_dialogue_manager: bool = true
@export var auto_connect_dialogic: bool = true
@export var stop_on_unvoiced_line: bool = true

var _dialogue_manager: Object = null
var _dialogic: Object = null


func _ready() -> void:
	if vodeck_player == null and get_parent() != null:
		vodeck_player = get_parent() as _VODeckPlayer
	if vodeck_player == null and get_parent() != null:
		for child in get_parent().get_children():
			if child is _VODeckPlayer:
				vodeck_player = child
				break

	if auto_connect_dialogue_manager:
		var dm: Object = get_node_or_null("/root/DialogueManager")
		if dm != null:
			_dialogue_manager = dm
			if dm.has_signal("got_dialogue") and not dm.is_connected("got_dialogue", _on_dialogue_manager_line):
				dm.connect("got_dialogue", _on_dialogue_manager_line)
			if dm.has_signal("dialogue_ended") and not dm.is_connected("dialogue_ended", _on_dialogue_ended):
				dm.connect("dialogue_ended", _on_dialogue_ended)

	if auto_connect_dialogic:
		var dlg: Object = get_node_or_null("/root/Dialogic")
		if dlg != null:
			_dialogic = dlg
			if dlg.has_signal("signal_event") and not dlg.is_connected("signal_event", _on_dialogic_signal):
				dlg.connect("signal_event", _on_dialogic_signal)
			if dlg.has_signal("timeline_ended") and not dlg.is_connected("timeline_ended", _on_dialogue_ended):
				dlg.connect("timeline_ended", _on_dialogue_ended)


func _exit_tree() -> void:
	if is_instance_valid(_dialogue_manager):
		if _dialogue_manager.is_connected("got_dialogue", _on_dialogue_manager_line):
			_dialogue_manager.disconnect("got_dialogue", _on_dialogue_manager_line)
		if _dialogue_manager.is_connected("dialogue_ended", _on_dialogue_ended):
			_dialogue_manager.disconnect("dialogue_ended", _on_dialogue_ended)
	_dialogue_manager = null

	if is_instance_valid(_dialogic):
		if _dialogic.is_connected("signal_event", _on_dialogic_signal):
			_dialogic.disconnect("signal_event", _on_dialogic_signal)
		if _dialogic.is_connected("timeline_ended", _on_dialogue_ended):
			_dialogic.disconnect("timeline_ended", _on_dialogue_ended)
	_dialogic = null


func _on_dialogue_manager_line(line: Variant) -> void:
	if vodeck_player == null or line == null:
		return
	var candidates: Array[String] = []
	if typeof(line) == TYPE_OBJECT or typeof(line) == TYPE_DICTIONARY:
		var raw_tags: Variant = line.get("tags")
		if typeof(raw_tags) == TYPE_ARRAY or typeof(raw_tags) == TYPE_PACKED_STRING_ARRAY:
			for tag in raw_tags:
				var s := str(tag).strip_edges()
				if s.to_lower().begins_with("id:") or s.to_lower().begins_with("id="):
					var val := s.substr(3).strip_edges()
					if not val.is_empty():
						candidates.append(val)
				elif not s.is_empty():
					candidates.append(s)
		for prop in ["static_id", "translation_key", "id"]:
			var raw_val: Variant = line.get(prop)
			if raw_val != null:
				var pval := str(raw_val).strip_edges()
				if not pval.is_empty():
					candidates.append(pval)
	for cand in candidates:
		if vodeck_player.has_line(cand):
			vodeck_player.play_line(cand)
			return
	if stop_on_unvoiced_line and vodeck_player.is_playing():
		vodeck_player.stop_line()


func _on_dialogue_ended(_resource: Variant = null) -> void:
	if vodeck_player != null:
		vodeck_player.stop_line()


func _on_dialogic_signal(argument: Variant) -> void:
	if vodeck_player == null or argument == null:
		return
	var s := str(argument).strip_edges()
	if s.to_lower().begins_with("vo:"):
		var lid := s.substr(3).strip_edges()
		if not lid.is_empty():
			vodeck_player.play_line(lid)
	elif s.to_lower().begins_with("bark:"):
		var bg := s.substr(5).strip_edges()
		if not bg.is_empty():
			vodeck_player.play_bark_pool(bg)
	elif not s.is_empty() and vodeck_player.has_line(s):
		vodeck_player.play_line(s)
