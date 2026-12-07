extends SceneTree

const WORLD = preload("res://scenes/world/mission_control.tscn")
const VALIDATOR = preload("res://scripts/mission_definition_validator.gd")

var _failed := false


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var mission := WORLD.instantiate() as Node2D
	root.add_child(mission)
	await process_frame
	var definition: Dictionary = mission.training.guide.definition
	var errors := VALIDATOR.validate(definition, mission, [], true, false)
	_expect(errors.is_empty(), "Valid mission definition was rejected: %s" % "; ".join(errors))

	var missing_action := definition.duplicate(true)
	missing_action["required_objectives"][0]["actions"]["mission_start"] = ""
	errors = VALIDATOR.validate(missing_action, mission, [], true, false)
	_expect(_contains_error(errors, "no actionable instruction"), "Validator did not reject a missing action")

	var wrong_destination := definition.duplicate(true)
	wrong_destination["required_objectives"][0]["station_by_event"]["mission_start"] = "COM-01"
	errors = VALIDATOR.validate(wrong_destination, mission, [], true, false)
	_expect(_contains_error(errors, "wrong destination"), "Validator did not reject an action paired with the wrong station")

	var unsupported_operation := definition.duplicate(true)
	unsupported_operation["required_objectives"][0]["operation_ids_by_event"]["mission_start"] = "mcc.skip_mission"
	errors = VALIDATOR.validate(unsupported_operation, mission, [], true, false)
	_expect(_contains_error(errors, "unsupported action"), "Validator did not reject an unsupported operation ID")

	var missing_python_command := definition.duplicate(true)
	missing_python_command["required_objectives"][3]["commands"]["command"] = "request_missing_test_packet"
	errors = VALIDATOR.validate(missing_python_command, mission, [], true, false)
	_expect(_contains_error(errors, "missing from Python"), "Validator did not reject a command absent from Python's registry")

	if _failed:
		quit(1)
	else:
		print("PASS: mission guidance validates destinations, actions, supported operations, routes, and Python command registry")
		quit(0)


func _contains_error(errors: PackedStringArray, fragment: String) -> bool:
	for error in errors:
		if error.contains(fragment):
			return true
	return false


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error(message)
