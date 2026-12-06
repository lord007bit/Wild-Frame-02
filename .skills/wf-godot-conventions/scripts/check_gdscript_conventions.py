#!/usr/bin/env python3
"""Deterministic GDScript architecture & static-typing checker for WILD FRAME.

Enforces:
1. Explicit return types on all `func` declarations (`-> Type` or `-> void`).
2. Module boundary isolation across top-level domains (`core/` and `data/` may be
   referenced by any domain; sibling domains communicate via `Signals` + `Resource`s,
   never `res://<other_domain>/` direct preloads/loads outside `core/`, `data/`, `addons/`, `tests/`).
3. Function length cap (<= 80 non-blank, non-comment lines) per `karpathy-coder` simplicity rules.
4. No brittle `get_node("../../` upward scene-tree reaches.
"""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

PROJECT_DOMAINS = (
    "core",
    "world",
    "player",
    "wildlife",
    "photography",
    "progression",
    "ui",
    "audio",
    "save",
    "data",
    "tests",
)
SHARED_DOMAINS = {"core", "data", "addons"}
FUNC_RE = re.compile(r"^\s*(?:static\s+)?func\s+([A-Za-z0-9_]+)\s*\(([^)]*)\)\s*(->\s*[A-Za-z0-9_.\[\]]+)?\s*:")
RES_PATH_RE = re.compile(r'res://([a-z0-9_]+)/')
UPWARD_GET_NODE_RE = re.compile(r'(?:get_node|get_node_or_null)\(\s*["\']\.\./\.\./')
MAX_FUNC_BODY_LINES = 80


def check_file(path: Path, repo_root: Path) -> list[str]:
    errors: list[str] = []
    rel = path.relative_to(repo_root)
    parts = rel.parts
    if not parts or parts[0] not in PROJECT_DOMAINS:
        return errors

    owner_domain = parts[0]
    lines = path.read_text(encoding="utf-8").splitlines()

    current_func: str | None = None
    func_start_line = 0
    func_code_lines = 0

    def flush_func() -> None:
        nonlocal current_func, func_code_lines
        if current_func and func_code_lines > MAX_FUNC_BODY_LINES:
            errors.append(
                f"{rel}:{func_start_line}: func `{current_func}` has {func_code_lines} code lines "
                f"(max {MAX_FUNC_BODY_LINES}); split or simplify."
            )
        current_func = None
        func_code_lines = 0

    for idx, raw in enumerate(lines, start=1):
        stripped = raw.strip()
        if not stripped or stripped.startswith("#"):
            continue

        # Top-level declaration ends previous function tracking
        if not raw.startswith(("\t", " ")) and current_func is not None:
            flush_func()

        m_func = FUNC_RE.match(raw)
        if m_func:
            flush_func()
            fname, _params, ret_annot = m_func.groups()
            current_func = fname
            func_start_line = idx
            func_code_lines = 0
            # `_init` in GDScript cannot have a return type annotation
            if fname != "_init" and ret_annot is None:
                errors.append(f"{rel}:{idx}: func `{fname}` is missing an explicit return type (`-> void` or `-> Type`).")
            continue

        if current_func is not None:
            func_code_lines += 1

        if UPWARD_GET_NODE_RE.search(raw):
            errors.append(f"{rel}:{idx}: upward `get_node(\"../../...\")` breaks scene encapsulation; use signals or @export.")

        if owner_domain not in {"core", "tests"}:
            for m_res in RES_PATH_RE.finditer(raw):
                target_domain = m_res.group(1)
                if target_domain in PROJECT_DOMAINS and target_domain != owner_domain and target_domain not in SHARED_DOMAINS:
                    # UI is allowed to read progression/photography/world view resources ONLY via Signals/data,
                    # except bootstrap scene loaders in core/ or test suites in tests/.
                    errors.append(
                        f"{rel}:{idx}: cross-domain reference `res://{target_domain}/...` inside `{owner_domain}/`; "
                        f"route through `Signals` (`res://core/`) or shared `Resource`s (`res://data/`)."
                    )

    flush_func()
    return errors


def main() -> int:
    parser = argparse.ArgumentParser(description="Validate WILD FRAME GDScript conventions.")
    parser.add_argument("paths", nargs="*", help="Optional .gd files to check (defaults to all project domains).")
    args = parser.parse_args()

    repo_root = Path(__file__).resolve().parents[3]
    targets: list[Path] = []
    if args.paths:
        for p in args.paths:
            cand = (repo_root / p).resolve() if not Path(p).is_absolute() else Path(p).resolve()
            if cand.is_file() and cand.suffix == ".gd":
                targets.append(cand)
    else:
        for dom in PROJECT_DOMAINS:
            dom_dir = repo_root / dom
            if dom_dir.is_dir():
                targets.extend(sorted(dom_dir.rglob("*.gd")))

    all_errors: list[str] = []
    for gd_file in targets:
        all_errors.extend(check_file(gd_file, repo_root))

    if all_errors:
        for err in all_errors:
            print(f"[FAIL] {err}", file=sys.stderr)
        print(f"\nGDScript conventions check FAILED ({len(all_errors)} violation(s) across {len(targets)} file(s)).", file=sys.stderr)
        return 1

    print(f"[OK] GDScript conventions verified ({len(targets)} project .gd file(s), 0 violations).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
