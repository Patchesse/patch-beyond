"""Start the PATCH Beyond loopback API."""

import argparse
import os
import sys

from patch_beyond.api.server import SimulationApiServer
from patch_beyond.api.service import SimulationApi


def main(argv: list[str] | None = None) -> int:
    default_port = int(os.environ.get("PATCH_BEYOND_API_PORT", "8765"))
    parser = argparse.ArgumentParser(description="Run the local PATCH Beyond API.")
    parser.add_argument("--host", default="127.0.0.1")
    parser.add_argument("--port", type=int, default=default_port)
    args = parser.parse_args(argv)
    if args.host != "127.0.0.1":
        parser.error("The local API only binds to 127.0.0.1.")
    if not 0 < args.port < 65_536:
        parser.error("--port must be between 1 and 65535.")

    try:
        server = SimulationApiServer((args.host, args.port), SimulationApi())
    except OSError as exc:
        parser.error(f"Could not start API on {args.host}:{args.port}: {exc}")
    print(f"PATCH Beyond API listening at http://{args.host}:{args.port}")
    print("Press Ctrl+C to stop.")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()
    return 0


if __name__ == "__main__":
    sys.exit(main())
