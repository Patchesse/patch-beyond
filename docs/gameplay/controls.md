# PATCH Beyond controls — Phase B

All keyboard bindings are physical-key mappings managed by
`PatchBeyondInputManager`. The help panel and compact HUD guide read the active
Input Map; they do not hard-code the displayed keys. Defaults are:

| Action | Default key(s) | Behavior |
|---|---|---|
| Move up | W / Up | Move north. |
| Move down | S / Down | Move south. |
| Move left | A / Left | Move west. |
| Move right | D / Right | Move east. |
| Sprint | Left Shift | Increase movement speed while held. |
| Crouch | Left Ctrl | Reduce movement speed while held. |
| Jump | Space | Play a short visual top-down jump; collision stays on the floor. |
| Interact | E | Open the nearby station shown by the prompt. Proximity is required. |
| Open menu | Escape | Close the active panel/menu first; otherwise open/close the game menu. |
| Help | F1 | Open help and hide the compact guide; Escape closes help and restores it. |
| Mission information | F2 | Open mission information from the room. |
| Telemetry | F3 | Open the telemetry dashboard from the room. |
| Command terminal | F4 | Open the virtual terminal from the room. |
| Operations Notebook | J | Open or close the searchable local notebook. |
| Toggle scientific pause | P | Pause/resume the Python simulation clock. Requires an active connection. |

F2–F4 are global panel shortcuts while no panel or menu is open. They do not
open physical station interactions and are documented access shortcuts. E
only works while Patchesse is in range. Escape remains available while a
terminal text field has keyboard focus. Gameplay keys are ignored while a
`LineEdit` or `TextEdit` owns focus; Ctrl and Shift remain available to normal
text editing.

The game menu stops Patchesse input but does not pause or resume scientific
time. Simulation Pause stops ordinary virtual-time advancement in Python;
Patchesse movement, room navigation, and panels remain active. Next Event is
an explicit one-event step and may be used while scientific time is paused.

Open **Game menu → Controls** to reassign an action. Press the action's button,
then the new key. Each action accepts one reassigned key and a key cannot be
assigned to two actions. Escape cancels a capture. **Restore defaults** restores
the table above. Assignments and display preferences are stored locally in
`user://settings.cfg`; they are not committed to the repository. Settings
provide windowed/fullscreen mode, 960×640 / 1280×720 / 1600×900 resolutions,
and a 0.8–1.5 interface scale. The default window resolution is 960×640.

See [player-controller.md](player-controller.md) for movement priority and
[ui-ux.md](ui-ux.md) for panel access and time behavior.
