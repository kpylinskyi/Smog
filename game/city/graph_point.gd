@tool
class_name GraphPoint
extends Marker3D
## One node of a CityGraph. The parent of this node must be a CityGraph.

## Connected points. The graph uses each link in the two directions,
## so one of the two points stores it.
@export var links: Array[GraphPoint] = []
