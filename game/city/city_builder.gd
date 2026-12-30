@tool
class_name CityBuilder
extends Node3D
## Builds a city from a text map. Each letter is one cell. The streets can bend.
##
## The four corners of a cell are junctions. The builder moves each junction, so a cell is
## a shape with four sides and not a square. Two cells use the same junctions, so their
## streets always meet.

## The distance between two junctions before the streets bend, in meters.
const CELL := 54.0
## The height of one floor. The shader has the same value.
const FLOOR := 3.5
## The distance from the center of a street to the buildings: 4 m of road, 3 m of pavement.
const STREET_HALF := 7.0
## The distance from the buildings to the props. They stand near the road.
const PROP_OUT := 2.5
## The distance from the center of a street to the curb, in meters.
const ROAD_HALF := 4.0
## A junction with fewer streets has no crosswalks, lights or signs.
const CROSSWALK_STREETS := 3
## The distance from the corner of the road to the middle of the crosswalk.
const CROSSWALK_SPACE := 2.6
## The distance from the middle of the crosswalk to the traffic light.
const STOP_LINE := 2.2
## The props keep this distance from the ends of a block. They must not hide the lights.
const PROP_END := 6.0
## The free space around a yard prop, in meters.
const YARD_SPACE := 1.6
## A block has this number of parts on each side. The parts make slopes and arches smooth.
const PARTS := 6
## The walls and the beaches go down to this height. The water is higher.
const SEA_FLOOR := -4.0
## The height of the side of a bridge, in meters.
const BRIDGE_THICKNESS := 0.9
## A round corner of a coast road has this number of straight parts.
const ROUND_PARTS := 6
## The sand goes down in the last part of a beach. This is the length of that part.
const BEACH_END := 26.0
## The height of the rails at the water, in meters.
const RAIL_HEIGHT := 1.1
## The builder finds new cell types in this folder.
const CELL_FOLDER := "res://city/cells/"

## This side has no street, and no other street uses its first junction. The shader needs this
## number.
const NO_JUNCTION := -1.0
## This side has no street, but other streets use its first junction. The shader needs this
## number.
const NO_STREET := -2.0

## Letters that have no cell type.
const WATER := "~"
## Water with a sand beach at the streets.
const BEACH := "."
## Water with a bridge from west to east. The bridge is the street in the north of the cell.
const BRIDGE_EAST := "-"
## Water with a bridge from north to south. The bridge is the street in the west of the cell.
const BRIDGE_SOUTH := "|"

## All kinds of cells that the map can use. ~ is water, . is a beach, - and | are bridges.
@export var cell_types: Array[CellType] = []
## The map of the city. Each row of text is one row of cells, from north to south.
@export_multiline var map: String = "hhoh\nhoto\nhopt\n~~~~\nhhoh"
## The height of each street from north to south. You need one value more than rows.
@export var levels: PackedFloat32Array = [9.0, 5.0, 1.0, 0.0, 0.0, 0.0]
## The start value of the random numbers. The same value always makes the same city.
@export var city_seed: int = 1

@export_group("Streets")
## How far a junction can move, in meters. 0 makes square blocks.
@export_range(0.0, 14.0) var bend: float = 10.0
## The length of one bend, in meters. A short bend makes sharp angles.
@export_range(120.0, 600.0) var bend_length: float = 230.0
## Moves each junction a little more, without a pattern.
@export_range(0.0, 4.0) var disorder: float = 2.0

@export_group("Coast")
## The length of the sand from the street to the bottom of the water, in meters.
@export_range(15.0, 45.0) var beach_length: float = 34.0
## The middle of a bridge is higher than its ends, in meters.
@export_range(0.0, 3.0) var bridge_arch: float = 1.5
## The material of the beaches.
@export var sand: Material
## The material of the rails.
@export var rail: Material

@export_group("Look")
## The material of the simple boxes. Cell types without building scenes use it.
@export var facade: ShaderMaterial
## The material of streets, pavements and blocks. A cell type can have a different one.
@export var ground: Material
## Lights and signs at the junctions. All four roads into one junction get the same scene.
## The +Z side of the scene looks to the road. Cars come from its +X side.
@export var junction_props: Array[PackedScene] = []
## The button in the Inspector that builds the city.
@export_tool_button("Build", "Reload") var build_button: Callable = build

## Selects the buildings and their sizes.
var _random := RandomNumberGenerator.new()
## Selects the small things. They do not change the selection of the buildings.
var _details := RandomNumberGenerator.new()
## The areas of the buildings and yard props in the current block.
var _used: Array[PackedVector2Array] = []
## The measured size of each building scene.
var _sizes: Dictionary[PackedScene, AABB] = {}


## The shape of one cell. The corners go around: north-east, north-west, south-west, south-east.
## Side 0 is north, 1 is west, 2 is south, 3 is east. Side n goes from corner n to n + 1.
class Block:
	## The four junctions, in the centers of the streets.
	var outer := PackedVector3Array()
	## The four corners of the land for buildings.
	var inner := PackedVector3Array()
	## The distance from the first junction of each side to its crosswalk. 0 is no crosswalk.
	## NO_STREET is a side without a street. NO_JUNCTION also has no other street there.
	var first_crosswalk: Array[float] = [0.0, 0.0, 0.0, 0.0]
	## The distance from the second junction of each side to its crosswalk. A side without a
	## street has the directions of the other streets here.
	var second_crosswalk: Array[float] = [0.0, 0.0, 0.0, 0.0]

	## The direction of a side, from left to right for a person in the street.
	func along(side: int) -> Vector3:
		var line := outer[(side + 1) % 4] - outer[side]
		return Vector3(line.x, 0.0, line.z).normalized()

	## The direction from the block to the street.
	func outward(side: int) -> Vector3:
		return along(side).cross(Vector3.UP)

	## The turn of a scene that looks to the street with its +Z side.
	func angle(side: int) -> float:
		var out := outward(side)
		return atan2(out.x, out.z)

	## The length of one side of the land, in meters.
	func length(side: int) -> float:
		return _flat(inner[side]).distance_to(_flat(inner[(side + 1) % 4]))

	## The distance from a point to the center of the street at one side.
	func distance(side: int, point: Vector3) -> float:
		return (outer[side] - point).dot(outward(side))

	## The height of the ground at a point.
	func height(point: Vector3) -> float:
		var north := distance(0, point) - STREET_HALF
		var south := distance(2, point) - STREET_HALF
		var part := clampf(north / maxf(north + south, 0.1), 0.0, 1.0)
		return lerpf(outer[0].y, outer[2].y, part)

	## Gives the place of a point along the street at one side: 0 is the first end of the
	## slope, 1 is the second end.
	func get_part(side: int, point: Vector3) -> float:
		var way := along(side)
		var next := (side + 1) % 4
		# The slope starts at different places near the road and near the buildings.
		var out := clampf(distance(side, point) / STREET_HALF, 0.0, 1.0)
		var first := lerpf(STREET_HALF, (inner[side] - outer[side]).dot(way), out)
		var second := (outer[next] - outer[side]).dot(way)
		second -= lerpf(STREET_HALF, (outer[next] - inner[next]).dot(way), out)
		return clampf(((point - outer[side]).dot(way) - first) / (second - first), 0.0, 1.0)

	## Gives the land as a flat shape. Its X and Y are the X and Z of the world.
	func land() -> PackedVector2Array:
		return PackedVector2Array([_flat(inner[0]), _flat(inner[1]), _flat(inner[2]),
				_flat(inner[3])])

	## Gives the middle of the land.
	func center() -> Vector3:
		return (inner[0] + inner[1] + inner[2] + inner[3]) * 0.25

	## Removes the height of a point.
	static func _flat(point: Vector3) -> Vector2:
		return Vector2(point.x, point.z)


## Removes the old city, and builds a new city from the map.
func build() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_random.seed = city_seed
	_details.seed = city_seed
	_sizes.clear()
	load_cell_types()
	var rows := map.split("\n", false)
	var width := 0
	for row in rows:
		width = maxi(width, row.length())
	# The loop also visits the sea around the map, because half of each coast road is there.
	for z in range(-1, rows.size() + 1):
		for x in range(-1, width + 1):
			var type := find_type(_get_letter(x, z))
			var block := _make_block(x, z)
			_used.clear()
			_build_ground(type, block, x, z)
			_add_junction_props(block, x, z)
			if type != null:
				_add_place(type, block)
				_build_block(type, block)
				_add_assets(type, block)
				_add_yard(type, block)


## Adds the cell types from the folder that are not in the list.
func load_cell_types() -> void:
	for file in ResourceLoader.list_directory(CELL_FOLDER):
		if file.ends_with(".tres"):
			var type := load(CELL_FOLDER + file) as CellType
			if type != null and not type in cell_types:
				cell_types.append(type)


## Gives the cell type of a letter, or null if no type has this letter.
func find_type(letter: String) -> CellType:
	for type in cell_types:
		if type != null and type.letter == letter:
			return type
	return null


## Gives the position of a junction. Junction (0, 0) is north-west of the first cell.
func get_junction(x: int, z: int) -> Vector3:
	var place := Vector3((x - 0.5) * CELL, _level(z), (z - 0.5) * CELL)
	var turn := TAU / bend_length
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(Vector3i(x, z, city_seed))
	place.x += bend * sin((z * CELL + city_seed * 37.0) * turn)
	place.z += bend * sin((x * CELL + city_seed * 71.0) * turn + 1.0)
	place.x += dice.randf_range(-disorder, disorder)
	place.z += dice.randf_range(-disorder, disorder)
	return place


## The height of a street. A missing value is 0.
func _level(street: int) -> float:
	return levels[maxi(street, 0)] if street < levels.size() else 0.0


## Gives the letter of a cell. The sea is around the map.
func _get_letter(x: int, z: int) -> String:
	var rows := map.split("\n", false)
	if z < 0 or z >= rows.size() or x < 0 or x >= rows[z].length():
		return WATER
	return rows[z][x]


## Returns true if a cell is not water, a beach or a bridge.
func _is_land(x: int, z: int) -> bool:
	return not _get_letter(x, z) in [WATER, BEACH, BRIDGE_EAST, BRIDGE_SOUTH]


## Returns true if one side of a cell is a bridge: 0 north, 1 west, 2 south, 3 east.
func is_bridge(x: int, z: int, side: int) -> bool:
	if side >= 2:
		return is_bridge(x, z + 1, 0) if side == 2 else is_bridge(x + 1, z, 1)
	return _is_painted_bridge(x, z, side) or _is_joint(x, z, side)


## Returns true if one side of a cell has a street. Each side of a land cell has one.
func has_street(x: int, z: int, side: int) -> bool:
	if side >= 2:
		return has_street(x, z + 1, 0) if side == 2 else has_street(x + 1, z, 1)
	return _is_painted_street(x, z, side) or _is_joint(x, z, side)


## Returns true if a letter of the map makes a bridge here. "side" is 0 or 1.
func _is_painted_bridge(x: int, z: int, side: int) -> bool:
	var other := _get_other(x, z, side)
	if _is_land(x, z) or _is_land(other.x, other.y):
		return false
	return _get_letter(x, z) == (BRIDGE_EAST if side == 0 else BRIDGE_SOUTH)


## Returns true if the letters of the map make a street here. "side" is 0 or 1.
func _is_painted_street(x: int, z: int, side: int) -> bool:
	var other := _get_other(x, z, side)
	return _is_land(x, z) or _is_land(other.x, other.y) or _is_painted_bridge(x, z, side)


## Two bridge cells next to each other also have a bridge between them. Both of its ends must
## be at other streets, so it never ends in the water.
func _is_joint(x: int, z: int, side: int) -> bool:
	var other := _get_other(x, z, side)
	var bridges := [BRIDGE_EAST, BRIDGE_SOUTH]
	if not _get_letter(x, z) in bridges or not _get_letter(other.x, other.y) in bridges:
		return false
	var end := Vector2i(x + 1, z) if side == 0 else Vector2i(x, z + 1)
	return _is_painted_junction(x, z) and _is_painted_junction(end.x, end.y)


## Returns true if the letters of the map make a street at this junction.
func _is_painted_junction(x: int, z: int) -> bool:
	return _is_painted_street(x, z, 0) or _is_painted_street(x, z, 1) \
			or _is_painted_street(x - 1, z, 0) or _is_painted_street(x, z - 1, 1)


## Gives the cell on the other side of a street: in the north for side 0, in the west for 1.
func _get_other(x: int, z: int, side: int) -> Vector2i:
	return Vector2i(x, z - 1) if side == 0 else Vector2i(x - 1, z)


## Returns true if a street uses this junction.
func has_junction(x: int, z: int) -> bool:
	return has_street(x, z, 0) or has_street(x, z, 1) or has_street(x - 1, z, 0) \
			or has_street(x, z - 1, 1)


## Finds the shape of a cell. Each street takes 7 m from the cell.
func _make_block(x: int, z: int) -> Block:
	var block := Block.new()
	block.outer = [get_junction(x + 1, z), get_junction(x, z), get_junction(x, z + 1),
			get_junction(x + 1, z + 1)]
	for corner in 4:
		# The corner of the land is where the edges of two streets cross.
		var before := (corner + 3) % 4
		var a := block.outer[corner] - block.outward(before) * STREET_HALF
		var b := block.outer[corner] - block.outward(corner) * STREET_HALF
		var a_way := block.along(before)
		var b_way := block.along(corner)
		var cross: Variant = Geometry2D.line_intersects_line(Vector2(a.x, a.z),
				Vector2(a_way.x, a_way.z), Vector2(b.x, b.z), Vector2(b_way.x, b_way.z))
		var point: Vector2 = cross if cross != null else Vector2(a.x, a.z)
		block.inner.append(Vector3(point.x, block.outer[corner].y, point.y))
	var junctions := _get_corners(x, z)
	for side in 4:
		var first := junctions[side]
		var second := junctions[(side + 1) % 4]
		if has_street(x, z, side):
			block.first_crosswalk[side] = _get_crosswalk(first, second)
			block.second_crosswalk[side] = _get_crosswalk(second, first)
		else:
			block.first_crosswalk[side] = NO_STREET if has_junction(first.x, first.y) \
					else NO_JUNCTION
			block.second_crosswalk[side] = _get_directions(first, junctions)
	return block


## Gives the four junctions of a cell, in the same order as the corners of a block.
func _get_corners(x: int, z: int) -> Array[Vector2i]:
	return [Vector2i(x + 1, z), Vector2i(x, z), Vector2i(x, z + 1), Vector2i(x + 1, z + 1)]


## Gives the junctions at the other ends of all streets from one junction.
func _get_neighbors(junction: Vector2i) -> Array[Vector2i]:
	var x := junction.x
	var z := junction.y
	var list: Array[Vector2i] = []
	if has_street(x, z, 0):
		list.append(Vector2i(x + 1, z))
	if has_street(x, z, 1):
		list.append(Vector2i(x, z + 1))
	if has_street(x - 1, z, 0):
		list.append(Vector2i(x - 1, z))
	if has_street(x, z - 1, 1):
		list.append(Vector2i(x, z - 1))
	return list


## Gives the directions of the streets that start at a junction and leave the cell. The shader
## needs them for the curb. One number contains two angles: the first is a multiple of 1000.
func _get_directions(junction: Vector2i, corners: Array[Vector2i]) -> float:
	var angles: Array[float] = []
	for neighbor in _get_neighbors(junction):
		if not neighbor in corners:
			var way := _get_way(junction, neighbor)
			angles.append(fposmod(rad_to_deg(atan2(way.z, way.x)), 360.0))
	if angles.is_empty():
		return 0.0
	return roundf(angles[0] * 10.0) * 1000.0 + angles[-1]


## Gives the distance from a junction to the crosswalk on one of its streets, or 0.
func _get_crosswalk(junction: Vector2i, street: Vector2i) -> float:
	var neighbors := _get_neighbors(junction)
	if neighbors.size() < CROSSWALK_STREETS:
		return 0.0
	var way := _get_way(junction, street)
	var corner := 0.0
	for other in neighbors:
		if other != street:
			# Two roads with a small angle between them need a longer junction.
			var angle := way.angle_to(_get_way(junction, other))
			corner = maxf(corner, ROAD_HALF / tan(angle * 0.5))
	return corner + CROSSWALK_SPACE


## Gives the flat direction from one junction to a different junction.
func _get_way(from: Vector2i, to: Vector2i) -> Vector3:
	var line := get_junction(to.x, to.y) - get_junction(from.x, from.y)
	return Vector3(line.x, 0.0, line.z).normalized()


## Makes the ground of a cell from a grid of parts. The parts at the edge are streets. The
## parts in the middle are the land. A cell in the water has only the parts that it needs.
func _build_ground(type: CellType, block: Block, x: int, z: int) -> void:
	var points := _make_points(block, x, z)
	var street := SurfaceTool.new()
	var beach := SurfaceTool.new()
	var rails := SurfaceTool.new()
	for tool: SurfaceTool in [street, beach, rails]:
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for channel in 4:
		street.set_custom_format(channel, SurfaceTool.CUSTOM_RGBA_FLOAT)
	street.set_smooth_group(-1)
	rails.set_smooth_group(-1)
	# People and cars cannot go through these walls. Nobody sees them.
	var barriers := PackedVector3Array()
	var is_beach := _get_letter(x, z) == BEACH
	var has_ground := false
	for row in PARTS + 2:
		for column in PARTS + 2:
			var side := _get_side(row, column)
			var corners: Array[Vector3] = [points[row][column], points[row][column + 1],
					points[row + 1][column + 1], points[row + 1][column]]
			if _has_part(x, z, row, column):
				has_ground = true
				var bridge := side >= 0 and is_bridge(x, z, side)
				if side < 0 and _is_coast_corner(x, z, row, column):
					_add_round_corner(street, rails, barriers, block, corners,
							Vector2i(x, z), Vector2i(row, column))
					if is_beach:
						_add_sand(beach, corners, Vector2i(x, z), Vector2i(row, column))
					continue
				_add_quad(street, block, corners)
				if bridge:
					_add_bridge_part(street, block, corners, side,
							row if side % 2 == 1 else column)
				_add_walls(street, rails, barriers, block, corners, Vector3i(x, z, side),
						Vector2i(row, column), bridge)
			elif is_beach:
				has_ground = true
				_add_sand(beach, corners, Vector2i(x, z), Vector2i(row, column))
	if not has_ground:
		return
	var body := StaticBody3D.new()
	body.name = "Ground"
	body.collision_mask = 0
	_add_node(body)
	var mesh := ArrayMesh.new()
	var material := type.ground if type != null and type.ground != null else ground
	_add_surface(mesh, street, material)
	_add_surface(mesh, beach, sand)
	var faces := mesh.get_faces()
	faces.append_array(barriers)
	_add_surface(mesh, rails, rail)
	var view := MeshInstance3D.new()
	view.name = "Mesh"
	view.mesh = mesh
	_add_node(view, body)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var collision := CollisionShape3D.new()
	collision.name = "Shape"
	collision.shape = shape
	_add_node(collision, body)


## Gives a grid of points for the parts, from north to south and from west to east. The
## streets in the north and in the south are flat. The ground between them is a slope.
func _make_points(block: Block, x: int, z: int) -> Array[PackedVector3Array]:
	var points: Array[PackedVector3Array] = []
	for row in PARTS + 3:
		var line := PackedVector3Array()
		for column in PARTS + 3:
			var down := clampf((row - 1.0) / PARTS, 0.0, 1.0)
			var right := clampf((column - 1.0) / PARTS, 0.0, 1.0)
			var north := block.inner[1].lerp(block.inner[0], right)
			var south := block.inner[2].lerp(block.inner[3], right)
			var point := north.lerp(south, down)
			# The first and the last points are in the centers of the streets.
			var side := _get_side(row, column, PARTS + 2)
			if side >= 0:
				var part: float = [1.0 - right, down, right, 1.0 - down][side]
				var way := block.along(side) * STREET_HALF
				point = (block.outer[side] + way).lerp(block.outer[(side + 1) % 4] - way, part)
			elif row in [0, PARTS + 2] and column in [0, PARTS + 2]:
				point = block.outer[(0 if column > 0 else 1) if row == 0
						else (3 if column > 0 else 2)]
			# A bridge is an arch.
			if row <= 1 and is_bridge(x, z, 0) or row > PARTS and is_bridge(x, z, 2):
				point.y += _get_arch(right)
			elif column <= 1 and is_bridge(x, z, 1) or column > PARTS and is_bridge(x, z, 3):
				point.y += _get_arch(down)
			line.append(point)
		points.append(line)
	return points


## Gives the extra height of a bridge. "part" is 0 at one end and 1 at the other end.
## The bridge has straight parts, so this function also gives points on straight lines.
func _get_arch(part: float) -> float:
	var step := part * PARTS
	var from := sin(floorf(step) / PARTS * PI)
	var to := sin(ceilf(step) / PARTS * PI)
	return lerpf(from, to, step - floorf(step)) * bridge_arch


## Gives the side of the block that a part belongs to. The corners and the land give -1.
func _get_side(row: int, column: int, last: int = PARTS + 1) -> int:
	var is_middle_row := row > 0 and row < last
	var is_middle_column := column > 0 and column < last
	if is_middle_row == is_middle_column:
		return -1
	if is_middle_column:
		return 0 if row == 0 else 2
	return 1 if column == 0 else 3


## Returns true if a part is a street or land. If not, it is water or a beach.
func _has_part(x: int, z: int, row: int, column: int) -> bool:
	if _is_land(x, z):
		return true
	var side := _get_side(row, column)
	if side >= 0:
		return has_street(x, z, side)
	if row in [0, PARTS + 1] and column in [0, PARTS + 1]:
		return has_junction(x + signi(column), z + signi(row))
	return false


## Returns true if a corner of a cell has a junction, but not two streets of this cell.
func _is_coast_corner(x: int, z: int, row: int, column: int) -> bool:
	return not has_street(x, z, 0 if row == 0 else 2) \
			or not has_street(x, z, 1 if column == 0 else 3)


## Adds the pavement around a junction at the water. Its edge is 7 m from the streets, so an
## outer corner is round.
func _add_round_corner(street: SurfaceTool, rails: SurfaceTool, barriers: PackedVector3Array,
		block: Block, corners: Array[Vector3], cell: Vector2i, part: Vector2i) -> void:
	# The number of the junction in "corners": north-west, north-east, south-east, south-west.
	var number := (0 if part.y == 0 else 1) if part.x == 0 else (3 if part.y == 0 else 2)
	var center := corners[number]
	var junction := _get_corners(cell.x, cell.y)[[1, 0, 3, 2][number]]
	var sides: Array[int] = [[0, 3, 2, 1][number], [1, 0, 3, 2][number]]
	var inside := corners[(number + 2) % 4]
	# 1. Find the two ends of the edge. They are on the grid lines or at the next street.
	var ends: Array[Vector3] = []
	for index in 2:
		var on_line := corners[(number + 1 + index * 2) % 4]
		var other := has_street(cell.x, cell.y, sides[index])
		ends.append(inside if other else _get_edge(junction, center, on_line - center))
		if other:
			# The street of this cell starts here. Keep the points in clockwise order.
			var first := on_line if index == 0 else inside
			var second := inside if index == 0 else on_line
			_add_triangle(street, block, [center, first, second])
			if is_bridge(cell.x, cell.y, sides[index]):
				_add_quad(street, block, [second, first, Vector3(first.x, SEA_FLOOR, first.z),
						Vector3(second.x, SEA_FLOOR, second.z)])
	# 2. Go around the junction from one end to the other.
	var angle := (ends[0] - center).signed_angle_to(ends[1] - center, Vector3.UP)
	var last := ends[0]
	for step in ROUND_PARTS:
		var way := (ends[0] - center).rotated(Vector3.UP, angle * (step + 1) / ROUND_PARTS)
		var next := _get_edge(junction, center, way) if step < ROUND_PARTS - 1 else ends[1]
		_add_triangle(street, block, [center, last, next])
		_add_quad(street, block, [next, last, Vector3(last.x, SEA_FLOOR, last.z),
				Vector3(next.x, SEA_FLOOR, next.z)])
		_add_fence(rails, barriers, next, last, cell)
		last = next


## Gives the point where the pavement ends, in one direction from a junction.
func _get_edge(junction: Vector2i, center: Vector3, way: Vector3) -> Vector3:
	var far := STREET_HALF
	for neighbor in _get_neighbors(junction):
		var angle := way.angle_to(_get_way(junction, neighbor))
		if angle < PI * 0.5:
			far = maxf(far, STREET_HALF / maxf(sin(angle), 0.6))
	return center + way.normalized() * far


## Adds a rail if the ground on the other side is low.
func _add_fence(rails: SurfaceTool, barriers: PackedVector3Array, from: Vector3, to: Vector3,
		cell: Vector2i) -> void:
	var middle := (from + to) * 0.5
	if _get_letter(cell.x, cell.y) == BEACH and _get_beach_height(middle, cell) > middle.y - 0.5:
		return
	_add_rail(rails, from, to)
	var up := Vector3.UP * RAIL_HEIGHT
	barriers.append_array([from, to, to + up, from, to + up, from + up])


## Adds walls and rails where a street ends at the water.
func _add_walls(street: SurfaceTool, rails: SurfaceTool, barriers: PackedVector3Array,
		block: Block, corners: Array[Vector3], cell: Vector3i, part: Vector2i,
		bridge: bool) -> void:
	var steps: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, 0),
			Vector2i(0, 1)]
	for side in 4:
		var other := part + steps[side]
		if mini(other.x, other.y) < 0 or maxi(other.x, other.y) > PARTS + 1:
			continue
		var other_side := _get_side(other.x, other.y)
		var is_open := not _has_part(cell.x, cell.y, other.x, other.y)
		var is_bridge_end := other_side >= 0 and is_bridge(cell.x, cell.y, other_side)
		if not is_open and (bridge or not is_bridge_end):
			continue
		var from := corners[[1, 0, 3, 2][side]]
		var to := corners[[0, 3, 2, 1][side]]
		var from_low := Vector3(from.x, SEA_FLOOR, from.z)
		var to_low := Vector3(to.x, SEA_FLOOR, to.z)
		if bridge:
			from_low.y = from.y - BRIDGE_THICKNESS
			to_low.y = to.y - BRIDGE_THICKNESS
		_add_quad(street, block, [from, to, to_low, from_low])
		if is_open:
			_add_fence(rails, barriers, from, to, Vector2i(cell.x, cell.y))


## Adds the lower side of a bridge and its pillars.
func _add_bridge_part(tool: SurfaceTool, block: Block, corners: Array[Vector3], side: int,
		number: int) -> void:
	var down := Vector3.DOWN * BRIDGE_THICKNESS
	_add_quad(tool, block, [corners[3] + down, corners[2] + down, corners[1] + down,
			corners[0] + down])
	if number % 2 == 0:
		return
	var center := (corners[0] + corners[1] + corners[2] + corners[3]) * 0.25
	var long := block.along(side) * 0.6
	var wide := block.outward(side) * 2.2
	var feet: Array[Vector3] = [center - long + wide, center + long + wide,
			center + long - wide, center - long - wide]
	for index in 4:
		var from := feet[index]
		var to := feet[(index + 1) % 4]
		_add_quad(tool, block, [from + down * 0.5, to + down * 0.5,
				Vector3(to.x, SEA_FLOOR, to.z), Vector3(from.x, SEA_FLOOR, from.z)])


## Adds a post and two bars between two points.
func _add_rail(tool: SurfaceTool, from: Vector3, to: Vector3) -> void:
	var up := Vector3.UP
	_add_bar(tool, from + up * RAIL_HEIGHT, to + up * RAIL_HEIGHT, 0.05)
	_add_bar(tool, from + up * RAIL_HEIGHT * 0.5, to + up * RAIL_HEIGHT * 0.5, 0.025)
	var count := maxi(roundi(from.distance_to(to) / 2.0), 1)
	for post in count:
		var foot := from.lerp(to, float(post) / count)
		_add_bar(tool, foot, foot + up * RAIL_HEIGHT, 0.04)


## Adds a thin bar with four sides.
func _add_bar(tool: SurfaceTool, from: Vector3, to: Vector3, radius: float) -> void:
	var way := (to - from).normalized()
	var side := way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized()
	var top := side.cross(way)
	for index in 4:
		var a := side.rotated(way, index * PI * 0.5) * radius + top.rotated(way,
				index * PI * 0.5) * radius
		var b := a.rotated(way, PI * 0.5)
		for point: Vector3 in [from + a, to + a, to + b, from + a, to + b, from + b]:
			tool.add_vertex(point)


## Adds one part of a beach. A wall closes the side to the deep water.
func _add_sand(tool: SurfaceTool, corners: Array[Vector3], cell: Vector2i, part: Vector2i) -> void:
	for index in 4:
		corners[index].y = _get_beach_height(corners[index], cell)
	tool.set_smooth_group(0)
	for index: int in [0, 1, 2, 0, 2, 3]:
		tool.add_vertex(corners[index])
	tool.set_smooth_group(-1)
	var steps: Array[Vector2i] = [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 1),
			Vector2i(1, 0)]
	var is_edge: Array[bool] = [part.x == 0, part.y == 0, part.x == PARTS + 1,
			part.y == PARTS + 1]
	for side in 4:
		var other := cell + steps[side]
		if not is_edge[side] or _get_letter(other.x, other.y) == BEACH:
			continue
		var from := corners[[1, 0, 3, 2][side]]
		var to := corners[[0, 3, 2, 1][side]]
		var from_low := Vector3(from.x, SEA_FLOOR - 0.1, from.z)
		var to_low := Vector3(to.x, SEA_FLOOR - 0.1, to.z)
		for point: Vector3 in [from, to, to_low, from, to_low, from_low]:
			tool.add_vertex(point)


## The sand starts at the height of the nearest street, and goes down into the water. It also
## goes down at the ends of a beach.
func _get_beach_height(point: Vector3, cell: Vector2i) -> float:
	var nearest := INF
	var end := INF
	var height := SEA_FLOOR
	for z in range(cell.y - 1, cell.y + 3):
		for x in range(cell.x - 1, cell.x + 3):
			for side in 2:
				var other := _get_other(x, z, side)
				var is_end := (_get_letter(x, z) == BEACH) != (_get_letter(other.x, other.y) == BEACH)
				var is_street := has_street(x, z, side)
				if is_street and is_bridge(x, z, side) or not is_street and not is_end:
					continue
				var from := get_junction(x, z)
				var to := get_junction(x + 1, z) if side == 0 else get_junction(x, z + 1)
				var flat := Vector3(point.x, from.y, point.z)
				var way := Vector3(to.x - from.x, 0.0, to.z - from.z)
				var part := clampf((flat - from).dot(way) / way.length_squared(), 0.0, 1.0)
				var distance := flat.distance_to(from + way * part)
				if not is_street:
					end = minf(end, distance)
				elif distance < nearest:
					nearest = distance
					height = lerpf(from.y, to.y, part)
	var depth := clampf((nearest - STREET_HALF) / beach_length, 0.0, 1.0)
	height = lerpf(height, SEA_FLOOR, smoothstep(0.0, 1.0, depth))
	# The sand is 3 cm lower than the pavement, so the two surfaces do not mix.
	return lerpf(SEA_FLOOR, height, smoothstep(0.0, BEACH_END, end)) - 0.03


## Adds one material to a mesh.
func _add_surface(mesh: ArrayMesh, tool: SurfaceTool, material: Material) -> void:
	# Many cells have no sand or no rails. Then the tool is empty.
	var points: Variant = tool.commit_to_arrays()[Mesh.ARRAY_VERTEX]
	if points == null or points.is_empty():
		return
	tool.generate_normals()
	tool.index()
	tool.commit(mesh)
	mesh.surface_set_material(mesh.get_surface_count() - 1, material)


## Adds a shape with four points as two triangles.
func _add_quad(tool: SurfaceTool, block: Block, points: Array[Vector3]) -> void:
	_add_triangle(tool, block, [points[0], points[1], points[2]])
	_add_triangle(tool, block, [points[0], points[2], points[3]])


## Adds three points. The shader gets the four junctions and the crosswalks of the cell.
func _add_triangle(tool: SurfaceTool, block: Block, points: Array[Vector3]) -> void:
	var corner := block.outer
	var first := block.first_crosswalk
	var second := block.second_crosswalk
	for point in points:
		tool.set_custom(0, Color(corner[0].x, corner[0].z, corner[1].x, corner[1].z))
		tool.set_custom(1, Color(corner[2].x, corner[2].z, corner[3].x, corner[3].z))
		tool.set_custom(2, Color(first[0], first[1], first[2], first[3]))
		tool.set_custom(3, Color(second[0], second[1], second[2], second[3]))
		tool.add_vertex(point)


## Puts buildings along the four sides of a block. The fronts look to the streets.
func _build_block(type: CellType, block: Block) -> void:
	if type.buildings.is_empty():
		_build_boxes(type, block)
		return
	# The rows in the north and in the south come first. The others use the free space.
	for side: int in [0, 2, 1, 3]:
		_build_row(type, block, side)


## Fills one side of a block from left to right.
func _build_row(type: CellType, block: Block, side: int) -> void:
	var land := block.land()
	var turn := Basis(Vector3.UP, block.angle(side))
	var right := (block.inner[(side + 1) % 4] - block.inner[side]).normalized()
	var along := 0.0
	while along < block.length(side):
		var found := false
		for scene in _mix(type.buildings):
			var box := _get_size(scene)
			# The front of the building is at the edge of the land.
			var place := block.inner[side] + block.along(side) * along
			place += turn * Vector3(-box.position.x, 0.0, -box.end.z)
			var area := _get_area(Transform3D(turn, place), box)
			if not _is_free(area, land):
				continue
			place.y = _get_floor(block, area, block.inner[side] + right * along,
					block.inner[side] + right * (along + box.size.x), box)
			_used.append(area)
			_add_scene(scene, place, block.angle(side))
			along += box.size.x
			found = true
			break
		if not found:
			along += 0.5


## Gives the height of the ground floor. The doors must not go into the slope. The walls
## under the floor must still touch the lowest ground.
func _get_floor(block: Block, area: PackedVector2Array, left: Vector3, right: Vector3,
		box: AABB) -> float:
	var lowest := INF
	for point in area:
		lowest = minf(lowest, block.height(Vector3(point.x, 0.0, point.y)))
	var middle := (left.y + right.y) * 0.5
	return maxf(middle, minf(maxf(left.y, right.y), lowest - box.position.y - 0.1))


## Gives a list with the same scenes in a random order.
func _mix(scenes: Array[PackedScene]) -> Array[PackedScene]:
	var list := scenes.filter(func(scene: PackedScene) -> bool: return scene != null)
	for last in range(list.size() - 1, 0, -1):
		var other := _random.randi_range(0, last)
		var scene: PackedScene = list[last]
		list[last] = list[other]
		list[other] = scene
	return list


## Gives the four corners of a building on the ground. They are 5 cm smaller, because two
## buildings can touch.
func _get_area(place: Transform3D, box: AABB) -> PackedVector2Array:
	var area := PackedVector2Array()
	for corner: Vector3 in [box.position, box.position + Vector3(box.size.x, 0.0, 0.0),
			box.position + Vector3(box.size.x, 0.0, box.size.z),
			box.position + Vector3(0.0, 0.0, box.size.z)]:
		var center := box.get_center()
		var small := corner - Vector3(signf(corner.x - center.x), 0.0,
				signf(corner.z - center.z)) * 0.05
		var point := place * small
		area.append(Vector2(point.x, point.z))
	return area


## Returns true if an area is on the land and touches nothing.
func _is_free(area: PackedVector2Array, land: PackedVector2Array) -> bool:
	for point in area:
		if not Geometry2D.is_point_in_polygon(point, land):
			return false
	for other in _used:
		if not Geometry2D.intersect_polygons(area, other).is_empty():
			return false
	return true


## Fills a block with simple boxes. A cell type without building scenes uses them.
func _build_boxes(type: CellType, block: Block) -> void:
	if type.heights.y <= 0.0:
		return
	var land := block.land()
	var around := Rect2(land[0], Vector2.ZERO)
	for point in land:
		around = around.expand(point)
	for lot in _divide(around.grow(-1.0), type.longest_lot):
		var area := PackedVector2Array([lot.position, Vector2(lot.end.x, lot.position.y), lot.end,
				Vector2(lot.position.x, lot.end.y)])
		var top := _random.randf_range(type.heights.x, type.heights.y)
		if not _is_free(area, land):
			continue
		_used.append(area)
		var center := Vector3(lot.get_center().x, 0.0, lot.get_center().y)
		var bottom := minf(block.outer[0].y, block.outer[2].y) - 1.0
		top = snappedf(block.height(center) + top, FLOOR)
		center.y = (bottom + top) * 0.5
		_add_box("Building", center, Vector3(lot.size.x, top - bottom, lot.size.y))


## Gives the box around all meshes of a building scene. It measures each scene one time.
func _get_size(scene: PackedScene) -> AABB:
	if _sizes.has(scene):
		return _sizes[scene]
	var building: Node3D = scene.instantiate()
	var box := AABB()
	for mesh: MeshInstance3D in building.find_children("*", "MeshInstance3D", true, false):
		var place := mesh.transform
		var parent := mesh.get_parent()
		while parent != building and parent is Node3D:
			place = (parent as Node3D).transform * place
			parent = parent.get_parent()
		var part := place * mesh.get_aabb()
		box = part if box.size == Vector3.ZERO else box.merge(part)
	building.free()
	_sizes[scene] = box
	return box


## Puts the hand-made place in the block. The buildings then use the free space around it.
func _add_place(type: CellType, block: Block) -> void:
	if type.place == null:
		return
	var box := _get_size(type.place)
	var spot := block.center()
	var side := 2
	spot.y = block.height(spot)
	if type.place_at_street:
		# The higher street is better, because then no ground is above the yard.
		side = 0 if block.outer[0].y > block.outer[2].y else 2
		spot = _find_front(block, side, box)
	var turn := Basis(Vector3.UP, block.angle(side))
	_used.append(_get_area(Transform3D(turn, spot), box))
	_add_scene(type.place, spot, block.angle(side))


## Finds a position at a street where the whole place is on the land.
func _find_front(block: Block, side: int, box: AABB) -> Vector3:
	var turn := Basis(Vector3.UP, block.angle(side))
	var middle := (block.inner[side] + block.inner[(side + 1) % 4]) * 0.5
	middle += turn * Vector3(-box.get_center().x, 0.0, -box.end.z)
	for step in 25:
		# Try the middle first. Then go to the left and to the right: 0, -0.5, 0.5, -1, 1...
		var move := ceilf(step * 0.5) * 0.5 * (-1.0 if step % 2 == 1 else 1.0)
		var spot := middle + block.along(side) * move
		if _is_free(_get_area(Transform3D(turn, spot), box), block.land()):
			return spot
	push_warning("A place is too large for its block. Decrease Bend or use another cell.")
	return middle


## Returns true if a point is in front of the hand-made place. Cars must drive out there.
func _is_near_place(point: Vector3) -> bool:
	for area in Geometry2D.offset_polygon(_used[0], PROP_OUT + 1.0):
		if Geometry2D.is_point_in_polygon(Vector2(point.x, point.z), area):
			return true
	return false


## Puts the props along the four pavements.
func _add_assets(type: CellType, block: Block) -> void:
	if type.props.is_empty():
		return
	for side in 4:
		var length := block.length(side) - PROP_END * 2.0
		var steps := maxi(int(length / type.prop_distance), 1)
		for step in steps:
			var along := PROP_END + (step + 0.5) * length / steps
			var spot := block.inner[side] + block.along(side) * along
			spot += block.outward(side) * PROP_OUT
			if type.place != null and _is_near_place(spot):
				continue
			spot.y = lerpf(block.outer[side].y, block.outer[(side + 1) % 4].y,
					block.get_part(side, spot))
			var prop := type.props[_random.randi() % type.props.size()]
			_add_scene(prop, spot, _random.randf() * TAU)


## Puts one light or sign on each side of a block, where the cars stop before a crosswalk.
## Cars drive on the right, so the block is on the right side of the driver.
func _add_junction_props(block: Block, x: int, z: int) -> void:
	if junction_props.is_empty():
		return
	var junctions := _get_corners(x, z)
	for side in 4:
		if block.first_crosswalk[side] <= 0.0:
			continue
		var number := junctions[side].x + junctions[side].y * 2
		var scene := junction_props[number % junction_props.size()]
		var spot := block.outer[side]
		spot += block.along(side) * (block.first_crosswalk[side] + STOP_LINE)
		spot -= block.outward(side) * (STREET_HALF - PROP_OUT)
		var part := block.get_part(side, spot)
		spot.y = lerpf(block.outer[side].y, block.outer[(side + 1) % 4].y, part)
		if is_bridge(x, z, side):
			spot.y += _get_arch(part)
		if scene != null:
			_add_scene(scene, spot, block.angle(side))


## Puts small things on free places inside the block.
func _add_yard(type: CellType, block: Block) -> void:
	if type.yard_props.is_empty():
		return
	var land := block.land()
	var count := 0
	for attempt in type.yard_prop_count * 10:
		if count >= type.yard_prop_count:
			break
		# Select a random point between the four corners.
		var west := block.inner[1].lerp(block.inner[2], _details.randf_range(0.1, 0.9))
		var east := block.inner[0].lerp(block.inner[3], _details.randf_range(0.1, 0.9))
		var spot := west.lerp(east, _details.randf_range(0.1, 0.9))
		var turn := block.angle(_details.randi_range(0, 3))
		var size := Vector3(YARD_SPACE, 0.0, YARD_SPACE)
		var area := _get_area(Transform3D(Basis(Vector3.UP, turn), spot), AABB(-size, size * 2.0))
		var scene := type.yard_props[_details.randi() % type.yard_props.size()]
		if scene == null or not _is_free(area, land):
			continue
		_used.append(area)
		spot.y = block.height(spot)
		_add_scene(scene, spot, turn)
		count += 1


## Adds a scene to the city. "angle" is its turn around the vertical axis, in radians.
func _add_scene(scene: PackedScene, place: Vector3, angle: float) -> void:
	var node: Node3D = scene.instantiate()
	node.position = place
	node.rotation.y = angle
	_add_node(node)


## Adds a node and saves it with the scene.
func _add_node(node: Node, parent: Node = self) -> void:
	parent.add_child(node, true)
	node.owner = owner if owner != null else self


## Cuts a rectangle into two parts until each side is short enough.
func _divide(area: Rect2, longest: float) -> Array[Rect2]:
	if maxf(area.size.x, area.size.y) <= longest:
		return [area]
	var part := _random.randf_range(0.4, 0.6)
	var first := area
	var second := area
	if area.size.x > area.size.y:
		first.size.x = area.size.x * part
		second.size.x -= first.size.x
		second.position.x += first.size.x
	else:
		first.size.y = area.size.y * part
		second.size.y -= first.size.y
		second.position.y += first.size.y
	return _divide(first, longest) + _divide(second, longest)


## Adds a simple building with a collision shape on the layer "buildings".
func _add_box(label: String, place: Vector3, size: Vector3) -> void:
	var box := CSGBox3D.new()
	box.name = label
	box.position = place
	box.size = size
	box.use_collision = true
	box.collision_layer = 2
	box.collision_mask = 0
	box.material = facade
	_add_node(box)
