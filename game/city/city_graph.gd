@tool
class_name CityGraph
extends Node3D
## A graph for agents: child GraphPoint nodes and the links between them.
## The pavement uses one CityGraph. Roads can use a second one later.

## PAVEMENT is a graph for people. ROAD is a graph for cars.
enum Kind { PAVEMENT, ROAD }

## The color of correct edges and points.
const COLOR_GOOD := Color(0.1, 0.8, 0.4)
## The color of edges that go through a building.
const COLOR_BLOCKED := Color(1.0, 0.15, 0.1)
## The color of points without a route to the main group.
const COLOR_LONELY := Color(1.0, 0.6, 0.0)
## Two points that are nearer than this are an error, in meters.
const MIN_POINT_DISTANCE := 0.5
## The height of the test rays above the points, in meters.
const RAY_HEIGHT := 1.0

## The agents that use this graph.
@export var kind: Kind = Kind.PAVEMENT
## Free width that an agent needs, in meters.
@export_range(0.2, 3.0, 0.1) var agent_width: float = 0.8
## Longer edges are reported. Distant agents then stay near the pavement.
@export_range(5.0, 100.0, 1.0) var max_edge_length: float = 45.0
## Physics layers that block an edge. Value 2 is layer 2, "buildings".
@export_flags_3d_physics var obstacle_mask: int = 2
## Shows the points and the edges as lines.
@export var draw_lines: bool = true:
	set(value):
		draw_lines = value
		_drawn_state = 0

## The edges that go through a building. find_problems() fills this list.
var blocked_edges: Array[Vector2i] = []
## The indexes of points without a route to the main group. find_problems() fills this list.
var lonely_points: PackedInt32Array = []

## Shows the lines of the graph. It is not saved with the scene.
var _lines: MeshInstance3D
## The state of the graph when the lines were drawn. 0 draws them again.
var _drawn_state: int = 0


## Prepares the mesh for the lines. You can see the lines through buildings.
func _ready() -> void:
	_lines = MeshInstance3D.new()
	_lines.mesh = ImmediateMesh.new()
	_lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.no_depth_test = true
	_lines.material_override = material
	add_child(_lines, false, INTERNAL_MODE_FRONT)


## Keeps the lines correct while you move points in the editor.
func _process(_delta: float) -> void:
	# Draw again only when a point or a link changed.
	var state := _state_hash()
	if state != _drawn_state:
		_drawn_state = state
		_draw_graph()


## Gives all points of the graph. The position in this list is the index of a point.
func get_points() -> Array[GraphPoint]:
	var result: Array[GraphPoint] = []
	for child in get_children():
		if child is GraphPoint:
			result.append(child)
	return result


## Each edge appears one time, as two indexes into get_points().
func get_edges() -> Array[Vector2i]:
	var points := get_points()
	var index_of := {}
	for i in points.size():
		index_of[points[i]] = i
	var found := {}
	for i in points.size():
		for other in points[i].links:
			# A deleted point can stay in the list. Ignore it.
			if not is_instance_valid(other) or not index_of.has(other):
				continue
			var j: int = index_of[other]
			if i != j:
				found[Vector2i(mini(i, j), maxi(i, j))] = true
	var result: Array[Vector2i] = []
	result.assign(found.keys())
	return result


## For each point, the indexes of its neighbors.
func get_neighbors() -> Array[PackedInt32Array]:
	var result: Array[PackedInt32Array] = []
	result.resize(get_points().size())
	for edge in get_edges():
		result[edge.x].append(edge.y)
		result[edge.y].append(edge.x)
	return result


## Quantization: from a position in the world to a node of the graph.
func nearest_point(world_position: Vector3) -> int:
	var points := get_points()
	var best := -1
	var best_distance := INF
	for i in points.size():
		var distance := points[i].global_position.distance_squared_to(world_position)
		if distance < best_distance:
			best = i
			best_distance = distance
	return best


## Localization: from a node of the graph to a position in the world.
func point_position(index: int) -> Vector3:
	return get_points()[index].global_position


## Connected components. A correct graph has one component.
func find_components() -> Array[PackedInt32Array]:
	var neighbors := get_neighbors()
	var visited := {}
	var components: Array[PackedInt32Array] = []
	for start in neighbors.size():
		if visited.has(start):
			continue
		var component := PackedInt32Array([start])
		visited[start] = true
		var next := 0
		while next < component.size():
			for neighbor in neighbors[component[next]]:
				if not visited.has(neighbor):
					visited[neighbor] = true
					component.append(neighbor)
			next += 1
		components.append(component)
	return components


## Validity: an agent with a width must be able to walk along the edge.
## Three parallel rays test the center, the left side and the right side.
func is_edge_blocked(from: Vector3, to: Vector3) -> bool:
	var along := to - from
	if along.length() < 0.01:
		return false
	var side := along.cross(Vector3.UP).normalized() * agent_width * 0.5
	var space := get_world_3d().direct_space_state
	for offset: Vector3 in [Vector3.ZERO, side, -side]:
		var start := from + offset + Vector3.UP * RAY_HEIGHT
		var query := PhysicsRayQueryParameters3D.create(start, start + along, obstacle_mask)
		query.hit_back_faces = true
		if not space.intersect_ray(query).is_empty():
			return true
	return false


## Examines the full graph. The result is empty when the graph is correct.
func find_problems() -> PackedStringArray:
	var problems: PackedStringArray = []
	var points := get_points()
	blocked_edges.clear()
	lonely_points.clear()

	if points.is_empty():
		problems.append("The graph has no points.")
		return problems

	for edge in get_edges():
		var a := points[edge.x]
		var b := points[edge.y]
		var label := "%s - %s" % [a.name, b.name]
		if is_edge_blocked(a.global_position, b.global_position):
			blocked_edges.append(edge)
			problems.append("Edge %s goes through a building." % label)
		var length := a.global_position.distance_to(b.global_position)
		if length > max_edge_length:
			problems.append("Edge %s is too long: %.1f m." % [label, length])

	for i in points.size():
		for j in range(i + 1, points.size()):
			var gap := points[i].global_position.distance_to(points[j].global_position)
			if gap < MIN_POINT_DISTANCE:
				problems.append("Points %s and %s are at the same place."
						% [points[i].name, points[j].name])

	var components := find_components()
	if components.size() > 1:
		components.sort_custom(
				func(a: PackedInt32Array, b: PackedInt32Array) -> bool: return a.size() > b.size())
		for c in range(1, components.size()):
			for index in components[c]:
				lonely_points.append(index)
				problems.append("Point %s has no route to the main group." % points[index].name)

	_drawn_state = 0
	return problems


## Gives one number for the full graph. The number changes when a point or a link changes.
func _state_hash() -> int:
	var parts := [draw_lines, blocked_edges, lonely_points, get_edges()]
	for point in get_points():
		parts.append(point.position)
	return hash(parts)


## Draws each edge as a line, and each point as a short vertical line.
func _draw_graph() -> void:
	var mesh: ImmediateMesh = _lines.mesh
	mesh.clear_surfaces()
	var edges := get_edges()
	var points := get_points()
	if not draw_lines or points.is_empty():
		return
	mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for edge in edges:
		mesh.surface_set_color(COLOR_BLOCKED if edge in blocked_edges else COLOR_GOOD)
		mesh.surface_add_vertex(points[edge.x].position + Vector3.UP * 0.2)
		mesh.surface_add_vertex(points[edge.y].position + Vector3.UP * 0.2)
	for i in points.size():
		mesh.surface_set_color(COLOR_LONELY if i in lonely_points else COLOR_GOOD)
		mesh.surface_add_vertex(points[i].position)
		mesh.surface_add_vertex(points[i].position + Vector3.UP * 1.5)
	mesh.surface_end()
