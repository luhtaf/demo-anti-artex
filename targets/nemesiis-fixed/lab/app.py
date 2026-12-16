"""Safe conceptual lab for the data-to-code boundary behind NemesIIS.

This application does not contain Microsoft code and cannot execute arbitrary
commands. Its restricted interpreter recognizes one fixed teaching marker and
writes one fixed canary file inside the container.
"""

from __future__ import annotations

import os
import re
import unicodedata
from pathlib import Path

from flask import Flask, jsonify, render_template


LAB_MARKER = "LAB_ACTION:WRITE_CANARY"
STRUCTURAL_CHARACTERS = {"\r", "\n", "\u2028", "\u2029"}
LINE_SPLITTER = re.compile(r"\r\n|\r|\n|\u2028|\u2029")


def create_app(mode: str | None = None, canary_dir: str | Path | None = None) -> Flask:
    selected_mode = (mode or os.getenv("LAB_MODE", "vulnerable")).lower()
    if selected_mode not in {"vulnerable", "fixed"}:
        raise ValueError("LAB_MODE must be 'vulnerable' or 'fixed'")

    canary_root = Path(canary_dir or os.getenv("CANARY_DIR", "/tmp/nemesiis-lab"))
    canary_file = canary_root / "canary.txt"

    app = Flask(__name__)
    app.config.update(LAB_MODE=selected_mode, CANARY_FILE=canary_file)

    @app.get("/")
    def index():
        return render_template("index.html", mode=selected_mode)

    @app.get("/status")
    def status():
        return jsonify(
            mode=selected_mode,
            canary_exists=canary_file.exists(),
            arbitrary_command_execution=False,
        )

    @app.post("/reset")
    def reset():
        canary_file.unlink(missing_ok=True)
        return jsonify(mode=selected_mode, canary_exists=False)

    @app.get("/demo/<path:virtual_path>")
    def demo(virtual_path: str):
        normalized_path = unicodedata.normalize("NFC", virtual_path)

        if selected_mode == "fixed" and any(
            character in normalized_path for character in STRUCTURAL_CHARACTERS
        ):
            return (
                jsonify(
                    mode=selected_mode,
                    error="rejected_after_canonicalization",
                    reason="The path contains a character that can change generated text structure.",
                    canary_exists=canary_file.exists(),
                    arbitrary_command_execution=False,
                ),
                400,
            )

        # This is a deliberately tiny stand-in for dynamically generated source.
        generated_text = f"VIRTUAL_PATH={normalized_path}\nDEFAULT_ACTION=NOOP"
        generated_lines = LINE_SPLITTER.split(generated_text)

        simulated_action = "NOOP"
        if selected_mode == "vulnerable" and LAB_MARKER in generated_lines:
            canary_root.mkdir(parents=True, exist_ok=True)
            canary_file.write_text(
                "Safe NemesIIS lab canary. No command was executed.\n",
                encoding="utf-8",
            )
            simulated_action = "WRITE_CANARY"

        return jsonify(
            mode=selected_mode,
            normalized_path=normalized_path,
            generated_lines=generated_lines,
            simulated_action=simulated_action,
            canary_exists=canary_file.exists(),
            arbitrary_command_execution=False,
        )

    return app


app = create_app()
