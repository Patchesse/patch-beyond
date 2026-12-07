extends SceneTree

const GUIDE = preload("res://scripts/guided_mission.gd")
const TRAINING = preload("res://scripts/training_director.gd")

var _failed := false


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var guide = GUIDE.new()
	_expect(guide.required_total() == 8, "Mission 00 total must remain eight required objectives")
	_expect(guide.required_objective_ids.size() == guide.required_objective_ids.duplicate().size(), "Required objective identifiers are not unique")
	_expect(guide.optional_total() == 1, "Optional objectives need a separate denominator")
	guide.reset_session("session-a")
	_expect(guide.current_event() == "mission_start", "A new Python session should leave the mission available at the MCC")
	_expect(guide.mission_status == "available" and guide.required_completed() == 0, "Connecting to Python started the mission without MCC confirmation")
	_expect(not guide.start_mission(), "The mission started without a confirmed Python connection")
	guide.connected = true
	_expect(guide.start_mission(), "MCC Start Mission did not begin the active mission")
	_expect(guide.required_completed() == 1 and guide.current_event() == "approach_door", "Starting the mission did not register its first objective exactly once")
	_expect(not guide.record("link_read"), "Out-of-order exploration evidence advanced the mission")
	for event in ["approach_door", "door_open", "com_near", "com_open", "link_read"]:
		_expect(guide.record(event), "Expected exploration evidence was not accepted: %s" % event)
	_expect(guide.required_completed() == 3, "Grouped exploration steps should complete two objectives, not inflate the count")
	_expect(guide.current_event() == "command", "The current action should be the supported telemetry command")
	guide.connected = true
	guide.accept_command({
		"command_type": "request_telemetry",
		"command_id": "rejected-command",
		"status": "rejected",
		"scheduled_arrival_time_s": 1.0,
	})
	_expect(guide.required_completed() == 3 and guide.current_event() == "command", "A rejected request completed a scientific objective")
	guide.accept_command({
		"command_type": "request_telemetry",
		"command_id": "command-a",
		"status": "in_transit",
		"scheduled_arrival_time_s": 1.0,
		"submission_time_s": 0.0,
	})
	_expect(guide.required_completed() == 4, "Python-confirmed command did not complete the command objective")
	_expect(guide.current_event() == "arrival", "Outbound scheduling should lead to the arrival action")
	guide.ingest_state({
		"session_id": "old-session",
		"commands": [{"command_id": "command-a", "command_type": "request_telemetry", "status": "completed", "response_time_s": 2.25}],
	})
	_expect(guide.current_event() == "arrival", "A stale session response advanced a current objective")
	var completed_response := {
		"session_id": "session-a",
		"commands": [{
			"command_id": "command-a", "command_type": "request_telemetry", "status": "completed",
			"scheduled_arrival_time_s": 1.0, "submission_time_s": 0.0, "response_time_s": 2.25,
		}],
	}
	guide.ingest_state(completed_response, false)
	_expect(guide.current_event() == "arrival", "Step 6 advanced while Patchesse was away from COM-01")
	_expect(guide.command_id == "command-a", "An out-of-location response was discarded instead of deferred")
	guide.ingest_state(completed_response, true)
	_expect(guide.current_event() == "telemetry", "Returning to COM-01 did not accept the pending response and advance to TLM-01")
	_expect(guide.current_objective_id == "receive-response" and guide.required_completed() == 5, "Step 6 left its required objective or changed the fixed objective count")
	_expect(guide.record("telemetry") and guide.required_completed() == 6, "Step 6 did not finish only after the TLM-01 telemetry event")
	_expect(not guide.record("processing"), "Processing evidence arrived out of order")
	for event in ["interpret", "review", "complete"]:
		_expect(guide.record(event), "Expected mission evidence was not accepted: %s" % event)
	_expect(guide.required_completed() == 8, "Mission 00 should finish at exactly 8/8")
	_expect(guide.mission_status == "completed", "The completed state was not retained")
	_expect(not guide.record("complete"), "A repeated completion action changed the completed state")
	_expect(guide.required_completed() == 8, "A completed mission exceeded its fixed total")
	_expect(guide.record_optional("navigation_open"), "The optional schematic objective did not record")
	_expect(guide.required_completed() == 8 and guide.optional_completed() == 1, "Optional completion changed the required counter")

	guide.reset_session("session-b")
	_expect(guide.required_completed() == 0 and guide.current_event() == "mission_start", "Session reset did not restore the available Mission 00 state")
	_expect(guide.mission_status == "available", "A reset mission started without user confirmation")
	guide.set_definition({
		"version": 1,
		"id": "mission_01_test",
		"title": "Mission 01 test",
		"required_objectives": [{"id": "mission-01-start", "order": 1, "objective": "Start new mission", "events": ["start"]}],
		"optional_objectives": [],
	})
	_expect(guide.mission_id == "mission_01_test" and guide.required_total() == 1, "A subsequent mission did not receive its own definition and denominator")
	_expect(guide.required_completed() == 0 and guide.mission_status == "not_started", "A subsequent mission inherited completed progress")
	guide.reset_session("session-c")
	_expect(guide.mission_status == "available" and not guide.record("start"), "A new mission advanced before explicit start")
	_expect(guide.start_mission() and guide.required_completed() == 0, "The new mission did not enter its active state")
	_expect(guide.record("start") and guide.required_completed() == 1, "The new mission did not track its independent objective after start")

	var tutorial = TRAINING.new()
	tutorial.tutorial_active = true
	tutorial.tutorial_index = 0
	var temporary_preferences := OS.get_environment("TEMP").path_join("patch-beyond-tutorial-test.cfg")
	OS.set_environment("PATCH_BEYOND_TUTORIAL_PATH", temporary_preferences)
	tutorial._tutorial_complete_lesson()
	_expect(tutorial.tutorial_progress().get("completed") == 1, "Tutorial lesson progress did not advance independently")
	_expect(guide.required_completed() == 1, "Tutorial completion altered the mission objective counter")
	_expect(tutorial.tutorial_progress().get("total") == 12, "Tutorial must have twelve lessons, separately from mission objectives")
	_expect(guide.required_total() == 1, "Tutorial progress changed the current mission denominator")
	tutorial.tutorial_active = true
	tutorial.tutorial_index = 8
	tutorial._tutorial_lesson_complete = false
	tutorial._tutorial_mode = "lesson"
	tutorial._tutorial_command_id = "tutorial-command"
	tutorial._tutorial_response_received = false
	tutorial._tutorial_clock_evidence.clear()
	for event in ["clock_paused", "clock_resumed", "clock_next_event"]:
		tutorial.tutorial_event(event)
	_expect(not tutorial._tutorial_lesson_complete, "Clock lesson ended before the training command response arrived")
	tutorial._tutorial_response_received = true
	tutorial._maybe_complete_tutorial_clock()
	_expect(tutorial._tutorial_lesson_complete, "Clock lesson did not finish after Pause, Resume, Next Event, and the response")
	_expect(guide.required_completed() == 1, "Clock tutorial evidence changed mission objective progress")
	tutorial.free()

	if _failed:
		quit(1)
	else:
		print("PASS: fixed 8/8 mission progress, duplicates, order, rejection, stale sessions, optional tasks, reset, mission transition, tutorial separation")
		quit(0)


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error(message)
