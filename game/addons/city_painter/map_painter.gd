@tool
class_name MapPainter
extends VBoxContainer
## A small map. Select a brush, and paint the cells with the mouse.

## The letter for water. It is the first brush, and it fills new rows and columns.
const WATER := "~"
## The letters without a cell type. Each has a name and a color.
const SPECIAL := {
	CityBuilder.WATER: ["Water", Color(0.2, 0.4, 0.55)],
	CityBuilder.BEACH: ["Beach", Color(0.75, 0.65, 0.45)],
	CityBuilder.BRIDGE_EAST: ["Bridge west-east", Color(0.3, 0.5, 0.6)],
	CityBuilder.BRIDGE_SOUTH: ["Bridge north-south", Color(0.3, 0.5, 0.6)],
}
## The size of one cell in the painter, in pixels.
const CELL_SIZE := 34.0

## The city that this painter changes.
var _builder: CityBuilder
## The undo history of the editor.
var _undo_redo: EditorUndoRedoManager
## The letter that the mouse paints.
var _brush: String = WATER
## The text of the map before the current stroke.
var _old_map: String
## The area with the colored cells.
var _canvas := Control.new()
## If this box is on, the city is built again after each stroke.
var _build_at_once := CheckBox.new()


## Prepares the painter for one city. Call it one time, before you show the painter.
func setup(builder: CityBuilder, undo_redo: EditorUndoRedoManager) -> void:
	_builder = builder
	_builder.load_cell_types()
	_undo_redo = undo_redo
	_add_palette()
	_canvas.draw.connect(_draw_map)
	_canvas.gui_input.connect(_on_input)
	add_child(_canvas)
	_add_tools()
	_resize()


## Adds one brush for each special letter and for each cell type.
func _add_palette() -> void:
	var palette := HFlowContainer.new()
	var group := ButtonGroup.new()
	add_child(palette)
	for letter: String in SPECIAL:
		_add_brush(palette, group, letter, SPECIAL[letter][0], SPECIAL[letter][1])
	for type in _builder.cell_types:
		if type != null:
			_add_brush(palette, group, type.letter, type.label, type.color)


## Adds one button to the palette. Only one button in [param group] can be on.
func _add_brush(palette: Control, group: ButtonGroup, letter: String, label: String,
		color: Color) -> void:
	var button := Button.new()
	button.text = "%s  %s" % [letter, label]
	button.toggle_mode = true
	button.button_group = group
	button.button_pressed = letter == _brush
	button.add_theme_color_override("font_color", color.lightened(0.4))
	button.pressed.connect(func() -> void: _brush = letter)
	palette.add_child(button)


## Adds the buttons that change the size of the map, and the box for the automatic build.
func _add_tools() -> void:
	var tools := HFlowContainer.new()
	add_child(tools)
	var changes := {"+ Row": Vector2i(0, 1), "- Row": Vector2i(0, -1),
			"+ Column": Vector2i(1, 0), "- Column": Vector2i(-1, 0)}
	for text: String in changes:
		var button := Button.new()
		button.text = text
		button.pressed.connect(_change_size.bind(changes[text]))
		tools.add_child(button)
	_build_at_once.text = "Build after each stroke"
	tools.add_child(_build_at_once)


## Gives the rows of the map, from north to south.
func _rows() -> PackedStringArray:
	return _builder.map.split("\n", false)


## Changes the size of the canvas to the size of the map, and draws it again.
func _resize() -> void:
	var rows := _rows()
	var longest := 0
	for row in rows:
		longest = maxi(longest, row.length())
	_canvas.custom_minimum_size = Vector2(longest, rows.size()) * CELL_SIZE
	_canvas.queue_redraw()


## Draws each cell with its color and its letter. A letter without a type is black.
func _draw_map() -> void:
	var font := get_theme_default_font()
	var rows := _rows()
	for z in rows.size():
		for x in rows[z].length():
			var letter := rows[z][x]
			var type := _builder.find_type(letter)
			var color := Color.BLACK
			if SPECIAL.has(letter):
				color = SPECIAL[letter][1]
			elif type != null:
				color = type.color
			var area := Rect2(Vector2(x, z) * CELL_SIZE, Vector2.ONE * (CELL_SIZE - 2.0))
			_canvas.draw_rect(area, color)
			_canvas.draw_string(font, area.position + Vector2(0.0, 22.0), letter,
					HORIZONTAL_ALIGNMENT_CENTER, area.size.x, 16, Color.WHITE)


## Paints while the left mouse button is down. When the button goes up, the stroke is complete.
func _on_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed:
			_old_map = _builder.map
			_paint(button.position)
		else:
			_finish(_old_map)
	var motion := event as InputEventMouseMotion
	if motion != null and motion.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_paint(motion.position)


## Writes the letter of the brush into the cell at [param place], in pixels of the canvas.
func _paint(place: Vector2) -> void:
	var cell := Vector2i((place / CELL_SIZE).floor())
	var rows := _rows()
	if cell.y < 0 or cell.y >= rows.size() or cell.x < 0 or cell.x >= rows[cell.y].length():
		return
	var row := rows[cell.y]
	rows[cell.y] = row.substr(0, cell.x) + _brush + row.substr(cell.x + 1)
	_builder.map = "\n".join(rows)
	_canvas.queue_redraw()


## Adds or removes one row or one column. X changes the columns and Y changes the rows. New
## cells are water.
func _change_size(change: Vector2i) -> void:
	var old_map := _builder.map
	var rows := _rows()
	if rows.size() + change.y < 1 or rows[0].length() + change.x < 1:
		return
	if change.y > 0:
		rows.append(WATER.repeat(rows[0].length()))
	elif change.y < 0:
		rows.remove_at(rows.size() - 1)
	for z in rows.size():
		if change.x > 0:
			rows[z] += WATER
		elif change.x < 0:
			rows[z] = rows[z].left(-1)
	_builder.map = "\n".join(rows)
	_finish(old_map)


## Saves one stroke in the undo history. Command+Z then restores the old map.
func _finish(old_map: String) -> void:
	_resize()
	if old_map == _builder.map:
		return
	_undo_redo.create_action("Paint the city map")
	_undo_redo.add_do_property(_builder, &"map", _builder.map)
	_undo_redo.add_undo_property(_builder, &"map", old_map)
	_undo_redo.commit_action()
	if _build_at_once.button_pressed:
		_builder.build()
