# Phase A Risk Register

These are preliminary engineering risks for the implemented educational
simulation. The ERS-001 source was unavailable, so likelihood and impact are
qualitative judgments rather than an ERS-defined scoring method.

| ID | Risk | Likelihood / impact | Mitigation in Phase A | Residual risk / next action |
|---|---|---|---|---|
| R-01 | The full ERS-001 v0.6 and source evidence were not available locally, so implementation may miss requirements or misread provenance rules. | Medium / High | Explicit prompt requirements were used; absence and scope are recorded in the RTM and report. | Obtain and review the approved source before baselining Phase B or claiming full compliance. |
| R-02 | Time inputs are floats while the event timeline is quantized to 1 ns; tiny durations can round to zero and public float time can lose low-order precision at very large magnitudes. | Low / Medium | Decimal-from-string conversion, half-even quantization, integer nanoseconds internally, overflow checks, and boundary tests. | Confirm required time resolution and mission duration against the ERS; retain integer timestamps in future persistence formats. |
| R-03 | Fixed-distance vacuum latency omits changing geometry and non-propagation effects. | High / Medium | Model equation and assumptions are explicit; distance is configurable and scenario output is labelled simulated. | Add a separately reviewed trajectory/ephemeris input only in a later phase with authoritative data. |
| R-04 | Simulated status telemetry could be mistaken for real Voyager telemetry if detached from its metadata. | Medium / High | Every measurement and packet carries `Simulated` provenance, source, and model version; generic model naming is explicit. | Preserve metadata in all future exports/UI and add evidence links before introducing documented or calculated mission values. |
| R-05 | There is no complete session persistence or restoration, including paused queue and command state. | Medium / Medium | V-03 and V-05 are explicitly partial; the current CLI is a deterministic one-shot scenario. | Define a versioned session format and test save/restore in a later phase. |
| R-06 | Static source checks cannot prove that no future or indirect operational communication route exists. | Low / High | No network/process runtime dependency is declared; direct imports/calls are guarded by an AST test; all commands are virtual and allow-listed. | Maintain code review and repeat isolation assessment as integrations are introduced; do not connect this project to live spacecraft infrastructure. |
| R-07 | A generic state transition model may be interpreted as faithful spacecraft behavior. | Medium / High | No Voyager-specific variables are encoded; README and telemetry state the model is generic and educational. | Keep Voyager/FDS reconstruction out of scope until validated sources and a reviewed model are available. |
| R-08 | The default event limit can reject a legitimate scenario that intentionally schedules many same-instant events. | Low / Low | Limit is explicit, configurable, tested, and raises before consuming the next event. | Set scenario-specific limits only after a documented event-density requirement exists. |

No NASA/JPL/ESA conformity, flight qualification, or operational safety
certification is claimed.
