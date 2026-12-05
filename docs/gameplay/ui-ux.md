# Phase B interface and learning flow

## Progressive disclosure

The exploration HUD keeps the current mission title, required progress, active
objective, one next action, and the nearest reachable interaction. Detailed
objective history and scientific state are opened from Mission Details or the
collapsible simulation panel. F1 hides or restores the compact control guide;
the full guide is also available from Help and can be enabled in Settings.

Movement and station prompts appear from the configured Input Map and current
proximity. The player chooses the nearest station with a clear physics ray to
its interaction target. Open stations suppress the world prompt. A panel or
menu disables movement while open, and closing it restores controls when no
other interface remains active.

## Mission progress

The player begins at MCC-01. The briefing exposes **Start Mission** only while
the mission is available and **Resume Mission** while it is active. Connecting
to Python never starts the mission; a repeated start cannot create a second
session. Completion remains 8/8 until the user chooses an explicit reset.

Mission 00, `mission_00_establishing_contact` version 2, has eight fixed required
objective IDs. Progress is the number of uniquely completed required IDs over
that fixed total. The NAV schematic is an optional objective with its own
counter. Tutorial lessons, station visits, repeated input, and optional work do
not change the required mission counter. The completed state remains `8/8`
until the user confirms a reset or a different mission definition is loaded.

The eight objectives cover starting Mission 00 from MCC, locating
COM, opening COM and checking the modeled link, sending a Python-accepted
telemetry request, processing its outbound events, receiving and inspecting
the response, interpreting the delivered status, and reviewing the result in
MCC. Events within one objective do not inflate the objective count. Rejected
commands and stale-session responses provide no completion evidence.

## Workstations

| Station | Essential view | Expandable detail |
|---|---|---|
| COM | Fictional probe identity, live command/link state, one-way and round-trip delay, command input, latest relevant response | Command syntax/reference and transmission history |
| NAV | Clearly labeled training schematic and currently supported reference data | Schematic controls and provenance; unsupported trajectory/orbital data are not shown |
| TLM | Delivered spacecraft status, measurement, unit, reception context, and provenance | Historical packets and earlier measurements |
| ENG | Modeled operational condition and diagnostics actually returned by Python | Available command results and model limits |
| MCC | Current mission objective, required progress, latest result, and next action | Mission details and objective history |

The reusable spacecraft graphic is a fictional training probe. Communication
state changes only when the Python API reports the corresponding command state.
The navigation view is an educational schematic and does not imply a measured
trajectory. Unknown, disconnected, or unsupported values remain unknown or are
identified as unavailable; Godot does not substitute fabricated science.

## Operations Notebook

J opens a local, searchable notebook with Commands, Mission Instructions,
Tutorial, Stations, and Scientific Concepts categories. Entries can be saved,
opened, filtered, updated without duplicates, and removed. `ConfigFile`
persists the notebook locally. It does not alter Python session state or the
scientific clock. The command reference searches metadata from the supported
Python registry; the player still types the command into COM manually.

## Visual system and layout

The Godot Theme applies the semantic palette from the design specification:
cyan for guidance, green for nominal/success, violet for command controls,
amber for attention, red for errors, and gray/off-white for secondary/primary
text. Status includes text as well as color. Workstation content uses separate
monitor frames for operational state, visual data, and controls. History and
long explanations are collapsed until requested. The tutorial panel has a
responsive maximum width and is included in the multi-size viewport checks.

## Optional interactive tutorial

First launch offers **Start Tutorial** and **Skip Tutorial**. The nine short,
repeatable lessons respond to actual evidence: movement, sprint, crouch, jump,
opening and crossing a door, opening and closing COM, a Python-accepted
`request_telemetry`, confirmed Pause/Resume/Next Event operations, and opening
TLM to inspect the returned packet and provenance. Tutorial progress is stored
in a local preferences file separately from the scientific session and mission
counter. F1/Help and Main Menu expose help and individual lesson replay.

Replaying a lesson does not reset an active scientific session. Before the
command lesson sends a real request into the current session, it explains the
effect and asks the player to continue. The Python service remains authoritative
for the accepted command, event order, response, and packet.

## Scientific clock and gameplay pause

Scientific Pause and Resume call the Python API and affect virtual time only.
The Godot SceneTree continues running so Patchesse can move and inspect stations
while the clock is paused. The game menu blocks player controls but does not
pause the scientific simulation. Next Event processes one pending backend
event and preserves the engine's pause semantics.

## Verification scope

Automated tests cover controls, focus recovery, progress invariants, a complete
Python-backed Mission 00 round trip, and viewport bounds at five window sizes.
The visual test writes screenshots under `docs/verification/screenshots/`;
the visual matrix records the capture outcome. Physical keyboard/mouse use,
screen-reader support, complete keyboard-only review, and full localization
review remain manual checks in the [gameplay checklist](../verification/manual-gameplay-checklist.md).
