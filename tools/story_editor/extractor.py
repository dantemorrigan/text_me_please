#!/usr/bin/env python3
"""Extracts built-in Nights 1..5 from GDScript into editor JSON format."""

from __future__ import annotations

import ast
import re
from pathlib import Path
from typing import Any


def _strip_gd_comments(text: str) -> str:
    out_lines = []
    for line in text.splitlines():
        in_str = False
        escaped = False
        cut = len(line)
        for i, ch in enumerate(line):
            if escaped:
                escaped = False
                continue
            if ch == "\\" and in_str:
                escaped = True
                continue
            if ch == '"':
                in_str = not in_str
            elif ch == "#" and not in_str:
                cut = i
                break
        out_lines.append(line[:cut])
    return "\n".join(out_lines)


def _extract_consts(gd_text: str) -> dict[str, Any]:
    consts: dict[str, Any] = {}
    for m in re.finditer(r'^const\s+([A-Z0-9_]+)\s*:=\s*(.+)$', gd_text, re.MULTILINE):
        name, raw = m.group(1), m.group(2).strip()
        if raw.startswith(("[", "{")):
            continue
        raw_clean = _strip_gd_comments(raw).strip()
        try:
            consts[name] = ast.literal_eval(raw_clean)
        except Exception:
            pass
    return consts


def _extract_block(gd_text: str, const_name: str) -> str | None:
    m = re.search(rf'^const\s+{re.escape(const_name)}\s*:=\s*([\[\{{])', gd_text, re.MULTILINE)
    if not m:
        return None
    open_ch = m.group(1)
    close_ch = "]" if open_ch == "[" else "}"
    start = m.start(1)
    depth = 0
    in_str = False
    escaped = False
    for i in range(start, len(gd_text)):
        ch = gd_text[i]
        if escaped:
            escaped = False
            continue
        if ch == "\\" and in_str:
            escaped = True
            continue
        if ch == '"':
            in_str = not in_str
            continue
        if in_str:
            continue
        if ch == open_ch:
            depth += 1
        elif ch == close_ch:
            depth -= 1
            if depth == 0:
                return gd_text[start : i + 1]
    return None


def _eval_gd_literal(block: str | None, consts: dict[str, Any]) -> Any:
    if not block:
        return None
    cleaned = _strip_gd_comments(block)
    cleaned = re.sub(r'\btrue\b', 'True', cleaned)
    cleaned = re.sub(r'\bfalse\b', 'False', cleaned)
    cleaned = re.sub(r'\bnull\b', 'None', cleaned)

    # Replace known identifier tokens outside strings
    tokens = []
    i = 0
    n = len(cleaned)
    while i < n:
        ch = cleaned[i]
        if ch == '"':
            j = i + 1
            esc = False
            while j < n:
                if esc:
                    esc = False
                elif cleaned[j] == "\\":
                    esc = True
                elif cleaned[j] == '"':
                    j += 1
                    break
                j += 1
            tokens.append(cleaned[i:j])
            i = j
        elif ch.isalpha() or ch == "_":
            j = i + 1
            while j < n and (cleaned[j].isalnum() or cleaned[j] == "_"):
                j += 1
            ident = cleaned[i:j]
            if ident in consts:
                tokens.append(repr(consts[ident]))
            else:
                tokens.append(ident)
            i = j
        else:
            tokens.append(ch)
            i += 1
    expr = "".join(tokens)
    try:
        return ast.literal_eval(expr)
    except Exception:
        return None


def _convert_questions(raw_qs: list[Any]) -> list[dict[str, Any]]:
    out = []
    for row in raw_qs or []:
        if isinstance(row, (list, tuple)) and len(row) >= 2:
            item: dict[str, Any] = {
                "prompt": str(row[0]),
                "answer": str(row[1]),
                "forward_label": str(row[2]) if len(row) >= 3 else "",
                "forward_text": str(row[3]) if len(row) >= 4 else "",
                "reveals_specialty": bool(row[4]) if len(row) >= 5 else False,
            }
            out.append(item)
    return out


def _convert_cases(raw_cases: list[dict[str, Any]], q_map: dict[str, Any]) -> list[dict[str, Any]]:
    cases = []
    for c in raw_cases or []:
        cid = str(c.get("id", ""))
        raw_q = q_map.get(cid, [])
        if isinstance(raw_q, dict):
            raw_q = list(raw_q.values())
        crew = str(c.get("crew", ""))
        if c.get("any_crew"):
            crew = "any"
        cases.append({
            "id": cid,
            "minute": int(c.get("minute", 30)),
            "name": str(c.get("name", "")),
            "avatar": str(c.get("avatar", "masculine")),
            "address": str(c.get("address", "")),
            "street": str(c.get("street", "")),
            "unit": str(c.get("unit", "")),
            "issue": str(c.get("issue", "")),
            "phone": bool(c.get("phone", False)),
            "voice": str(c.get("voice", "female" if c.get("avatar") == "feminine" else "male")),
            "crew": crew,
            "police": bool(c.get("police", False)),
            "no_crew": bool(c.get("no_crew", False)),
            "priority": str(c.get("priority", "normal")),
            "window": int(c.get("window", 0)),
            "text": str(c.get("text", "")),
            "done": str(c.get("done", "")),
            "expiry": str(c.get("expiry", "")),
            "success_resolution": str(c.get("success_resolution", "")),
            "questions": _convert_questions(raw_q),
        })
    cases.sort(key=lambda x: x["minute"])
    return cases


def extract_builtin_nights(root: Path) -> dict[int, dict[str, Any]]:
    term = root / "scenes" / "terminal"
    specs = [
        (1, "night_one.gd", "Ночь 1 — Первая смена", "_EVENTS_RU", "_RESIDENT_QUESTIONS_RU", "_BRIEFING_RU"),
        (2, "night_two.gd", "Ночь 2 — Сбой питания", "_CASES_RU", "_QUESTIONS_RU", "_TRAINING_RU"),
        (3, "night_three.gd", "Ночь 3 — Ложный курьер", "_CALLS_RU", "_QUESTIONS_NIGHT_THREE_RU", "_SAFETY_BRIEF_RU"),
        (4, "night_four.gd", "Ночь 4 — Домофон и Синий Кот", "_REQUESTS_RU", "_REQUEST_QUESTIONS_RU", "_FOURTH_BRIEF_RU"),
        (5, "night_five.gd", "Ночь 5 — Подвал и преследователь", "_N5_REQUESTS_RU", "_N5_QUESTIONS_RU", None),
    ]
    nights: dict[int, dict[str, Any]] = {}
    for shift, filename, title, cases_const, q_const, brief_const in specs:
        gd_path = term / filename
        if not gd_path.exists():
            continue
        gd = gd_path.read_text(encoding="utf-8")
        consts = _extract_consts(gd)
        raw_cases = _eval_gd_literal(_extract_block(gd, cases_const), consts) or []
        raw_qs = _eval_gd_literal(_extract_block(gd, q_const), consts) or {}
        if shift == 1:
            cat_qs = _eval_gd_literal(_extract_block(gd, "_CAT_QUESTIONS_RU"), consts) or {}
            if cat_qs:
                raw_qs["n1-cat"] = list(cat_qs.values())
        raw_brief = _eval_gd_literal(_extract_block(gd, brief_const), consts) if brief_const else []
        briefing = []
        for b in raw_brief or []:
            if isinstance(b, dict):
                briefing.append({
                    "line": str(b.get("line", "")),
                    "app": str(b.get("app", "Dispatch")),
                    "label": str(b.get("label", "")),
                    "steps": b.get("steps", []),
                })

        events: dict[str, Any] = {
            "outage": {"enabled": shift in (2, 4), "minute": int(consts.get("SCHEDULED_OUTAGE_MINUTE", 194))},
            "false_couriers": [102, 236] if shift == 5 else ([int(consts.get("COURIER_MINUTE", 226))] if shift in (3, 4) else []),
            "silhouette_knock": {"enabled": shift in (3, 4), "minute": int(consts.get("KNOCK_MINUTE", 272))},
            "basement_sleeper": {
                "enabled": shift == 5,
                "minute": int(consts.get("BASEMENT_SLEEPER_MINUTE", 178)),
                "duration": int(consts.get("BASEMENT_SLEEPER_DURATION", 34)),
            },
            "stalker": {
                "enabled": shift == 5,
                "minute": int(consts.get("STALKER_MINUTE", 292)),
                "stairs_minutes": int(consts.get("STALKER_STAIRS_MINUTES", 10)),
            },
            "camera_faults": [{"minute": 160, "camera": 1}] if shift == 1 else [],
            "debrief": {"enabled": shift != 5, "minute": 326},
        }
        personal: list[dict[str, Any]] = []
        if shift == 1:
            personal.append({"minute": 250, "sender": "Джонни", "text": "Ты на меня злишься?", "replies": []})
        elif shift == 2:
            personal.append({"minute": 346, "sender": "Неизвестный контакт", "text": "[Фото кювета]", "replies": []})
        elif shift == 4:
            personal.append({"minute": 342, "sender": "Мистер Синий Кот", "text": "На том повороте ты выключил радио. Зачем?", "replies": []})
        elif shift == 5:
            personal.append({"minute": 122, "sender": "Мистер Синий Кот", "text": "Я не отстану. Тебе всё равно придётся вспомнить.", "replies": []})
            personal.append({"minute": 268, "sender": "Мистер Синий Кот", "text": "Даже не вспомнить. Сказать вслух, что именно ты сделал.", "replies": []})

        nights[shift] = {
            "shift": shift,
            "title": title,
            "builtin": True,
            "override": False,
            "enabled": True,
            "cases": _convert_cases(raw_cases, raw_qs),
            "events": events,
            "briefing": briefing,
            "personal_messages": personal,
        }
    return nights


def extract_default_characters(nights: dict[int, dict[str, Any]]) -> list[dict[str, Any]]:
    seen: dict[str, dict[str, Any]] = {}
    for shift in sorted(nights.keys()):
        for c in nights[shift].get("cases", []):
            name = c.get("name", "").strip()
            if not name or name in seen:
                continue
            seen[name] = {
                "id": f"char-{len(seen) + 1}",
                "name": name,
                "avatar": c.get("avatar", "masculine"),
                "voice": c.get("voice", "male"),
                "address": c.get("address", ""),
                "street": c.get("street", ""),
                "unit": c.get("unit", ""),
                "notes": f"Появляется в ночи {shift}",
            }
    return list(seen.values())
