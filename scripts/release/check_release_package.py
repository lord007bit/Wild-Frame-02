#!/usr/bin/env python3
"""Validate a WILD FRAME release archive against its expected-files manifest.

Usage:
  check_release_package.py <archive.zip|archive.tar.gz> <manifest.txt> [--version 0.10.1]

Checks (each failure prints a GitHub ``::error`` annotation and the script exits 1):
  * every manifest path exists at the archive root (flat layout; Godot looks for
    ``<exe>.pck`` and the GDExtension libraries next to the executable)
  * every file is at least ``min_bytes`` large (catches empty or stub exports)
  * the ``.pck`` base name matches the executable base name
  * with ``--version`` on a Windows zip: the FileVersion / ProductVersion resources of
    ``WildFrame.exe`` equal ``<major>.<minor>.<patch>.0`` (requires ``pefile``; skipped
    with a warning when it is not installed)
Extra files are listed as notices, not errors.
"""
from __future__ import annotations

import argparse
import re
import sys
import tarfile
import zipfile
from pathlib import Path


def read_manifest(path: Path) -> list[tuple[str, int]]:
    entries: list[tuple[str, int]] = []
    for raw in path.read_text(encoding="utf-8").splitlines():
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        m = re.match(r"^(.*\S)\s+(\d+)$", line)
        if not m:
            raise SystemExit(f"bad manifest line: {raw!r}")
        entries.append((m.group(1), int(m.group(2))))
    return entries


def list_archive(path: Path) -> dict[str, int]:
    files: dict[str, int] = {}
    if path.suffix == ".zip":
        with zipfile.ZipFile(path) as zf:
            for info in zf.infolist():
                if not info.is_dir():
                    files[info.filename.lstrip("./")] = info.file_size
    else:
        with tarfile.open(path) as tf:
            for member in tf.getmembers():
                if member.isfile():
                    files[member.name.removeprefix("./")] = member.size
    return files


def read_member(path: Path, name: str) -> bytes:
    with zipfile.ZipFile(path) as zf:
        return zf.read(name)


def expected_file_version(version: str) -> str:
    m = re.match(r"^(\d+)\.(\d+)\.(\d+)", version)
    if not m:
        raise SystemExit(f"cannot derive a numeric file version from {version!r}")
    return f"{m.group(1)}.{m.group(2)}.{m.group(3)}.0"


def pe_versions(data: bytes) -> dict[str, str]:
    import pefile  # type: ignore[import-not-found]

    pe = pefile.PE(data=data, fast_load=False)
    out: dict[str, str] = {}
    for file_info in getattr(pe, "FileInfo", []) or []:
        for entry in file_info:
            for table in getattr(entry, "StringTable", []) or []:
                for key, value in table.entries.items():
                    out[key.decode(errors="replace")] = value.decode(errors="replace")
    return out


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("archive", type=Path)
    ap.add_argument("manifest", type=Path)
    ap.add_argument("--version", default="")
    args = ap.parse_args()

    files = list_archive(args.archive)
    errors: list[str] = []
    for rel, min_bytes in read_manifest(args.manifest):
        if rel not in files:
            nested = [f for f in files if f.endswith("/" + rel)]
            hint = f" (found nested at {nested[0]}; files must sit next to the executable)" if nested else ""
            errors.append(f"{rel} is missing from {args.archive.name}{hint}")
        elif files[rel] < min_bytes:
            errors.append(f"{rel} is {files[rel]} bytes, expected at least {min_bytes}")
        else:
            print(f"ok   {rel:<50} {files[rel]:>12} bytes")

    exes = [f for f in files if "/" not in f and (f.endswith(".exe") and not f.endswith(".console.exe") or f.endswith(".x86_64"))]
    pcks = [f for f in files if "/" not in f and f.endswith(".pck")]
    for exe in exes:
        base = exe.rsplit(".", 1)[0]
        if f"{base}.pck" not in pcks:
            errors.append(f"{exe} has no matching {base}.pck next to it (found: {pcks})")

    expected_names = {rel for rel, _ in read_manifest(args.manifest)}
    for extra in sorted(set(files) - expected_names):
        print(f"::notice title=release package::extra file {extra}")

    if args.version and args.archive.suffix == ".zip" and "WildFrame.exe" in files:
        want = expected_file_version(args.version)
        try:
            versions = pe_versions(read_member(args.archive, "WildFrame.exe"))
        except ImportError:
            print("::warning title=release package::pefile not installed; exe version not checked")
            versions = {}
        for key in ("FileVersion", "ProductVersion"):
            if versions and versions.get(key) != want:
                errors.append(f"WildFrame.exe {key} is {versions.get(key)!r}, expected {want!r} (export_presets.cfg application/{key.lower().replace('version', '_version')})")
            elif versions:
                print(f"ok   WildFrame.exe {key} = {versions[key]}")

    for err in errors:
        print(f"::error title=release package::{err}")
    if errors:
        print(f"FAILED: {len(errors)} problem(s) in {args.archive.name}")
        return 1
    print(f"PASSED: {args.archive.name} matches {args.manifest.name}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
