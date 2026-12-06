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

# Ensure global script class cache & GDExtension registrations are up to date
"$GODOT_EXE" --headless --path "$REPO_ROOT" --import

echo "[3/4] Running headless bootstrap scene smoke test..."
SMOKE_OUT="$("$GODOT_EXE" --headless --path "$REPO_ROOT" -- --smoke-boot 2>&1)"
echo "$SMOKE_OUT"
if ! grep -q "\[MainBootstrap\] Lit scene booted cleanly" <<< "$SMOKE_OUT"; then
  echo "[FAIL] Bootstrap scene smoke boot did not confirm clean initialization." >&2
  exit 1
fi

echo "[4/4] Running headless unit & addon verification suite..."
"$GODOT_EXE" --headless --path "$REPO_ROOT" --script res://tests/run_tests.gd
