#!/usr/bin/env python3
"""Run Godot regressions with a disposable, isolated user:// directory."""

from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile


def run_godot(command: list[str], env: dict[str, str], result_marker: str = "") -> int:
    try:
        result = subprocess.run(
            command,
            env=env,
            check=False,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=180,
        )
    except subprocess.TimeoutExpired as error:
        print(error.stdout or "")
        print("Godot did not finish within 180 seconds.", file=sys.stderr)
        return 1
    print(result.stdout, end="")
    # Godot can return zero even when a preloaded script failed to parse.
    if result.returncode or "SCRIPT ERROR:" in result.stdout or "\nERROR:" in result.stdout:
        return result.returncode or 1
    if result_marker:
        records = [line.removeprefix(result_marker) for line in result.stdout.splitlines() if line.startswith(result_marker)]
        if not records or not json.loads(records[-1]).get("passed", False):
            print("Missing or failed Godot test result.", file=sys.stderr)
            return 1
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default="godot", help="Path to the Godot 4 executable")
    parser.add_argument("--balance", action="store_true", help="Run reproducible combat probes too")
    args = parser.parse_args()
    binary = shutil.which(args.godot)
    if binary is None:
        parser.error("Godot not found; pass --godot /path/to/Godot")
    project = Path(__file__).resolve().parents[1]
    with tempfile.TemporaryDirectory(prefix="elemental-idle-tests-") as temporary:
        env = os.environ.copy()
        # Godot uses APPDATA on Windows and XDG_DATA_HOME on Linux.
        # The GDScript runner also verifies the resolved user:// path before
        # instantiating Main, so an unsupported platform cannot touch a real save.
        env["XDG_DATA_HOME"] = temporary
        env["APPDATA"] = temporary
        env["ELEMENTAL_TEST_RUN"] = "1"
        common = [binary, "--headless", "--path", str(project)]
        imported = run_godot(common + ["--editor", "--import"], env)
        if imported:
            return imported
        scripts = [("res://tests/regression.gd", "REGRESSION_RESULT ")]
        if args.balance:
            scripts.append(("res://tests/balance_probe.gd", "BALANCE_RESULT "))
        for script, marker in scripts:
            result = run_godot(
                common + ["--fixed-fps", "60", "--script", script],
                env,
                marker,
            )
            if result:
                return result
    return 0


if __name__ == "__main__":
    sys.exit(main())
