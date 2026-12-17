#!/usr/bin/env python3
"""
Safe offline Ollama helper for Deus Ex Code (uses HTTP probe only; never auto-starts daemon).

Hardware reminder (AMD A6 PRO-7400B / 7 GB RAM):
  Keep Godot Editor and Blender closed while running local LLM inference.
"""

from __future__ import annotations

import argparse
import json
import sys
import urllib.error
import urllib.request
from pathlib import Path
from typing import Any

OLLAMA_BASE = "http://127.0.0.1:11434"
DEFAULT_MODEL = "qwen2.5-coder:3b"


def _http_json(
    url: str, payload: dict[str, Any] | None = None, timeout: float = 3.0
) -> dict[str, Any]:
    data = None
    headers = {}
    if payload is not None:
        data = json.dumps(payload).encode("utf-8")
        headers["Content-Type"] = "application/json"
    req = urllib.request.Request(url, data=data, headers=headers)
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        return json.loads(resp.read().decode("utf-8"))


def _probe_models(timeout: float = 3.0) -> tuple[bool, list[str], str]:
    try:
        res = _http_json(f"{OLLAMA_BASE}/api/tags", timeout=timeout)
        names = [str(m.get("name", "")) for m in res.get("models", []) if m.get("name")]
        return True, names, ""
    except (urllib.error.URLError, TimeoutError, OSError) as exc:
        return False, [], str(exc)


def cmd_check(_args: argparse.Namespace) -> int:
    print(
        "NOTE (Hardware Guard): Close Godot/Blender before local LLM inference on 7 GB RAM."
    )
    ok, models, err = _probe_models(timeout=3.0)
    if not ok:
        print(
            f"Ollama daemon is offline at {OLLAMA_BASE} ({err}). "
            "Start Ollama manually only when needed."
        )
        return 0
    print(f"Ollama online at {OLLAMA_BASE}. Installed models: {', '.join(models) or 'none'}")
    return 0


def _generate(model: str, prompt: str) -> int:
    print(
        "NOTE (Hardware Guard): Running local LLM inference; ensure Godot/Blender are closed."
    )
    ok, models, err = _probe_models(timeout=3.0)
    if not ok:
        print(
            f"ERROR: Ollama is not running at {OLLAMA_BASE} ({err}). Start it manually first.",
            file=sys.stderr,
        )
        return 1
    if models and model not in models:
        print(f"WARNING: Model '{model}' not listed in {models}", file=sys.stderr)
    res = _http_json(
        f"{OLLAMA_BASE}/api/generate",
        payload={"model": model, "prompt": prompt, "stream": False},
        timeout=120.0,
    )
    print(res.get("response", "").strip())
    return 0


def cmd_audit_json(args: argparse.Namespace) -> int:
    p = Path(args.file)
    if not p.exists():
        print(f"ERROR: File not found: {p}", file=sys.stderr)
        return 1
    raw = p.read_text(encoding="utf-8")[:6000]
    prompt = (
        "Review this Godot game JSON data for missing fields, typos, balance outliers, "
        "or schema inconsistencies. Be concise and list bullet points only:\n\n"
        f"{raw}"
    )
    return _generate(args.model, prompt)


def cmd_draft_flashpoint(args: argparse.Namespace) -> int:
    prompt = (
        f"Draft 2 short non-violent Cyber-Olympics diplomatic flashpoint events between "
        f"factions [{args.factions}] in language '{args.lang}'. "
        "Output clean JSON array with keys: title, summary, accept_delta, reject_delta."
    )
    return _generate(args.model, prompt)


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        description="Safe offline Ollama assistant for Deus Ex Code"
    )
    sub = parser.add_subparsers(dest="command", required=True)

    p_check = sub.add_parser("check", help="Probe local Ollama API without starting daemon")
    p_check.set_defaults(func=cmd_check)

    p_audit = sub.add_parser("audit-json", help="Review a JSON data file via local LLM")
    p_audit.add_argument("--file", required=True)
    p_audit.add_argument("--model", default=DEFAULT_MODEL)
    p_audit.set_defaults(func=cmd_audit_json)

    p_fp = sub.add_parser("draft-flashpoint", help="Draft diplomatic flashpoint JSON")
    p_fp.add_argument("--factions", default="deus,oracle")
    p_fp.add_argument("--lang", default="ar")
    p_fp.add_argument("--model", default=DEFAULT_MODEL)
    p_fp.set_defaults(func=cmd_draft_flashpoint)
    return parser


def main() -> int:
    parser = build_parser()
    args = parser.parse_args()
    return int(args.func(args))


if __name__ == "__main__":
    sys.exit(main())
