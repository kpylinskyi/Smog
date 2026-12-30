@tool
extends EditorInspectorPlugin
## Puts the painter above the text of the property "map".

## The undo history of the editor. plugin.gd gives it to this object.
var undo_redo: EditorUndoRedoManager


## Godot asks if this object can change the Inspector of [param object]. Only a CityBuilder
## gets the painter.
func _can_handle(object: Object) -> bool:
	return object is CityBuilder


## Godot calls this function for each property in the Inspector. The painter goes above the
## property "map".
func _parse_property(object: Object, _type: Variant.Type, name: String, _hint: PropertyHint,
		_hint_text: String, _usage: int, _wide: bool) -> bool:
	if name == "map":
		var painter := MapPainter.new()
		painter.setup(object, undo_redo)
		add_custom_control(painter)
	# False keeps the text field under the painter.
	return false
