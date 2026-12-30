@tool
extends EditorInspectorPlugin
## Puts the painter above the text of the property "map".

var undo_redo: EditorUndoRedoManager


func _can_handle(object: Object) -> bool:
	return object is CityBuilder


func _parse_property(object: Object, _type: Variant.Type, name: String, _hint: PropertyHint,
		_hint_text: String, _usage: int, _wide: bool) -> bool:
	if name == "map":
		var painter := MapPainter.new()
		painter.setup(object, undo_redo)
		add_custom_control(painter)
	# False keeps the text field under the painter.
	return false
