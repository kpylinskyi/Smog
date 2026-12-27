class_name ProbeGd
extends Node
## The GDScript twin of [SmogProbe]. It uses the same algorithm.
##
## A test compares the results and the speed of the two languages.
## The class is not a part of the game.

## [method run] sends this signal when the calculation is complete.
## [param result] is the last value of the series.
signal probe_finished(result: int)

## The number of steps that [method run] calculates.
@export var step_count: int = 1000

## The radius of the life bubble around the player, in meters.
## An agent has a body only inside this radius.
@export var body_distance: float = 60.0


## Adds [param a] and [param b], and returns the sum.
func add(a: int, b: int) -> int:
	return a + b


## Calculates a series of numbers, and returns the last value.
## [param start] is the first value, and [param steps] is the number of steps.
## Each step needs the result of the previous step.
func mix_steps(start: int, steps: int) -> int:
	var value := start
	for i in steps:
		value = (value * 1103515245 + 12345) & 0x7fffffff
	return value


## Returns true if the distance from [param agent] to [param player] is less than
## [member body_distance]. The agent then needs a body.
func needs_body(agent: Vector3, player: Vector3) -> bool:
	var distance := agent.distance_to(player)
	return distance < body_distance


## Calculates [member step_count] steps, and sends [signal probe_finished].
func run() -> void:
	probe_finished.emit(mix_steps(1, step_count))
