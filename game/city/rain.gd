class_name Rain
extends GPUParticles3D
## Rain drops around the camera. The drops do not follow the camera when they fall.

## The drops start at this height above the camera, in meters.
const HEIGHT := 11.0
## The center of the rain is this far in front of the camera, in meters.
const FORWARD := 7.0


## The drops use positions in the world, and do not turn with the parent node.
func _ready() -> void:
	top_level = true


## Moves the place where new drops start. It is above the camera and in front of it.
func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or not emitting:
		return
	var forward := -camera.global_basis.z
	forward.y = 0.0
	global_transform = Transform3D(Basis.IDENTITY,
			camera.global_position + forward.normalized() * FORWARD + Vector3.UP * HEIGHT)


## 0 stops the rain. 1 uses all drops.
func set_strength(amount_part: float) -> void:
	emitting = amount_part > 0.03
	amount_ratio = clampf(amount_part, 0.05, 1.0)
