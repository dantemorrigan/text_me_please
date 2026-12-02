#!/usr/bin/env python3
"""Runs every test suite headless and prints a summary.

    python3 tools/run_tests.py              # all suites once
    python3 tools/run_tests.py -n 3         # every suite three times in a row (flakiness check)
    python3 tools/run_tests.py pause ui_sweep   # only suites whose name contains one of the words

Godot is taken from $GODOT, then `godot` on PATH, then /Applications/Godot.app.
A suite passes when Godot exits with 0 within its time limit and printed no script errors.
Logs of failed runs are kept in .test_logs/ (git-ignored)."""
import argparse, os, shutil, subprocess, sys, time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SUITES = [
    "developer_regression", "pause_smoke", "campaign_regression", "desktop_regression",
    "briefing_regression", "release_smoke", "night_logic_smoke", "ui_controls_smoke",
    "ui_sweep", "playtest_regression", "messages_smoke", "touch_smoke",
]
TIME_LIMIT = 900
ERROR_MARKS = ("SCRIPT ERROR", "Parse Error", "Failed to load script")


def godot_binary() -> str:
    for candidate in (os.environ.get("GODOT"), shutil.which("godot"),
                      "/Applications/Godot.app/Contents/MacOS/Godot"):
        if candidate and os.path.exists(candidate):
            return candidate
    sys.exit("Godot not found: set GODOT=/path/to/godot")


def run(command: list[str], limit: int) -> tuple[int, str, float]:
    started = time.monotonic()
    try:
        done = subprocess.run(command, cwd=ROOT, capture_output=True, text=True, timeout=limit)
        output, code = done.stdout + done.stderr, done.returncode
    except subprocess.TimeoutExpired as error:
        output = (error.stdout or b"").decode(errors="replace") if isinstance(error.stdout, bytes) else (error.stdout or "")
        output += f"\nTIMEOUT after {limit}s"
        code = -1
    return code, output, time.monotonic() - started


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
        print("Importing project…", flush=True)
        run([godot, "--headless", "--path", ".", "--editor", "--import"], TIME_LIMIT)
    results: dict[str, list[tuple[bool, float, str]]] = {name: [] for name in suites}
    for round_number in range(1, args.repeat + 1):
        for name in suites:
            code, output, seconds = run([godot, "--headless", "--path", ".", "--script", f"res://tests/{name}.gd"], TIME_LIMIT)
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
    if not args.filters or any(f in "l10n_check" for f in args.filters):
        code, output, seconds = run([sys.executable, "tools/l10n_check.py"], 120)
        results["l10n_check"] = [(code == 0, seconds, "" if code == 0 else output.strip().splitlines()[-1])]
        print(f"{'PASS' if code == 0 else 'FAIL'} l10n_check  {output.strip().splitlines()[-1]}", flush=True)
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
