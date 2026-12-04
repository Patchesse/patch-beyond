"""Small standard-library HTTP server restricted to the local machine."""

import json
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

from patch_beyond.api.service import ApiError, SimulationApi

_MAX_BODY_BYTES = 64 * 1024


class SimulationApiServer(ThreadingHTTPServer):
    """HTTP server that refuses to bind to anything but IPv4 loopback."""

    daemon_threads = True
    allow_reuse_address = True

    def __init__(self, server_address: tuple[str, int], api: SimulationApi) -> None:
        host, port = server_address
        if host != "127.0.0.1":
            raise ValueError("PATCH Beyond API must bind only to 127.0.0.1.")
        self.api = api
        super().__init__((host, port), SimulationApiRequestHandler)


class SimulationApiRequestHandler(BaseHTTPRequestHandler):
    server: SimulationApiServer

    def do_GET(self) -> None:
        self._dispatch()

    def do_HEAD(self) -> None:
        self._dispatch()

    def do_POST(self) -> None:
        self._dispatch()

    def do_PUT(self) -> None:
        self._dispatch()

    def do_PATCH(self) -> None:
        self._dispatch()

    def do_DELETE(self) -> None:
        self._dispatch()

    def do_OPTIONS(self) -> None:
        self._dispatch()

    def _dispatch(self) -> None:
        try:
            body = self._read_json_body()
            path = self.path.split("?", maxsplit=1)[0]
            status, response = self.server.api.handle_request(
                self.command,
                path,
                self.headers.get("Authorization"),
                body,
            )
        except ApiError as exc:
            status = exc.status
            response = {"error": {"code": exc.code, "message": exc.message}}
        except (UnicodeDecodeError, json.JSONDecodeError):
            status = 400
            response = {
                "error": {
                    "code": "invalid_json",
                    "message": "Request body must be valid UTF-8 JSON.",
                }
            }
        except Exception:
            status = 500
            response = {
                "error": {
                    "code": "internal_error",
                    "message": (
                        "The local simulation API could not process the request."
                    ),
                }
            }
        self._send_json(status, response)

    def _read_json_body(self) -> dict[str, object]:
        raw_length = self.headers.get("Content-Length", "0")
        try:
            length = int(raw_length)
        except ValueError as exc:
            raise ApiError(
                400, "invalid_content_length", "Content-Length must be an integer."
            ) from exc
        if length < 0:
            raise ApiError(
                400, "invalid_content_length", "Content-Length cannot be negative."
            )
        if length > _MAX_BODY_BYTES:
            raise ApiError(
                413, "request_too_large", "JSON request body exceeds 64 KiB."
            )
        if length == 0:
            return {}
        content_type = (
            self.headers.get("Content-Type", "")
            .split(";", maxsplit=1)[0]
            .strip()
            .lower()
        )
        if content_type != "application/json":
            raise ApiError(
                415, "unsupported_media_type", "Content-Type must be application/json."
            )
        parsed = json.loads(self.rfile.read(length).decode("utf-8"))
        if not isinstance(parsed, dict) or any(
            not isinstance(key, str) for key in parsed
        ):
            raise ApiError(
                400, "invalid_json", "Top-level JSON value must be an object."
            )
        return parsed

    def _send_json(self, status: int, payload: dict[str, object]) -> None:
        encoded = json.dumps(payload, sort_keys=True, allow_nan=False).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(encoded)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(encoded)

    def log_message(self, format_string: str, *args: object) -> None:
        del format_string, args
