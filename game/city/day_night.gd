@tool
class_name DayNight
extends DirectionalLight3D
## Moves the sun, and changes the sky, the fog and the windows with the time of the day.
## It also makes rain, wet streets and wind.
## Put this script on the first directional light of the scene.

## The game time moves in steps of this size, in hours. Small steps look smoother, but Godot
## must calculate the reflections of the sky again after each step.
const STEP := 0.02
## These materials have windows that can have light.
const WINDOW_MATERIALS: Array[String] = [
	"res://assets/brick_town/materials/building.tres",
	"res://assets/towers/materials/brick.tres",
	"res://assets/towers/materials/deco.tres",
	"res://assets/towers/materials/glass.tres",
	"res://assets/towers/materials/concrete.tres",
	"res://assets/towers/materials/ground_floor.tres",
	"res://assets/emergency/materials/police_wall.tres",
	"res://assets/emergency/materials/hospital_wall.tres",
	"res://assets/emergency/materials/fire_wall.tres",
]
## These materials show the light of the street lamps on the ground.
const STREET_MATERIALS: Array[String] = [
	"res://assets/brick_town/materials/streets.tres",
	"res://assets/brick_town/materials/streets_park.tres",
]
## The material of the glass of the street lamps. It shines at night.
const LAMP_MATERIAL := "res://city/lamp.tres"
## These materials become wet in the rain. The materials in the other lists also do.
const WET_MATERIALS: Array[String] = [
	"res://assets/brick_town/materials/store.tres",
	"res://assets/brick_town/materials/trim.tres",
	"res://assets/towers/materials/brick_pier.tres",
	"res://assets/towers/materials/stone.tres",
	"res://assets/towers/materials/roof.tres",
	"res://assets/towers/materials/dark.tres",
	"res://assets/emergency/materials/apron.tres",
	"res://city/sand.tres",
	"res://city/water.tres",
]
## These materials move in the wind. Add the material of each new tree or bush here.
const TREE_MATERIALS: Array[String] = [
	"res://city/props/tree01.tres",
]
## The scene with the falling drops.
const RAIN_DROPS := preload("res://city/rain.tscn")

## The time of the day. 6 is the sunrise and 18 is the sunset.
@export_range(0.0, 24.0, 0.05) var hour: float = 14.0:
	set(value):
		hour = fposmod(value, 24.0)
		if is_node_ready():
			_update()
## The length of a game day, in real minutes. 0 stops the time.
@export_range(0.0, 60.0) var minutes_per_day: float = 12.0
## The sky, the fog and the other light of the scene. This script changes it.
@export var environment: Environment

@export_group("Rain")
## 0 is dry weather and 1 is heavy rain. In the game, the weather changes slowly.
@export_range(0.0, 1.0, 0.01) var rain: float = 0.0:
	set(value):
		rain = clampf(value, 0.0, 1.0)
		if is_node_ready() and Engine.is_editor_hint():
			_rain_now = rain
			_wet_now = rain
			_update()
## The time from dry weather to full rain, in seconds.
@export_range(1.0, 120.0) var rain_start_time: float = 12.0
## The time that wet streets need to become dry, in seconds.
@export_range(1.0, 300.0) var dry_time: float = 60.0
## The fog in dry weather.
@export var dry_fog_density: float = 0.001
## The fog in heavy rain. A lower value lets you see farther.
@export var rain_fog_density: float = 0.0045
## The color of the fog in heavy rain.
@export var rain_fog: Color = Color(0.50, 0.53, 0.55)

@export_group("Wind")
## 0 is no wind and 1 is a storm. This is the wind in dry weather.
@export_range(0.0, 1.0, 0.01) var wind: float = 0.4:
	set(value):
		wind = clampf(value, 0.0, 1.0)
		if is_node_ready():
			_update_wind()
## The wind in heavy rain.
@export_range(0.0, 1.0, 0.01) var rain_wind: float = 0.85:
	set(value):
		rain_wind = clampf(value, 0.0, 1.0)
		if is_node_ready():
			_update_wind()

@export_group("Colors")
## The color of the sun during the day.
@export var day_color: Color = Color(1.0, 0.97, 0.92)
## The color of the sun near the horizon.
@export var evening_color: Color = Color(1.0, 0.5, 0.22)
## The color of the moon.
@export var moon_color: Color = Color(0.66, 0.76, 1.0)
## The color of the fog during the day.
@export var day_fog: Color = Color(0.72, 0.71, 0.67)
## The color of the fog at sunrise and at sunset.
@export var evening_fog: Color = Color(0.72, 0.45, 0.32)
## The color of the fog at night.
@export var night_fog: Color = Color(0.16, 0.15, 0.17)

## The game time since the last step, in hours.
var _wait: float = 0.0
## The rain and the water on the streets at this moment.
var _rain_now: float = 0.0
## The water on the streets at this moment, from 0 to 1.
var _wet_now: float = 0.0
## The rain (X) and the water (Y) that the materials show now.
var _shown_rain := Vector2.ZERO
## The falling drops. They exist only in the game, and not in the editor.
var _drops: GPUParticles3D


## Starts with the weather and the time from the Inspector.
func _ready() -> void:
	_rain_now = rain
	_wet_now = rain
	if not Engine.is_editor_hint():
		_drops = RAIN_DROPS.instantiate()
		add_child(_drops)
	_update()


## Moves the weather and the time. In the editor, the time does not move.
func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_change_rain(delta)
	if minutes_per_day <= 0.0:
		return
	_wait += delta * 24.0 / (minutes_per_day * 60.0)
	if _wait >= STEP:
		hour += _wait
		_wait = 0.0


## Moves the weather slowly to the value of "rain". The streets need more time to dry.
func _change_rain(delta: float) -> void:
	_rain_now = move_toward(_rain_now, rain, delta / rain_start_time)
	var is_wetter := _rain_now > _wet_now
	_wet_now = move_toward(_wet_now, _rain_now, delta / (rain_start_time if is_wetter else dry_time))
	var now := Vector2(_rain_now, _wet_now)
	# Small steps are enough, because each step calculates the sky again.
	if now.distance_to(_shown_rain) > 0.02 or (now != _shown_rain and _rain_now == rain
			and _wet_now == _rain_now):
		_update()


## Returns true if the sun is under the horizon.
func is_night() -> bool:
	return hour < 6.0 or hour > 18.0


## Gives the part of the windows with light, from 0 to 1. Most people sleep after midnight.
func get_window_light() -> float:
	if hour > 12.0:
		return smoothstep(16.8, 19.5, hour) * lerpf(1.0, 0.45, smoothstep(21.5, 24.0, hour))
	return lerpf(0.45, 0.25, smoothstep(0.0, 3.0, hour)) * (1.0 - smoothstep(5.5, 7.2, hour)) \
			+ 0.35 * smoothstep(4.5, 5.8, hour) * (1.0 - smoothstep(6.0, 7.5, hour))


## Calculates the light, the sky, the fog and all materials for the current time and weather.
func _update() -> void:
	# 1. The sun moves from east (+X) to west (-X). At noon, it is in the south (+Z).
	var turn := (hour - 6.0) / 24.0 * TAU
	var to_sun := Vector3(cos(turn), sin(turn) * 0.9, 0.5).normalized()
	var height := to_sun.y
	var night := 1.0 - smoothstep(-0.16, 0.10, height)
	var evening := smoothstep(-0.22, 0.02, height) * (1.0 - smoothstep(0.08, 0.42, height))
	# 2. One light is the sun and the moon. It is off when it changes its place.
	if height > -0.02:
		_set_light(to_sun, day_color.lerp(evening_color, evening),
				smoothstep(-0.02, 0.2, height) * lerpf(1.0, 0.25, _rain_now))
	else:
		_set_light(Vector3(-to_sun.x, -to_sun.y, to_sun.z), moon_color,
				smoothstep(0.02, 0.3, -height) * lerpf(0.4, 0.15, _rain_now))
	# 3. The sky, the fog and the other light.
	if environment != null:
		var fog := day_fog.lerp(evening_fog, evening * 0.8)
		fog = fog.lerp(rain_fog, _rain_now * 0.9).lerp(night_fog, night)
		environment.fog_density = lerpf(dry_fog_density, rain_fog_density, _rain_now)
		environment.fog_light_color = fog
		environment.ambient_light_color = Color(0.75, 0.8, 0.9).lerp(Color(0.34, 0.4, 0.56), night)
		environment.tonemap_exposure = lerpf(lerpf(0.9, 1.1, _rain_now), lerpf(1.3, 1.6, _rain_now),
				night)
		var sky := environment.sky.sky_material as ShaderMaterial if environment.sky != null else null
		if sky != null:
			sky.set_shader_parameter(&"night", night)
			sky.set_shader_parameter(&"evening", evening)
			sky.set_shader_parameter(&"rain", _rain_now)
	# 4. The street lamps.
	var lamps := 1.0 - smoothstep(0.0, 0.12, height)
	for path in STREET_MATERIALS:
		var material := load(path) as ShaderMaterial
		if material != null:
			material.set_shader_parameter(&"lamps", lamps)
	var lamp := load(LAMP_MATERIAL) as StandardMaterial3D
	if lamp != null:
		lamp.emission_energy_multiplier = lamps * 5.0
	# 5. The water on the ground, on the walls and in the air.
	for path: String in WINDOW_MATERIALS + STREET_MATERIALS + WET_MATERIALS:
		var material := load(path) as ShaderMaterial
		if material != null:
			material.set_shader_parameter(&"wet", _wet_now)
	if _drops != null:
		_drops.set_strength(_rain_now)
	_shown_rain = Vector2(_rain_now, _wet_now)
	_update_wind()
	# 6. The windows. People also turn on the light when it is dark outside.
	var window_light := maxf(get_window_light(), _rain_now * 0.3)
	for path in WINDOW_MATERIALS:
		var material := load(path) as ShaderMaterial
		if material != null:
			material.set_shader_parameter(&"night", window_light)


## Trees move more when it rains.
func _update_wind() -> void:
	for path in TREE_MATERIALS:
		var material := load(path) as ShaderMaterial
		if material != null:
			material.set_shader_parameter(&"wind", lerpf(wind, maxf(wind, rain_wind), _rain_now))
			material.set_shader_parameter(&"wet", _wet_now)


## Turns the light. [param from] is the direction to the sun or to the moon.
func _set_light(from: Vector3, color: Color, energy: float) -> void:
	basis = Basis.looking_at(-from)
	light_color = color
	light_energy = energy
