class_name Player
extends CharacterBody3D
## The third-person character. It can walk and run.

## The speed when the player walks, in meters per second.
@export var walk_speed: float = 1.8
## The speed when the player holds the key "run", in meters per second.
@export var run_speed: float = 5.5
## Change of speed, in meters per second, for each second.
@export var acceleration: float = 14.0
## How fast the model turns to its new direction, in radians per second.
@export var turn_speed: float = 10.0
## How far the camera turns for one pixel of mouse movement, in radians.
@export var mouse_sensitivity: float = 0.003

## The visible character. It turns, but the body does not.
@onready var model: Node3D = $Model
## Turns the camera to the left and to the right.
@onready var camera_rig: Node3D = $CameraRig
## Turns the camera up and down, and moves it nearer when a wall is behind the player.
@onready var spring_arm: SpringArm3D = $CameraRig/SpringArm3D


## Prepares the camera, and hides the mouse pointer.
func _ready() -> void:
	# The camera arm must not hit the character itself.
	spring_arm.add_excluded_object(get_rid())
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Turns the camera with the mouse. The key "release_mouse" shows the pointer, and a click
## hides it again.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		camera_rig.rotate_y(-event.relative.x * mouse_sensitivity)
		spring_arm.rotation.x = clampf(
				spring_arm.rotation.x - event.relative.y * mouse_sensitivity, -1.2, 0.5)
	elif event.is_action_pressed("release_mouse"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Moves the player one physics step.
func _physics_process(delta: float) -> void:
	var direction := wanted_direction()
	var speed := run_speed if Input.is_action_pressed("run") else walk_speed

	# Change the horizontal velocity slowly. Gravity controls the vertical part.
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	horizontal = horizontal.move_toward(direction * speed, acceleration * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	if not is_on_floor():
		velocity += get_gravity() * delta

	move_and_slide()

	if direction != Vector3.ZERO:
		# In Godot, "forward" is the negative z axis.
		var angle := atan2(-direction.x, -direction.z)
		model.rotation.y = rotate_toward(model.rotation.y, angle, turn_speed * delta)


## The direction of the keys, relative to the camera.
func wanted_direction() -> Vector3:
	var keys := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	return camera_rig.global_basis * Vector3(keys.x, 0.0, keys.y)
