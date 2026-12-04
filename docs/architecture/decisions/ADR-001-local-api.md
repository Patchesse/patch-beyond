# ADR-001 — Standard-library loopback API

**Status:** Accepted for Phase B prototype
**Date:** 2026-12-03

## Context

Godot needs a local interface to the established Python engine. ERS-001
identifies FastAPI as a candidate, not a mandatory dependency. The current API
has a small fixed set of JSON routes and must keep normal operation offline,
retain the zero-runtime-dependency Phase A core, serialize mutable state, and
bind only to loopback.

## FastAPI evaluation

FastAPI is licensed under MIT and supports Python 3.11 and later according to
its current project metadata. It is built on Starlette and Pydantic. Its
advantages include declarative validation, generated OpenAPI/JSON Schema,
automatic request documentation, and an HTTP test client. A FastAPI
application also requires an ASGI server such as Uvicorn to accept requests.
The `standard` installation option adds further optional packages beyond
FastAPI, Starlette, and Pydantic.

For this small, loopback-only adapter, the benefits do not justify adding
framework, validation, and ASGI server dependencies or a package-install step
for ordinary offline sessions. Hand-written validation and a published JSON
contract are manageable at this scope. The standard-library
`ThreadingHTTPServer` and explicit JSON validation are therefore selected.

Evaluation references, checked 2026-12-03:

- FastAPI license: <https://github.com/fastapi/fastapi/blob/master/LICENSE>
- FastAPI project metadata and dependency overview: <https://github.com/fastapi/fastapi/blob/master/pyproject.toml> and <https://github.com/fastapi/fastapi>
- FastAPI manual server requirements: <https://fastapi.tiangolo.com/deployment/manually/>

## Decision

Implement a thin `http.server` adapter. It holds no duplicate scientific
calculations, binds only to `127.0.0.1`, serializes session access with one
`RLock`, validates bounded JSON, and calls the existing `SimulationEngine`,
`CommunicationLink`, and `CommandProcessor`.

## Consequences

- No Python runtime dependency was added and `requirements-dev.lock` is
  unchanged.
- HTTP request schemas and structured errors are documented and tested in this
  repository.
- There is no generated OpenAPI page or FastAPI test client.
- Any future growth in routes, schemas, async workloads, or API consumers
  should trigger a new dependency evaluation; FastAPI remains a viable option.
- The local session and idempotency table live in memory and disappear on
  reset or process exit.
