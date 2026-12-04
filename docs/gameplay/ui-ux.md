# UI and interaction behavior — Phase B

## Persistent HUD

The HUD stays visible while exploring. It shows the PATCH Beyond mission
title, local API connection state, spacecraft mission status, virtual time,
scientific running/paused status, time scale, pending event count, next
scheduled event, current command, nearby-station prompt, and configured
essential controls. Status values are populated from the Python API or the
current local input map; disconnected values remain unknown rather than being
presented as live data.

The compact control guide can be hidden/restored with F1. The HUD uses separate
rows for simulation controls and panel navigation so each control remains
visible at the default 960×640 resolution. Its layout scales with the logical
viewport. Resolution and UI-scale settings are persisted locally.

## Panels and proximity

| Access | Opens | Access rule |
|---|---|---|
| E at Operations console | Command terminal | Nearby station required. |
| E at Telemetry station | Telemetry dashboard | Nearby station required. |
| E at an otherwise configured station | Mission information | Nearby station required. |
| F1 | Help | Global shortcut; hides compact guide while open. |
| F2 | Mission information | Global shortcut while no other panel/menu is open. |
| F3 | Telemetry dashboard | Global shortcut while no other panel/menu is open. |
| F4 | Command terminal | Global shortcut while no other panel/menu is open. |
| HUD/menu action | Corresponding panel | Explicit graphical shortcut. |

Pressing Escape closes the active terminal or telemetry panel first, or closes
an open menu. If no overlay is active it opens the game menu. This is handled
before a focused text field consumes the key. Closing a panel releases GUI
focus, restores HUD focus, and re-enables Patchesse movement when no menu
remains open.

## Separate pause semantics

**Scientific Pause** calls the Python API and freezes ordinary virtual clock
advancement. It leaves the Godot `SceneTree` running, so Patchesse, stations,
panels, and inspection remain available. P calls the same pause/resume API as
the HUD buttons.

**Game Menu** blocks avatar controls while it is open, but does not call the
Python pause route. Opening, navigating, or closing the menu cannot silently
change scientific time. **Next Event** invokes the engine's explicit one-event
step and preserves its paused state.

## Menu and settings

The menu provides Resume, Controls, Settings, Mission information, Help,
Command terminal, Telemetry, Reset simulation, and Quit. Reset opens a
confirmation dialog and is disabled without an authenticated session.
Resolution, window mode, interface scale, input bindings, and restoration of
default bindings call real local display/input APIs. No decorative audio
settings are exposed.

## Backend-backed controls and errors

Connect checks API health and only creates a session when the service reports
that no session exists. If a service already has a session but this client has
no token, the client reports the condition instead of resetting or silently
attaching. Pause, Resume, scale, Next Event, command submission, and telemetry
use the same authenticated `ApiClient`. State-changing requests are serialized
and failed requests surface a message in the HUD/panel. The scientific engine
continues to own all event and command timing.

## Accessibility and review limits

Menus and panels provide keyboard focusable controls, labels, disabled states,
and tooltips where an action is inapplicable. The interface starts in English
through the existing translation resource. A visual startup inspection was
performed at the default window size; automated tests exercised the panel and
button flows headlessly. Full screen-reader, keyboard-only navigation,
contrast, and localization review remain manual work and are listed in the
[manual checklist](../verification/manual-gameplay-checklist.md).
