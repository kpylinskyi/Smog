class_name RetroLook
extends CanvasLayer
## Makes the 3D picture look like an old game console: large pixels and fewer colors.
## Put this scene in a level. The layer is under the user interface, so text stays sharp.

## The picture has this number of lines. The first PlayStation had 240.
## A lower value makes the pixels larger.
@export_range(120, 1080, 10) var lines: int = 270:
	set(value):
		lines = value
		_update()
## The number of steps for red, green and blue. The first PlayStation had 32.
@export_range(2, 64) var color_steps: int = 24:
	set(value):
		color_steps = value
		_update()
## Small dots between two colors. They hide the borders of the color steps.
@export_range(0.0, 1.0, 0.05) var dots: float = 0.8:
	set(value):
		dots = value
		_update()
## This key switches the look on and off in the game.
@export var toggle_key: Key = KEY_P

## The rectangle with the shader. It covers the full screen.
@onready var _screen: ColorRect = $Screen


## Updates the look when the window changes its size, and when the layer goes on or off.
func _ready() -> void:
	get_viewport().size_changed.connect(_update)
	visibility_changed.connect(_update)
	_update()


## Gives the 3D view its normal resolution again.
func _exit_tree() -> void:
	_set_scale(1)


## Switches the look on and off with the key.
func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo \
			and event.physical_keycode == toggle_key:
		visible = not visible


## Returns the size of one large pixel, in pixels of the screen.
func get_pixel_size() -> int:
	return maxi(1, roundi(float(get_viewport().get_visible_rect().size.y) / lines))


## Sends the settings to the 3D view and to the shader.
func _update() -> void:
	if not is_node_ready() or not is_inside_tree():
		return
	# Pixels with a whole size all look the same.
	var pixel := get_pixel_size() if visible else 1
	_set_scale(pixel)
	var material := _screen.material as ShaderMaterial
	material.set_shader_parameter(&"pixel_size", pixel)
	material.set_shader_parameter(&"color_steps", color_steps)
	material.set_shader_parameter(&"dots", dots)


## The 3D view calculates only one point for each large pixel. This makes the game faster.
func _set_scale(pixel: int) -> void:
	var viewport := get_viewport()
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_NEAREST if pixel > 1 \
			else Viewport.SCALING_3D_MODE_BILINEAR
	viewport.scaling_3d_scale = 1.0 / pixel
