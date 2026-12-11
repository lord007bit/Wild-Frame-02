#!/usr/bin/env bash
# ==============================================================================
# WILD FRAME — Stage-Gated Headless Verification Suite
# ==============================================================================
# Runs:
#   1. GDScript static conventions & module-boundary check
#   2. Godot 4.7.2 headless import / class-cache pass
#   3. Headless empty-lit-scene smoke boot (main.tscn --smoke-boot)
#   4. Headless unit & addon integration suite (res://tests/run_tests.gd)
# ==============================================================================

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

echo "[1/4] Checking GDScript conventions..."
python3 "$REPO_ROOT/.skills/wf-godot-conventions/scripts/check_gdscript_conventions.py"

GODOT_EXE="$("$REPO_ROOT/scripts/ensure_godot.sh")"
echo "[2/4] Using Godot binary: $("$GODOT_EXE" --version)"

# Ensure global script class cache & GDExtension registrations are up to date.
# The first pass on a fresh checkout builds the class cache (scripts that reference
# class_names can log parse errors until it exists); the second pass is the check.
"$GODOT_EXE" --headless --path "$REPO_ROOT" --import > /dev/null 2>&1 || true
# Import check: script/parse errors or failed imports fail the gate.
IMPORT_OUT="$("$GODOT_EXE" --headless --path "$REPO_ROOT" --import 2>&1)" || { echo "$IMPORT_OUT"; echo "[FAIL] godot --import exited non-zero." >&2; exit 1; }
echo "$IMPORT_OUT" | tail -n 5
if grep -E "SCRIPT ERROR|Parse Error|Error importing|Failed to import" <<< "$IMPORT_OUT"; then
  echo "[FAIL] Import reported errors (see above)." >&2
  exit 1
fi

echo "[3/4] Running headless main scene smoke test..."
SMOKE_OUT="$("$GODOT_EXE" --headless --path "$REPO_ROOT" -- --smoke-boot 2>&1)"
echo "$SMOKE_OUT"
if ! grep -q "booted cleanly under Godot" <<< "$SMOKE_OUT"; then
  echo "[FAIL] Main scene smoke boot did not confirm clean initialization." >&2
  exit 1
fi
if grep -E "SCRIPT ERROR|Parse Error|Failed loading resource|RENDERING DEVICE FAILURE" <<< "$SMOKE_OUT"; then
  echo "[FAIL] Smoke boot logged script/resource/rendering errors (see above)." >&2
  exit 1
fi

echo "[4/4] Running headless unit & addon verification suite..."
"$GODOT_EXE" --headless --path "$REPO_ROOT" --script res://tests/run_tests.gd
