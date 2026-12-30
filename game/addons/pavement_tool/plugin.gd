@tool
extends EditorPlugin
## Adds four buttons to the 3D editor for CityGraph nodes.

## The row of buttons above the 3D view.
var toolbar: HBoxContainer
## When this button is on, each click in the 3D view adds a point.
var add_button: Button
## The graph that the buttons change.
var graph: CityGraph


## Starts the plugin, and adds the buttons to the menu of the 3D view.
func _enter_tree() -> void:
	toolbar = HBoxContainer.new()
	toolbar.hide()
	add_button = _add_button("Add points", Callable())
	add_button.toggle_mode = true
	_add_button("Connect", _change_links.bind(true))
	_add_button("Disconnect", _change_links.bind(false))
	_add_button("Check graph", check_graph)
	add_control_to_container(CONTAINER_SPATIAL_EDITOR_MENU, toolbar)


## Stops the plugin, and removes the buttons.
func _exit_tree() -> void:
	remove_control_from_container(CONTAINER_SPATIAL_EDITOR_MENU, toolbar)
	toolbar.queue_free()


## Godot asks if this plugin works with the selected object.
func _handles(object: Object) -> bool:
	return _graph_of(object) != null


## Godot gives the selected object. The plugin keeps its graph.
func _edit(object: Object) -> void:
	var found := _graph_of(object)
	if found != null:
		graph = found


## Shows the buttons only when a graph or one of its points is selected.
func _make_visible(visible: bool) -> void:
	toolbar.visible = visible
	if not visible:
		add_button.button_pressed = false


## Receives the mouse clicks in the 3D view. The result tells Godot if the plugin used the
## click.
func _forward_3d_gui_input(camera: Camera3D, event: InputEvent) -> int:
	var click := event as InputEventMouseButton
	if not add_button.button_pressed or not is_instance_valid(graph) or click == null:
		return AFTER_GUI_INPUT_PASS
	if click.button_index != MOUSE_BUTTON_LEFT or not click.pressed:
		return AFTER_GUI_INPUT_PASS

	# The new point is where the mouse ray crosses the height of the graph.
	var plane := Plane(Vector3.UP, graph.global_position.y)
	var hit: Variant = plane.intersects_ray(
			camera.project_ray_origin(click.position),
			camera.project_ray_normal(click.position))
	if hit != null:
		add_point(hit)
	return AFTER_GUI_INPUT_STOP


## Adds a point. If one point is selected, it connects the two points.
func add_point(world_position: Vector3) -> GraphPoint:
	var selected := selected_points()
	var point := GraphPoint.new()
	point.name = "P1"
	point.position = graph.to_local(world_position)
	if selected.size() == 1:
		point.links = [selected[0]]

	var undo := get_undo_redo()
	undo.create_action("Add graph point")
	undo.add_do_method(graph, "add_child", point, true)
	undo.add_do_property(point, "owner", EditorInterface.get_edited_scene_root())
	undo.add_do_reference(point)
	undo.add_undo_method(graph, "remove_child", point)
	undo.commit_action()

	var selection := EditorInterface.get_selection()
	selection.clear()
	selection.add_node(point)
	return point


## Looks for problems in the graph. The details go to the Output panel, and a short message
## appears in the editor.
func check_graph() -> void:
	if not is_instance_valid(graph):
		return
	var problems := graph.find_problems()
	for problem in problems:
		push_warning(problem)
	var toaster := EditorInterface.get_editor_toaster()
	if problems.is_empty():
		toaster.push_toast("The graph is correct: %d points, %d edges."
				% [graph.get_points().size(), graph.get_edges().size()])
	else:
		toaster.push_toast("The graph has %d problems. Read the Output panel."
				% problems.size(), EditorToaster.SEVERITY_WARNING)


## Gives the selected points of the current graph, in the order of the selection.
func selected_points() -> Array[GraphPoint]:
	var result: Array[GraphPoint] = []
	for node in EditorInterface.get_selection().get_selected_nodes():
		if node is GraphPoint and node.get_parent() == graph:
			result.append(node)
	return result


## Connects or disconnects the selected points, in the order of the selection. Command+Z
## restores the old links.
func _change_links(connect_them: bool) -> void:
	var selected := selected_points()
	if selected.size() < 2:
		return
	var undo := get_undo_redo()
	undo.create_action("Connect points" if connect_them else "Disconnect points")
	for i in range(1, selected.size()):
		var a := selected[i - 1]
		var b := selected[i]
		_record_links(undo, a, b, connect_them)
		_record_links(undo, b, a, false)
	undo.commit_action()


## Records a new link list for [param from] in the undo history. The list contains [param to]
## only if [param linked] is true.
func _record_links(
		undo: EditorUndoRedoManager, from: GraphPoint, to: GraphPoint, linked: bool) -> void:
	var new_links: Array[GraphPoint] = from.links.duplicate()
	new_links.erase(to)
	if linked:
		new_links.append(to)
	undo.add_do_property(from, "links", new_links)
	undo.add_undo_property(from, "links", from.links.duplicate())


## Adds one button to the toolbar. An empty [param action] makes a button without a function.
func _add_button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.flat = true
	if action.is_valid():
		button.pressed.connect(action)
	toolbar.add_child(button)
	return button


## Gives the graph of a selected object: the graph itself, or the parent of a point. Other
## objects give null.
func _graph_of(object: Object) -> CityGraph:
	if object is CityGraph:
		return object
	if object is GraphPoint:
		return object.get_parent() as CityGraph
	# When you select more than one node, Godot sends a MultiNodeEdit object.
	if object != null and object.is_class("MultiNodeEdit"):
		for node in EditorInterface.get_selection().get_selected_nodes():
			if node is GraphPoint:
				return node.get_parent() as CityGraph
	return null
