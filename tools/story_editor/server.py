#!/usr/bin/env python3
"""Local GUI Story Editor server for Text Me Please (zero external dependencies)."""

from __future__ import annotations

import json
import os
import socket
import subprocess
import sys
import threading
import webbrowser
from http import HTTPStatus
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from typing import Any
from urllib.parse import urlparse

EDITOR_DIR = Path(__file__).resolve().parent
PROJECT_ROOT = EDITOR_DIR.parent.parent
DATA_DIR = PROJECT_ROOT / "data" / "story"
NIGHTS_DIR = DATA_DIR / "nights"
CHARACTERS_PATH = DATA_DIR / "characters.json"

sys.path.insert(0, str(EDITOR_DIR))
from extractor import extract_builtin_nights, extract_default_characters  # noqa: E402


def _ensure_dirs() -> None:
    NIGHTS_DIR.mkdir(parents=True, exist_ok=True)


def _load_all_nights() -> dict[int, dict[str, Any]]:
    _ensure_dirs()
    nights = extract_builtin_nights(PROJECT_ROOT)
    for path in sorted(NIGHTS_DIR.glob("night_*.json")):
        stem = path.stem.removeprefix("night_")
        if not stem.isdigit():
            continue
        shift = int(stem)
        try:
            saved = json.loads(path.read_text(encoding="utf-8"))
        except Exception:
            continue
        if not isinstance(saved, dict):
            continue
        saved["shift"] = shift
        saved["builtin"] = shift <= 5
        if shift <= 5:
            saved["override"] = bool(saved.get("override", True))
        else:
            saved["override"] = False
        nights[shift] = saved
    return nights


def _load_characters(nights: dict[int, dict[str, Any]]) -> list[dict[str, Any]]:
    _ensure_dirs()
    if CHARACTERS_PATH.exists():
        try:
            data = json.loads(CHARACTERS_PATH.read_text(encoding="utf-8"))
            if isinstance(data, list):
                return data
        except Exception:
            pass
    chars = extract_default_characters(nights)
    CHARACTERS_PATH.write_text(json.dumps(chars, ensure_ascii=False, indent=2), encoding="utf-8")
    return chars


def _collect_addresses(nights: dict[int, dict[str, Any]], characters: list[dict[str, Any]]) -> list[dict[str, str]]:
    seen: dict[str, dict[str, str]] = {}
    for n in nights.values():
        for c in n.get("cases", []):
            aid = str(c.get("address", "")).strip()
            street = str(c.get("street", "")).strip()
            if aid and aid not in seen:
                seen[aid] = {"address": aid, "street": street}
    for ch in characters:
        aid = str(ch.get("address", "")).strip()
        street = str(ch.get("street", "")).strip()
        if aid and aid not in seen:
            seen[aid] = {"address": aid, "street": street}
    return sorted(seen.values(), key=lambda x: x["street"] or x["address"])


def _validate_night(night: dict[str, Any]) -> list[dict[str, str]]:
    issues: list[dict[str, str]] = []
    shift = night.get("shift", "?")
    cases = night.get("cases", [])
    seen_ids: set[str] = set()
    if not cases:
        issues.append({"level": "warn", "text": f"Ночь {shift}: нет ни одной заявки."})
    for idx, c in enumerate(cases):
        cid = str(c.get("id", "")).strip()
        name = str(c.get("name", "")).strip() or f"Заявка #{idx + 1}"
        minute = int(c.get("minute", 0))
        if not cid:
            issues.append({"level": "error", "text": f"{name}: пустой ID заявки."})
        elif cid in seen_ids:
            issues.append({"level": "error", "text": f"{name}: дублирующийся ID «{cid}»."})
        seen_ids.add(cid)
        if not str(c.get("text", "")).strip():
            issues.append({"level": "error", "text": f"{name}: не заполнена первая реплика."})
        if not str(c.get("street", "")).strip() or not str(c.get("address", "")).strip():
            issues.append({"level": "warn", "text": f"{name}: не указан адрес или ID адреса."})
        if minute < 0 or minute > 350:
            issues.append({"level": "error", "text": f"{name}: время {minute} мин вне смены (0..350)."})
        needs_crew = not bool(c.get("no_crew", False)) and bool(c.get("crew", ""))
        if needs_crew and minute > 310:
            issues.append({"level": "warn", "text": f"{name}: приходит слишком поздно ({minute} мин), бригада может не успеть до 5:24 AM."})
        if c.get("priority") == "urgent":
            window = int(c.get("window", 0))
            if window <= 0:
                issues.append({"level": "warn", "text": f"{name}: срочная заявка без окна дедлайна (window > 0)."})
            elif window < 30:
                issues.append({"level": "warn", "text": f"{name}: очень короткий дедлайн ({window} мин)."})
            if needs_crew and minute + window > 324:
                issues.append({"level": "info", "text": f"{name}: дедлайн обрежется до 5:24 AM из-за времени работы бригады."})
    return issues


def _default_new_night(shift: int) -> dict[str, Any]:
    return {
        "shift": shift,
        "title": f"Ночь {shift} — Новая смена",
        "builtin": False,
        "override": False,
        "enabled": True,
        "cases": [
            {
                "id": f"n{shift}-case-1",
                "minute": 30,
                "name": "Новый жилец",
                "avatar": "masculine",
                "address": "maple-14",
                "street": "Мейпл-стрит, 14",
                "unit": "Квартира 1",
                "issue": "Описание проблемы",
                "phone": False,
                "voice": "male",
                "crew": "Electric 01",
                "police": False,
                "no_crew": False,
                "priority": "normal",
                "window": 0,
                "text": "Здравствуйте, на Мейпл-стрит, 14 пропал свет в подъезде.",
                "done": "Спасибо, свет снова есть.",
                "expiry": "",
                "success_resolution": "",
                "questions": [
                    {
                        "prompt": "В квартирах свет есть?",
                        "answer": "Да, пропал только на лестничной клетке.",
                        "forward_label": "Передать, где нет света",
                        "forward_text": "Света нет только на лестничной клетке, в квартирах питание есть.",
                        "reveals_specialty": True,
                    }
                ],
            }
        ],
        "events": {
            "outage": {"enabled": False, "minute": 190},
            "false_couriers": [],
            "silhouette_knock": {"enabled": False, "minute": 270},
            "basement_sleeper": {"enabled": False, "minute": 175, "duration": 34},
            "stalker": {"enabled": False, "minute": 290, "stairs_minutes": 10},
            "camera_faults": [],
            "debrief": {"enabled": False, "minute": 326},
        },
        "briefing": [],
        "personal_messages": [],
    }


def _find_godot() -> str | None:
    candidates = [
        "/Applications/Godot.app/Contents/MacOS/Godot",
        "/Applications/Godot_mono.app/Contents/MacOS/Godot",
    ]
    for path in candidates:
        if os.path.isfile(path) and os.access(path, os.X_OK):
            return path
    return None


class EditorHandler(BaseHTTPRequestHandler):
    def log_message(self, fmt: str, *args: Any) -> None:
        pass

    def _send_json(self, payload: Any, status: int = HTTPStatus.OK) -> None:
        body = json.dumps(payload, ensure_ascii=False).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(body)

    def _send_file(self, path: Path, content_type: str) -> None:
        if not path.exists():
            self.send_error(HTTPStatus.NOT_FOUND)
            return
        body = path.read_bytes()
        self.send_response(HTTPStatus.OK)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(body)

    def _read_json(self) -> Any:
        length = int(self.headers.get("Content-Length", "0"))
        raw = self.rfile.read(length) if length > 0 else b"{}"
        return json.loads(raw.decode("utf-8"))

    def do_GET(self) -> None:
        parsed = urlparse(self.path)
        if parsed.path in ("/", "/index.html"):
            self._send_file(EDITOR_DIR / "index.html", "text/html; charset=utf-8")
        elif parsed.path == "/styles.css":
            self._send_file(EDITOR_DIR / "styles.css", "text/css; charset=utf-8")
        elif parsed.path == "/app.js":
            self._send_file(EDITOR_DIR / "app.js", "application/javascript; charset=utf-8")
        elif parsed.path == "/api/state":
            nights = _load_all_nights()
            characters = _load_characters(nights)
            addresses = _collect_addresses(nights, characters)
            self._send_json({
                "nights": [nights[k] for k in sorted(nights.keys())],
                "characters": characters,
                "addresses": addresses,
                "godot_available": _find_godot() is not None,
                "project_root": str(PROJECT_ROOT),
            })
        else:
            self.send_error(HTTPStatus.NOT_FOUND)

    def do_POST(self) -> None:
        parsed = urlparse(self.path)
        if parsed.path == "/api/nights/new":
            body = self._read_json()
            nights = _load_all_nights()
            next_shift = max(nights.keys(), default=5) + 1
            clone_from = body.get("clone_from")
            if clone_from is not None and int(clone_from) in nights:
                new_night = json.loads(json.dumps(nights[int(clone_from)]))
                new_night["shift"] = next_shift
                new_night["title"] = f"Ночь {next_shift} (копия ночи {clone_from})"
                new_night["builtin"] = False
                new_night["override"] = False
                for idx, c in enumerate(new_night.get("cases", [])):
                    c["id"] = f"n{next_shift}-case-{idx + 1}"
            else:
                new_night = _default_new_night(next_shift)
            _ensure_dirs()
            (NIGHTS_DIR / f"night_{next_shift}.json").write_text(
                json.dumps(new_night, ensure_ascii=False, indent=2), encoding="utf-8"
            )
            self._send_json({"ok": True, "night": new_night})
            return

        if parsed.path.startswith("/api/nights/"):
            shift_str = parsed.path.removeprefix("/api/nights/").strip("/")
            if not shift_str.isdigit():
                self._send_json({"ok": False, "error": "Invalid shift"}, HTTPStatus.BAD_REQUEST)
                return
            shift = int(shift_str)
            night = self._read_json()
            night["shift"] = shift
            night["builtin"] = shift <= 5
            if shift <= 5:
                night["override"] = True
            else:
                night["override"] = False
                night["enabled"] = bool(night.get("enabled", True))
            _ensure_dirs()
            (NIGHTS_DIR / f"night_{shift}.json").write_text(
                json.dumps(night, ensure_ascii=False, indent=2), encoding="utf-8"
            )
            self._send_json({"ok": True, "night": night, "issues": _validate_night(night)})
            return

        if parsed.path == "/api/characters":
            chars = self._read_json()
            if not isinstance(chars, list):
                self._send_json({"ok": False, "error": "Expected array"}, HTTPStatus.BAD_REQUEST)
                return
            _ensure_dirs()
            CHARACTERS_PATH.write_text(json.dumps(chars, ensure_ascii=False, indent=2), encoding="utf-8")
            self._send_json({"ok": True, "count": len(chars)})
            return

        if parsed.path == "/api/validate":
            body = self._read_json()
            if isinstance(body, dict) and "cases" in body:
                self._send_json({"ok": True, "issues": _validate_night(body)})
            else:
                nights = _load_all_nights()
                all_issues = []
                for k in sorted(nights.keys()):
                    all_issues.extend(_validate_night(nights[k]))
                self._send_json({"ok": True, "issues": all_issues})
            return

        if parsed.path == "/api/launch-game":
            godot = _find_godot()
            if not godot:
                self._send_json({"ok": False, "error": "Godot не найден в /Applications/Godot.app"}, HTTPStatus.NOT_FOUND)
                return
            subprocess.Popen(
                [godot, "--path", str(PROJECT_ROOT)],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                start_new_session=True,
            )
            self._send_json({"ok": True})
            return

        self.send_error(HTTPStatus.NOT_FOUND)

    def do_DELETE(self) -> None:
        parsed = urlparse(self.path)
        if parsed.path.startswith("/api/nights/"):
            shift_str = parsed.path.removeprefix("/api/nights/").strip("/")
            if not shift_str.isdigit():
                self._send_json({"ok": False, "error": "Invalid shift"}, HTTPStatus.BAD_REQUEST)
                return
            shift = int(shift_str)
            target = NIGHTS_DIR / f"night_{shift}.json"
            if target.exists():
                target.unlink()
            nights = _load_all_nights()
            self._send_json({"ok": True, "reset": shift <= 5, "night": nights.get(shift)})
            return
        self.send_error(HTTPStatus.NOT_FOUND)


def _pick_port(start: int = 8765) -> int:
    for port in range(start, start + 30):
        with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
            if s.connect_ex(("127.0.0.1", port)) != 0:
                return port
    return start


def main() -> None:
    port = _pick_port(int(os.environ.get("STORY_EDITOR_PORT", "8765")))
    url = f"http://127.0.0.1:{port}"
    server = ThreadingHTTPServer(("127.0.0.1", port), EditorHandler)
    print(f"Text Me Please — Редактор ночей запущен: {url}")
    print("Закрой это окно или нажми Ctrl+C, чтобы остановить редактор.")
    if "--no-browser" not in sys.argv:
        threading.Timer(0.4, lambda: webbrowser.open(url)).start()
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()


if __name__ == "__main__":
    main()
