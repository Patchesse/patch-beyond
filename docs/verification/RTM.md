# Requirements Traceability Matrix — Phase A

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
