@tool
extends EditorPlugin

const CUSTOM_TYPE_NAME := "VODeckPlayer"
const PLAYER_SCRIPT := preload("res://addons/vodeck_vo/vodeck_player.gd")
const DOCK_SCRIPT := preload("res://addons/vodeck_vo/vodeck_dock.gd")

var _dock: Control = null


func _enter_tree() -> void:
	var icon: Texture2D = null
	var editor_interface := get_editor_interface()
	if editor_interface != null:
		var base_control := editor_interface.get_base_control()
		if base_control != null and base_control.has_theme_icon(&"AudioStreamPlayer", &"EditorIcons"):
			icon = base_control.get_theme_icon(&"AudioStreamPlayer", &"EditorIcons")
	add_custom_type(CUSTOM_TYPE_NAME, "Node", PLAYER_SCRIPT, icon)
	_dock = DOCK_SCRIPT.new()
	add_control_to_bottom_panel(_dock, "VODeck")


func _exit_tree() -> void:
	if _dock != null:
		remove_control_from_bottom_panel(_dock)
		_dock.queue_free()
		_dock = null
	remove_custom_type(CUSTOM_TYPE_NAME)
