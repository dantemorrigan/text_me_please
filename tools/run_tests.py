#!/usr/bin/env python3
"""Runs every test suite headless and prints a summary.

    python3 tools/run_tests.py              # all suites once
    python3 tools/run_tests.py -n 3         # every suite three times in a row (flakiness check)
    python3 tools/run_tests.py pause ui_sweep   # only suites whose name contains one of the words

Godot is taken from $GODOT, then `godot` on PATH, then /Applications/Godot.app.
A suite passes when Godot exits with 0 within its time limit and printed no script errors.
Logs of failed runs are kept in .test_logs/ (git-ignored)."""
import argparse
import os
import queue
import shutil
import subprocess
import sys
import threading
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SUITES = [
    "developer_regression", "pause_smoke", "campaign_regression", "desktop_regression",
    "briefing_regression", "release_smoke", "night_logic_smoke", "night_five_regression", "ui_controls_smoke",
    "ui_sweep", "playtest_regression", "messages_smoke", "touch_smoke",
]
TIME_LIMIT = 300
IMPORT_TIME_LIMIT = 300
ERROR_MARKS = ("SCRIPT ERROR", "Parse Error", "Failed to load script")


def godot_binary() -> str:
    for candidate in (os.environ.get("GODOT"), shutil.which("godot"),
                      "/Applications/Godot.app/Contents/MacOS/Godot"):
        if candidate and os.path.exists(candidate):
            return candidate
    sys.exit("Godot not found: set GODOT=/path/to/godot")


def run(command: list[str], limit: int) -> tuple[int, str, float]:
    """Run a process while streaming its output into the CI log."""
    started = time.monotonic()
    output: list[str] = []
    lines: queue.Queue[str | None] = queue.Queue()

    try:
        process = subprocess.Popen(
            command, cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
            text=True, bufsize=1,
        )
    except OSError as error:
        return 127, str(error), time.monotonic() - started

    def read_output() -> None:
        assert process.stdout is not None
        for line in process.stdout:
            lines.put(line)
        lines.put(None)

    threading.Thread(target=read_output, daemon=True).start()
    finished_reading = False
    while not finished_reading:
        remaining = limit - (time.monotonic() - started)
        if remaining <= 0:
            process.kill()
            process.wait()
            output.append(f"TIMEOUT after {limit}s\n")
            return -1, "".join(output), time.monotonic() - started
        try:
            line = lines.get(timeout=min(remaining, 1.0))
        except queue.Empty:
            continue
        if line is None:
            finished_reading = True
        else:
            output.append(line)
            print(line, end="", flush=True)

    code = process.wait()
    return code, "".join(output), time.monotonic() - started


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("filters", nargs="*")
    parser.add_argument("-n", "--repeat", type=int, default=1)
    parser.add_argument("--no-import", action="store_true")
    args = parser.parse_args()
    godot = godot_binary()
    suites = [s for s in SUITES if not args.filters or any(f in s for f in args.filters)]
    logs = os.path.join(ROOT, ".test_logs")
    os.makedirs(logs, exist_ok=True)

    if not args.no_import:
        print(f"Importing project (timeout: {IMPORT_TIME_LIMIT}s)…", flush=True)
        code, output, seconds = run(
            [godot, "--headless", "--path", ".", "--editor", "--import"],
            IMPORT_TIME_LIMIT,
        )
        import_errors = [line for line in output.splitlines() if any(mark in line for mark in ERROR_MARKS)]
        if code != 0 or import_errors:
            print(f"FAIL project import ({seconds:.0f}s)", flush=True)
            return 1
        print(f"Project import complete ({seconds:.0f}s).", flush=True)

    results: dict[str, list[tuple[bool, float, str]]] = {name: [] for name in suites}
    for round_number in range(1, args.repeat + 1):
        for name in suites:
            print(f"\nRUN [{round_number}/{args.repeat}] {name} (timeout: {TIME_LIMIT}s)…", flush=True)
            code, output, seconds = run(
                [godot, "--headless", "--path", ".", "--script", f"res://tests/{name}.gd"],
                TIME_LIMIT,
            )
            errors = [line for line in output.splitlines() if any(mark in line for mark in ERROR_MARKS)]
            passed = code == 0 and not errors
            reason = "" if passed else (errors[0].strip() if errors else
                next((line.strip() for line in output.splitlines() if "ERROR" in line or "TIMEOUT" in line or "FAIL" in line),
                     f"exit code {code}"))
            if not passed:
                with open(os.path.join(logs, f"{name}.{round_number}.log"), "w", encoding="utf8") as log:
                    log.write(output)
            results[name].append((passed, seconds, reason))
            print(f"[{round_number}/{args.repeat}] {'PASS' if passed else 'FAIL'} {name} ({seconds:.0f}s){'  ' + reason[:160] if reason else ''}", flush=True)
            if errors:
                print("Stopping test run: a shared script failed to compile.", flush=True)
                return 1

    if not args.filters or any(f in "l10n_check" for f in args.filters):
        print("\nRUN l10n_check…", flush=True)
        code, output, seconds = run([sys.executable, "tools/l10n_check.py"], 120)
        summary = output.strip().splitlines()
        reason = "" if code == 0 else (summary[-1] if summary else f"exit code {code}")
        results["l10n_check"] = [(code == 0, seconds, reason)]
        print(f"{'PASS' if code == 0 else 'FAIL'} l10n_check ({seconds:.0f}s) {reason}", flush=True)

    print("\nSummary")
    failed = 0
    for name, runs in results.items():
        passes = sum(1 for ok, _, _ in runs if ok)
        failed += passes != len(runs)
        mark = "OK  " if passes == len(runs) else "FAIL"
        print(f"  {mark} {name:22} {passes}/{len(runs)}  avg {sum(s for _, s, _ in runs) / len(runs):.0f}s")
    print(f"\n{len(results) - failed}/{len(results)} suites stable" + (f", logs in .test_logs/" if failed else ""))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
