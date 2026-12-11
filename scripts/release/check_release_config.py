#!/usr/bin/env python3
"""Static release-configuration checks for WILD FRAME (runs in CI before any export).

Fails (exit 1, GitHub ``::error`` annotations) when:
  * ``config/version`` (project.godot), ``AppConfig.PROJECT_VERSION`` and the Windows
    ``application/file_version`` / ``product_version`` (export_presets.cfg) disagree;
    the exe once shipped as 0.1.0.0 while the game was 0.10.0
  * ``docs/releases/v<version>.md`` (release notes the release workflow needs) is missing
  * an export preset embeds the .pck, renames the executable, or exports without
    ``all_resources``; the Windows preset has no release console wrapper
  * the renderer override hook or persistent file logging is not configured
  * a GDExtension used by the game lacks its Windows/Linux release library
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
errors: list[str] = []


def fail(msg: str) -> None:
    errors.append(msg)


def ini_sections(text: str) -> dict[str, dict[str, str]]:
    sections: dict[str, dict[str, str]] = {}
    current = ""
    for line in text.splitlines():
        line = line.strip()
        if line.startswith("[") and line.endswith("]"):
            current = line[1:-1]
            sections.setdefault(current, {})
        elif "=" in line and not line.startswith(";"):
            key, value = line.split("=", 1)
            sections.setdefault(current, {})[key.strip()] = value.strip().strip('"')
    return sections


def main() -> int:
    project = ini_sections((ROOT / "project.godot").read_text(encoding="utf-8"))
    presets = ini_sections((ROOT / "export_presets.cfg").read_text(encoding="utf-8"))
    app_config = (ROOT / "core/app_config.gd").read_text(encoding="utf-8")

    version = project.get("application", {}).get("config/version", "")
    m = re.match(r"^(\d+)\.(\d+)\.(\d+)", version)
    if not m:
        fail(f"project.godot config/version {version!r} is not semver")
        numeric = ""
    else:
        numeric = f"{m.group(1)}.{m.group(2)}.{m.group(3)}.0"
    pv = re.search(r'const PROJECT_VERSION: String = "([^"]+)"', app_config)
    if not pv or pv.group(1) != version:
        fail(f"core/app_config.gd PROJECT_VERSION {pv.group(1) if pv else None!r} != config/version {version!r}")
    if not (ROOT / f"docs/releases/v{version}.md").is_file():
        fail(f"docs/releases/v{version}.md is missing (release notes for tag v{version})")

    app = project.get("application", {})
    if app.get("config/project_settings_override") != "user://graphics_override.cfg":
        fail("project.godot application/config/project_settings_override must be user://graphics_override.cfg (safe-renderer fallback)")
    debug = project.get("debug", {})
    if debug.get("file_logging/enable_file_logging") != "true":
        fail("project.godot debug/file_logging/enable_file_logging must be true (persistent godot.log in exports)")
    if "GraphicsSafety" not in project.get("autoload", {}):
        fail("GraphicsSafety autoload is missing")

    names = {}
    for sec, vals in presets.items():
        if re.fullmatch(r"preset\.\d+", sec):
            names[vals.get("name", "")] = sec
    for name, exe in (("Windows Desktop", "WildFrame.exe"), ("Linux", "WildFrame.x86_64")):
        sec = names.get(name)
        if not sec:
            fail(f"export preset {name!r} is missing")
            continue
        base, opts = presets[sec], presets.get(sec + ".options", {})
        if Path(base.get("export_path", "")).name != exe:
            fail(f"{name}: export_path must end in {exe} (the .pck is named after it)")
        if base.get("export_filter") != "all_resources":
            fail(f"{name}: export_filter must be all_resources")
        if opts.get("binary_format/embed_pck") != "false":
            fail(f"{name}: binary_format/embed_pck must be false (the release ships a separate .pck)")
        if name == "Windows Desktop":
            if opts.get("debug/export_console_wrapper") != "2":
                fail("Windows Desktop: debug/export_console_wrapper must be 2 (console exe in release builds)")
            for key in ("application/file_version", "application/product_version"):
                if numeric and opts.get(key) != numeric:
                    fail(f"Windows Desktop: {key} is {opts.get(key)!r}, expected {numeric!r} from config/version {version!r}")

    for ext in sorted(ROOT.glob("addons/*/**/*.gdextension")):
        text = ext.read_text(encoding="utf-8")
        for tag in ("windows.release.x86_64", "linux.release.x86_64"):
            mm = re.search(rf'^\s*{re.escape(tag)}\s*=\s*"res://([^"]+)"', text, re.M)
            if not mm:
                fail(f"{ext.relative_to(ROOT)} has no {tag} library")
            elif not (ROOT / mm.group(1)).is_file():
                fail(f"{ext.relative_to(ROOT)}: {mm.group(1)} does not exist")

    for err in errors:
        print(f"::error title=release config::{err}")
    if errors:
        print(f"FAILED: {len(errors)} release-configuration problem(s)")
        return 1
    print(f"PASSED: release configuration for v{version} (exe version {numeric})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
