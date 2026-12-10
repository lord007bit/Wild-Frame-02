#!/usr/bin/env python3
"""Judge a WILD FRAME smoke-boot log (exported build, headless or rendered).

Usage: analyze_smoke_log.py <log.txt> --label "linux headless" [--max-errors 40]

The build fails (exit 1, ``::error`` annotations) when the log:
  * lacks the game scene's "booted cleanly" line (the run never reached the reserve)
  * contains a fatal pattern: script/parse errors, missing or unloadable resources,
    shader compile errors, rendering-device resource failures (the Vulkan ``VkResult``
    flood that preceded the reported Windows crash), meshes without tangents for the
    foliage shader, or a crash backtrace
  * has more than ``--max-errors`` ``ERROR:`` lines in total (an error flood)
Every distinct ERROR / WARNING message is summarised with its count.
"""
from __future__ import annotations

import argparse
import collections
import re
import sys
from pathlib import Path

CLEAN_BOOT = "booted cleanly under Godot"
FATAL_PATTERNS: list[tuple[str, str]] = [
    (r"SCRIPT ERROR", "GDScript runtime error"),
    (r"Parse Error", "GDScript parse error"),
    (r"Failed loading resource", "resource failed to load from the .pck"),
    (r"No loader found for resource", "resource type missing from the export"),
    (r"Resource file not found", "resource missing from the .pck"),
    (r"Cannot open file 'res://", "file missing from the .pck"),
    (r"Failed to instantiate", "scene failed to instantiate"),
    (r"SHADER ERROR", "shader failed to compile"),
    (r"RENDERING DEVICE FAILURE", "GPU resource creation failed"),
    (r"VkResult error", "Vulkan resource creation failed"),
    (r"requires tangents with a mesh", "mesh without tangents drawn with the foliage shader"),
    (r"Program crashed with signal|CrashHandlerException|Segmentation fault", "crash"),
]


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("log", type=Path)
    ap.add_argument("--label", default="smoke")
    ap.add_argument("--max-errors", type=int, default=40)
    ap.add_argument("--allow-crash", action="store_true",
                    help="judge a run that is expected to die in the driver: skip the crash and clean-boot checks")
    ap.add_argument("--require", action="append", default=[], help="regex the log must contain")
    ap.add_argument("--trace", type=Path, default=None, help="wildframe_trace.log to quote on failure")
    args = ap.parse_args()
    text = args.log.read_text(encoding="utf-8", errors="replace")
    lines = text.splitlines()
    problems: list[str] = []

    if CLEAN_BOOT not in text and not args.allow_crash:
        problems.append("no clean-boot line: the game scene never finished building")
    for pattern in args.require:
        if not re.search(pattern, text):
            problems.append(f"required line missing: {pattern}")

    for pattern, meaning in FATAL_PATTERNS:
        if args.allow_crash and meaning == "crash":
            continue
        hits = [ln.strip() for ln in lines if re.search(pattern, ln)]
        if hits:
            problems.append(f"{meaning}: {len(hits)}x, first: {hits[0][:300]}")

    errors = collections.Counter(ln.strip()[:240] for ln in lines if ln.lstrip().startswith("ERROR:"))
    warnings = collections.Counter(ln.strip()[:240] for ln in lines if ln.lstrip().startswith("WARNING:"))
    total_errors = sum(errors.values())
    for msg, n in errors.most_common(15):
        print(f"::warning title={args.label} engine error ({n}x)::{msg}")
    for msg, n in warnings.most_common(10):
        print(f"{n:5d}x {msg}")
    if total_errors > args.max_errors:
        problems.append(f"{total_errors} ERROR lines (limit {args.max_errors}): engine error flood")

    for p in problems:
        print(f"::error title={args.label}::{p}")
    clean = next((ln for ln in lines if CLEAN_BOOT in ln), "no clean-boot line (crash allowed)")
    if problems:
        _print_tail(f"{args.label} log tail", lines)
        if args.trace is not None and args.trace.is_file():
            trace = args.trace.read_text(encoding="utf-8", errors="replace").splitlines()
            _print_tail(f"{args.label} trace tail", trace)
        print(f"FAILED ({args.label}): {len(problems)} problem(s), {total_errors} ERROR lines")
        return 1
    print(f"::notice title={args.label}::{clean.strip()} ({total_errors} ERROR lines, {sum(warnings.values())} warnings)")
    return 0


def _escape(text: str) -> str:
    return text.replace("%", "%25").replace("\r", "%0D").replace("\n", "%0A")


def _print_tail(title: str, lines: list[str], count: int = 70) -> None:
    """Quote the end of a log as one annotation: Actions log downloads are not always
    reachable, but annotations are, so the failure context travels with them."""
    kept: list[str] = []
    skip_at = False
    for ln in lines:
        if "requires tangents with a mesh" in ln:
            skip_at = True
            continue
        if skip_at and ln.lstrip().startswith("at:"):
            skip_at = False
            continue
        skip_at = False
        if ln.strip():
            kept.append(ln.rstrip()[:220])
    tail = kept[-count:]
    print(f"::notice title={title}::{_escape(chr(10).join(tail))}")


if __name__ == "__main__":
    sys.exit(main())
