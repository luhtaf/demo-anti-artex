#!/usr/bin/env python3
"""Run one lab mode on loopback without Docker."""

from __future__ import annotations

import argparse
import sys
from pathlib import Path


REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(REPOSITORY_ROOT))

from lab.app import create_app  # noqa: E402


def main() -> None:
    parser = argparse.ArgumentParser(description="Run a local NemesIIS lab mode")
    parser.add_argument("--mode", choices=("vulnerable", "fixed"), required=True)
    parser.add_argument("--port", type=int, required=True)
    args = parser.parse_args()

    app = create_app(args.mode, REPOSITORY_ROOT / ".lab-state" / args.mode)
    app.run(host="127.0.0.1", port=args.port, debug=False, use_reloader=False)


if __name__ == "__main__":
    main()
