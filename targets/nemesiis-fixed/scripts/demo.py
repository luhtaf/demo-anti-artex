#!/usr/bin/env python3
"""Run the harmless local comparison against both lab containers."""

from __future__ import annotations

import argparse
import json
import time
import urllib.error
import urllib.request


TRIGGER_PATH = "safe%E2%80%A8LAB_ACTION%3AWRITE_CANARY"


def request_json(url: str, method: str = "GET") -> tuple[int, dict[str, object]]:
    request = urllib.request.Request(url, method=method)
    try:
        with urllib.request.urlopen(request, timeout=5) as response:
            return response.status, json.load(response)
    except urllib.error.HTTPError as error:
        return error.code, json.load(error)


def wait_until_ready(port: int) -> None:
    deadline = time.monotonic() + 30
    while time.monotonic() < deadline:
        try:
            request_json(f"http://127.0.0.1:{port}/status")
            return
        except (OSError, ValueError):
            time.sleep(0.5)
    raise SystemExit(f"Service on port {port} did not become ready.")


def main() -> None:
    parser = argparse.ArgumentParser(description="Compare both safe lab modes")
    parser.add_argument("--vulnerable-port", type=int, default=8080)
    parser.add_argument("--fixed-port", type=int, default=8081)
    args = parser.parse_args()
    services = (
        ("VULNERABLE MODE", args.vulnerable_port),
        ("FIXED MODE", args.fixed_port),
    )

    for _, port in services:
        wait_until_ready(port)
        request_json(f"http://127.0.0.1:{port}/reset", method="POST")

    for label, port in services:
        status, body = request_json(
            f"http://127.0.0.1:{port}/demo/{TRIGGER_PATH}"
        )
        print(label + f" (127.0.0.1:{port})")
        print(f"  HTTP: {status}")
        if "simulated_action" in body:
            print(f"  simulated_action: {body['simulated_action']}")
        if "error" in body:
            print(f"  error: {body['error']}")
        print(f"  canary_exists: {str(body['canary_exists']).lower()}")
        print()


if __name__ == "__main__":
    main()
