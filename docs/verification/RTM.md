# Requirements Traceability Matrix — Phase A and Phase B

**Source limitation:** ERS-001 v0.6 was named by the project brief but was not
present in the local checkout. This is a provisional mapping of only the
requirement identifiers and summaries explicitly supplied in that brief. It
does not replace ERS-001, change its identifiers, or claim that the full ERS
was reviewed. `docs/requirements/SRS.md` is a separate proposed draft.

Statuses distinguish implementation from verification. `Partial` means the
current Phase A behavior supports only part of the requirement or lacks
required source/persistence evidence. `Outside scope` means no Phase A
implementation is claimed.

| ID | Requirement summary from brief | Implementation status | Verification status | Evidence / remaining work |
|---|---|---|---|---|
| RF-001 | Represent virtual operational state. | Implemented, generic model | Verified | `SpacecraftState` and transition tests; no Voyager-specific parameters. |
| RF-002 | Accept virtual instructions. | Implemented, allow-listed commands | Verified | `get_state`, `request_telemetry`, `transition_state`; invalid and unknown inputs rejected. |
| RF-003 | Simulate signal latency. | Implemented, fixed-distance vacuum model | Verified | V-01 and event-level V-02 tests. |
| RF-004 | Display simulated telemetry. | Implemented as structured CLI/JSON output | Verified | Packet/measurement metadata and telemetry integration tests. |
| RF-009 | Incorporate verifiable information. | Partial | Partial | SI constant and assumptions are explicit; full ERS/source evidence audit remains. |
| RF-010 | Support individual sessions. | Partial | Partial | A local single-run demo works; session lifecycle, persistence, and restoration are absent. |
| RF-019 | Control virtual time. | Implemented | Verified | Integer-nanosecond clock, pause/resume, acceleration input, engine advancement tests. |
| RF-021 | Simulate consequences of errors inside the model. | Partial | Partial | Generic degraded/safe/failed states and rejected command/event errors exist; no fault injection or causal error model. |
| RF-036 | Run an individual session without Internet. | Implemented for the demo | Locally verified | CLI executed locally; no runtime network dependency or route is implemented. No OS-level network capture. |
| RNF-002 | Separate interface and scientific engine. | Implemented | Verified | CLI is an adapter; simulation and domain packages have no GUI dependency. |
| RNF-003 | Allow mission extensibility. | Partial | Partial | Generic state and parameterized distance exist; no mission plug-in contract or Voyager model. |
| RNF-004 | Ensure reproducibility. | Implemented | Verified | Stable event sequence/IDs and equality test for repeated scenario results. |
| RNF-005 | Trace data provenance. | Partial | Partial | Telemetry provenance and model version are present; field-level source citations and saved-session audit trail are absent. |
| RNF-006 | Isolate operational infrastructure. | Implemented by architecture | Partial verification | No external communication code; AST guard covers direct imports/calls only. |
| RNF-007 | Maintainability and tests. | Implemented for Phase A | Verified | Tests, Ruff, mypy, and architecture docs; no certification claim. |
| RNF-008 | Maintain scientific integrity. | Partial | Partial | Assumptions and limits are explicit; source audit and validation of historical spacecraft data are incomplete. |
| RNF-015 | Provide local autonomy. | Implemented for demo | Locally verified | CLI runs with standard library at runtime and no network request. |
| RNF-018 | Evaluate external components. | Partial | Partial | No runtime external component was added; a formal component evaluation is not applicable/completed. |

No requirement is declared fully satisfied solely because a module exists.

## Phase B mapping from the project brief

The ERS source file is still unavailable. The summaries below are copied from
the Phase B request, so `Complete` means the stated Phase B slice has code and
executed evidence where available. `Partial` means functionality is scoped or
its required integration evidence is missing. `Pending` means no Phase B
support is claimed. These statuses do not approve or replace ERS-001.

| ID | Requirement summary from request | Implementation | Verification | Evidence / remaining work |
|---|---|---|---|---|
| RF-001 | Virtual operational state. | Complete for the generic model. | Complete for Python/API behavior. | `SpacecraftState`, authenticated state API, regression tests. No Voyager-specific state is inferred. |
| RF-002 | Virtual commands. | Partial. | Partial. | Existing allow-list is exposed by the API and a terminal scene; API validates and models effects. Godot terminal runtime remains pending. |
| RF-003 | Signal latency. | Complete for the existing fixed-distance model. | Complete for engine/API behavior. | Demonstration and API round-trip test return at 2.25 s. No historical geometry is modeled. |
| RF-004 | Simulated telemetry. | Partial. | Partial. | API serialization and dashboard source preserve metadata; Godot rendering is pending. Only generic `Simulated` status exists. |
| RF-010 | Individual sessions. | Partial. | Partial. | Local in-memory session, reset, and token exist; no persistence, restoration, or multiple independent concurrent sessions. |
| RF-017 | Pixel-art exploration and station interaction. | Partial. | Pending in Godot. | Room, collision boundaries, player, stations, interaction area, and provisional art are authored; engine and visual interaction are not run here. |
| RF-018 | Graphical controls and virtual terminal. | Partial. | Partial. | Shared API command route and UI scenes exist; API is tested, Godot UI runtime is pending. |
| RF-019 | Virtual time control. | Complete in the Python engine/API. | Complete for Python/API; Godot UI pending. | Pause/resume, acceleration, real-time advance, and one-event step have tests. Event timestamps remain engine-owned. |
| RF-034 | Patchesse avatar and basic tutor; avatar only in this phase. | Partial. | Pending in Godot. | Original geometric cat placeholder and movement/animation interface exist. No tutor behavior or final design is claimed. |
| RF-036 | Offline individual sessions. | Partial. | Partial. | Runtime API has no outbound client and listens on loopback; Python/API tests work locally. No OS-level network monitor or Godot offline run was available. |
| RF-038 | Language architecture. | Partial. | Pending in Godot. | UI keys are externalized in `locales/en.csv`; localization import and runtime fallback are not engine-verified. |
| RF-043 | English interface. | Partial. | Pending in Godot. | English labels are provided through the translation table; actual screen output is not visually verified. |
| RNF-002 | Separate science engine and GUI. | Complete. | Complete for Python/API boundaries. | Godot submits JSON to a thin adapter; the Python CLI and engine run independently. |
| RNF-004 | Reproducibility. | Complete for scientific results. | Complete for Python regression and event/API tests. | Deterministic engine results and scheduled event times are retained. Random session tokens are authentication metadata, not simulation inputs. |
| RNF-006 | Operational infrastructure isolation. | Partial. | Partial. | API bind guard is tested and no outbound spacecraft protocol is implemented. No OS monitor or formal security review was run. |
| RNF-007 | Maintainability and testing. | Complete for delivered Python scope. | Complete for available Python checks. | Tests, Ruff, mypy, architecture, API contract, ADR, VVP, RTM, and risk register. Godot test execution remains pending. |
| RNF-010 | Accessibility. | Partial. | Pending. | Keyboard movement, focusable buttons, and text labels are provided; no accessibility review was performed. |
| RNF-015 | Local autonomy. | Partial. | Partial. | Python service and CLI use the standard library and bind only locally. Godot and full offline desktop startup remain to be verified. |

No Phase B row claims full ERS-001 compliance. Requirements whose complete ERS
acceptance criteria were not supplied remain provisional.
