@tool
class_name CellType
extends Resource
## One kind of cell on the city map. The level designer edits it in the Inspector.

## One letter in the text map.
@export var letter: String = "h"
## The name of the cell type in the map painter.
@export var label: String = "Houses"
## The color of the cell in the map painter.
@export var color: Color = Color.GRAY

@export_group("Buildings")
## The lowest and the highest building, in meters. 0 makes no buildings.
@export var heights: Vector2 = Vector2.ZERO
## A longer side of a lot is divided again.
@export_range(8.0, 40.0) var longest_lot: float = 16.0
## Building scenes from the assets. Their front must look to +Z.
## If the list is not empty, the builder uses them and not the boxes.
@export var buildings: Array[PackedScene] = []
## The ground of this cell. Empty uses the ground of the city builder.
@export var ground: Material

@export_group("Assets")
## A hand-made place, such as a landmark or a police station.
@export var place: PackedScene
## On: the front of the place (+Z) stands at the higher street in the north or in the south.
## Off: the place stands in the center of the cell.
@export var place_at_street: bool = false
## Small things along the pavement, such as trees and lamps.
@export var props: Array[PackedScene] = []
## The distance between two props, in meters.
@export_range(5.0, 40.0) var prop_distance: float = 10.0
## Things in the free space behind the buildings, such as dumpsters and tables.
@export var yard_props: Array[PackedScene] = []
## The builder tries to place this number of yard props in each cell.
@export_range(0, 12) var yard_prop_count: int = 4
