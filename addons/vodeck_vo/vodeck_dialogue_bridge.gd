class_name VODeckDialogueBridge
extends Node
## Drop-in zero-boilerplate bridge connecting VODeckPlayer to Nathan Hoad's Godot Dialogue Manager
## (`DialogueManager.got_dialogue`) and/or Dialogic 2 (`Dialogic.signal_event`).

const _VODeckPlayer = preload("res://addons/vodeck_vo/vodeck_player.gd")

@export var vodeck_player: _VODeckPlayer
@export var auto_connect_dialogue_manager: bool = true
@export var auto_connect_dialogic: bool = true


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
		if dm == null and Engine.has_singleton("DialogueManager"):
			dm = Engine.get_singleton("DialogueManager")
		if dm != null:
			if dm.has_signal("got_dialogue"):
				dm.connect("got_dialogue", _on_dialogue_manager_line)
			if dm.has_signal("dialogue_ended"):
				dm.connect("dialogue_ended", _on_dialogue_ended)

	if auto_connect_dialogic:
		var dlg: Object = get_node_or_null("/root/Dialogic")
		if dlg == null and Engine.has_singleton("Dialogic"):
			dlg = Engine.get_singleton("Dialogic")
		if dlg != null:
			if dlg.has_signal("signal_event"):
				dlg.connect("signal_event", _on_dialogic_signal)
			if dlg.has_signal("timeline_ended"):
				dlg.connect("timeline_ended", _on_dialogue_ended)


func _on_dialogue_manager_line(line: Variant) -> void:
	if vodeck_player == null or line == null:
		return
	var candidates: Array[String] = []
	if typeof(line) == TYPE_OBJECT or typeof(line) == TYPE_DICTIONARY:
		if "tags" in line and line.tags != null:
			for tag in line.tags:
				var s := str(tag).strip_edges()
				if s.to_lower().begins_with("id:") or s.to_lower().begins_with("id="):
					var val := s.substr(3).strip_edges()
					if not val.is_empty():
						candidates.append(val)
				elif not s.is_empty():
					candidates.append(s)
		for prop in ["static_id", "translation_key", "id"]:
			if prop in line:
				var pval := str(line.get(prop)).strip_edges()
				if not pval.is_empty():
					candidates.append(pval)
	for cand in candidates:
		if vodeck_player.has_line(cand):
			vodeck_player.play_line(cand)
			return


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
