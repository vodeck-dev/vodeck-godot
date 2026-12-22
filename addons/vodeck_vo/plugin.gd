@tool
extends EditorPlugin

const DOCK_SCRIPT := preload("res://addons/vodeck_vo/vodeck_dock.gd")

var _dock: Control = null


func _enter_tree() -> void:
	_dock = DOCK_SCRIPT.new()
	add_control_to_bottom_panel(_dock, "VODeck")


func _exit_tree() -> void:
	if _dock != null:
		remove_control_from_bottom_panel(_dock)
		_dock.queue_free()
		_dock = null
