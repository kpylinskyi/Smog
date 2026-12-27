extends Node
## Checks the C++ library, then measures three ways to do the same work.

## The number of steps in each time test.
const STEPS := 1_000_000

## The number of checks that failed. It is also the exit code of the test.
var failures := 0
## The last value that the signal [signal SmogProbe.probe_finished] sent.
var signal_result := -1


## Runs all checks and prints the number of failures. Without a window, it also closes Godot.
func _ready() -> void:
	var cpp := SmogProbe.new()
	var gd := ProbeGd.new()
	add_child(cpp)
	add_child(gd)

	check("add", cpp.add(2, 3) == 5)
	check("same algorithm", cpp.mix_steps(1, 5000) == gd.mix_steps(1, 5000))

	check("59 m has a body", cpp.needs_body(Vector3(0, 0, 0), Vector3(0, 0, 59)))
	check("61 m has no body", not cpp.needs_body(Vector3(0, 0, 0), Vector3(0, 0, 61)))
	cpp.set_body_distance(100.0)
	check("99 m has a body", cpp.needs_body(Vector3(0, 0, 0), Vector3(0, 0, 99)))
	check("101 m has no body", not cpp.needs_body(Vector3(0, 0, 0), Vector3(0, 0, 101)))

	check_signal(cpp)
	check_variant(cpp)
	check_lifetime(cpp)
	measure(cpp, gd)

	print("Failures: ", failures)
	if DisplayServer.get_name() == "headless":
		get_tree().quit(failures)


## Prints PASS or FAIL with [param label]. If [param passed] is false, adds 1 to [member failures].
func check(label: String, passed: bool) -> void:
	print("PASS  " if passed else "FAIL  ", label)
	if not passed:
		failures += 1


## Checks that [method SmogProbe.run] sends its signal with the correct result.
func check_signal(cpp: SmogProbe) -> void:
	cpp.probe_finished.connect(func(result: int) -> void: signal_result = result)
	cpp.step_count = 10
	cpp.run()
	check("signal", signal_result == cpp.mix_steps(1, 10))


## Checks that C++ reads the type and the content of a Variant.
func check_variant(cpp: SmogProbe) -> void:
	check("Variant int", cpp.describe(60) == "int: 60")
	check("Variant String", cpp.describe("smog") == "String: smog")
	check("Variant object", cpp.describe(cpp.make_card("Ala")) == "AgentCard: Ala")


## Checks that a card exists only while a variable holds a reference to it.
func check_lifetime(cpp: SmogProbe) -> void:
	var before := AgentCard.get_live_count()
	var first := cpp.make_card("Ala")
	var second := first
	check("two variables, one object", AgentCard.get_live_count() == before + 1)
	first = null
	check("one variable keeps it", second.agent_name == "Ala")
	second = null
	check("no variable, no object", AgentCard.get_live_count() == before)


## Measures the time of three methods: a GDScript loop, many C++ calls, and one C++ call.
func measure(cpp: SmogProbe, gd: ProbeGd) -> void:
	var start := Time.get_ticks_usec()
	gd.mix_steps(1, STEPS)
	var gdscript_us := Time.get_ticks_usec() - start

	start = Time.get_ticks_usec()
	var value := 1
	for i in STEPS:
		value = cpp.mix_steps(value, 1)
	var small_calls_us := Time.get_ticks_usec() - start

	start = Time.get_ticks_usec()
	cpp.mix_steps(1, STEPS)
	var one_call_us := Time.get_ticks_usec() - start

	print("GDScript loop:          %.2f ms" % (gdscript_us / 1000.0))
	print("C++, 1 million calls:   %.2f ms" % (small_calls_us / 1000.0))
	print("C++, one call:          %.2f ms" % (one_call_us / 1000.0))
