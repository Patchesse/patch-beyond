# Mission objective model

`client/godot/missions/deep_space_001.json` defines Mission 00 version 2, its
mission ID, title, context, eight required objective IDs, and one optional NAV
objective. Each required objective groups the actual evidence events needed to
complete it. The counter is the size of the unique completed ID set over the
fixed required ID count; intermediate events do not add objectives.

`guided_mission.gd` accepts only evidence for the current event. Repeated
evidence does not count twice, later events cannot jump ahead, optional events
use a separate counter, and a completed mission remains completed. A new Python
session clears that session's evidence; loading a different mission definition
clears prior mission progress and establishes its own denominator.

Exploration events come from the active scene. Scientific command progress
requires a Python-confirmed `request_telemetry` in transit with a scheduled
arrival time. Subsequent arrival, processing, response, and telemetry evidence
must match the same command and session. Tutorial completion and optional
station visits do not change required progress.

The sidebar shows the current objective, required progress, one immediate
action, and optional progress separately. Mission Details provides the full
ordered list and result history. The tutorial has its own nine lesson IDs and
local preferences; it is not a second mission model.

See `client/godot/tests/mission_progress_test.gd` for fixed-total, duplicate,
ordering, rejection, stale-session, optional, reset, and mission-transition
coverage, and `client/godot/tests/guided_mission_test.gd` for the full Python
backed Mission 00 path.
