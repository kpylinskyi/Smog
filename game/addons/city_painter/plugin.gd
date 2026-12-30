@tool
extends EditorPlugin
## Shows a map painter in the Inspector when a CityBuilder is selected.

## The object that adds the painter to the Inspector.
var _inspector: EditorInspectorPlugin


## Starts the plugin.
func _enter_tree() -> void:
	_inspector = preload("res://addons/city_painter/map_inspector.gd").new()
	_inspector.undo_redo = get_undo_redo()
	add_inspector_plugin(_inspector)


## Stops the plugin, and removes the painter from the Inspector.
func _exit_tree() -> void:
	remove_inspector_plugin(_inspector)
