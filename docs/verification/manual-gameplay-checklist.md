# Manual gameplay and visual checklist — Phase B

Automated Godot tests exercise observable state changes headlessly. Use this
checklist for the additional checks that require a person to observe the
window, use a real keyboard/mouse, or simulate an external failure. Do not
mark a line complete based only on the automated tests.

## Previous gameplay baseline before the visual refresh

- [x] Launched the Godot 4.7.2 game window at the then-default 960×640 setting.
- [x] Observed the room, both stations, player placeholder, two-row HUD actions,
  and compact control guide on screen. The control row fits the visible window.
- [x] Connected the live window to a fresh, isolated Python service. The HUD
  displayed `API connected`, paused status, `0.000 s`, `×1`, zero pending
  events, and `nominal` mission status.
- [x] Opened the game menu and mission information; the mission panel displayed
  the same live API state. A prior visual run against an already active default
  port correctly did not reset or attach to that existing session.

## Automated captures reviewed — 4 December 2026

- [x] Captured and inspected the main view at 1280×720, 1366×768,
  1600×900, 1920×1080 and 2560×1440; the test checked viewport bounds and
  sidebar grid overflow.
- [x] Captured full screen at the available monitor size, 1920×1080.
- [x] Captured the real station proximity prompt, game menu, key controls,
  display settings, disconnected terminal, empty telemetry and reset dialog.
- [x] Captured the HUD connected to a fresh local Python API session.
- [x] Reviewed the PNGs in
  [`visual-test-matrix.md`](visual-test-matrix.md); corrected sidebar overflow,
  the duplicate Resume button and the station label obscured by Patchesse.
- [x] Godot movement smoke and Phase B functional tests passed with the local
  API; Python regression suite passed 90 tests. Mission progress and the full
  8/8 Python-backed Mission 00 also passed. These checks do not replace
  physical input and accessibility checks below.
- [x] Captured the first-launch tutorial at five window sizes and reviewed the
  connected COM, TLM provenance, and mission-complete screens.

## Remaining manual checks

- [ ] Start a fresh local API. Verify that connecting leaves Mission 00 available, then approach MCC-01 and select Start Mission. Reopen MCC and confirm it says Resume Mission without changing session or progress.
- [ ] During an active mission at 1/8, open and close a lesson through F1, Help, and Main Menu. Confirm Python session ID, mission progress and scientific time remain unchanged.
- [ ] Open the Operations Notebook with J; search and filter each category, save/open/remove a note, close and reopen it, then restart the game and verify local persistence. Rebind J and restore it to the default.
- [ ] In COM, search for a supported command, type it into the entry field yourself, and confirm opening/searching the reference neither inserts nor executes it. Submit only with Enter or Send.
- [ ] Review semantic colors and text contrast on COM/TLM/MCC, station identity labels and destination indicators with physical input. Complete keyboard-only navigation and localization checks.
- [ ] Inspect all four thresholds with F8 in a development build. Check the
  rendered character while moving behind consoles and while crossing at each
  speed. Exercise a door that begins closing as Patchesse enters its opening.
- [ ] Run Mission 00 with physical input. Afterwards, reopen MCC to review the
  same results and try the three assistance settings without changing the clock.
- [ ] Check keyboard navigation across all specialized stations, telemetry
  filters, and the text layout in a complete translation.

- [ ] Move Patchesse continuously with W/A/S/D and all four arrow keys; inspect
  visual facing/animation and camera response.
- [ ] Hold two movement keys; compare diagonal speed with cardinal movement.
- [ ] Hold Shift, Ctrl, Space, and combinations; confirm run/crouch/jump visuals
  and their documented priority.
- [ ] Walk into each wall and station; confirm neither the avatar nor the visual
  jump passes through solids.
- [ ] Approach and leave both stations; check prompt wording and range; press E
  only while a prompt is shown.
- [ ] Open the command terminal, type into its field, use Ctrl+A/Shift selection,
  and verify WASD, Space, and P do not leak into gameplay. Verify Escape closes
  the terminal first and movement/focus returns. Reassignment cancellation is
  covered automatically; manually check capture and conflict messages.
- [ ] Open each panel with HUD buttons and F1–F4; test close and rapid
  open/close sequences with keyboard and mouse.
- [ ] Pause the scientific clock, then walk to stations and use panels. Open and
  close the game menu while the clock runs; confirm the menu does not pause it.
- [ ] Exercise Pause, Resume, 1x/10x/100x/1000x/10000x, custom scale, and Next
  Event in the visible HUD. Observe disabled states and tooltips.
- [ ] Complete a real request_telemetry round trip; check that the terminal does
  not show completion before response and that the dashboard labels simulated
  data, source, virtual time, units, and model version.
- [ ] Attempt Reset and cancel; attempt again and confirm; verify a new session
  begins only after confirmation.
- [ ] With the Python service stopped, try Connect and data actions; verify the
  user sees a readable error. Restart the service and verify the UI does not
  silently reset or attach to a previous in-memory session.
- [ ] Submit an unknown command and invalid state parameter; verify validation
  messages are legible in the visible transcript.
- [ ] Test all five target sizes in a visible game session, fullscreen on
  additional displays, UI scale 0.8/1.0/1.5, keyboard-only menu navigation,
  contrast, and screen-reader labels.

## Launch

From a PowerShell window at the repository root, start Python first:

```powershell
python -m patch_beyond.api --port 8765
```

In a second PowerShell window, also from the repository root:

```powershell
& "C:\Tools\Godot\Godot_v4.7.2-stable_win64.exe" --path ".\client\godot"
```

The relative path works from the repository root. If PowerShell starts in
`C:\Users\patch`, use the absolute project path instead:

```powershell
& "C:\Tools\Godot\Godot_v4.7.2-stable_win64.exe" --path "C:\Users\patch\Documents\patch-beyond\client\godot"
```

`scripts/launch-phase-b.sh` starts the API and Godot together from Git Bash
when Godot is on `PATH` or `GODOT_BIN` is set. Set
`PATCH_BEYOND_API_PORT` on both processes if using a non-default port.
