#!/usr/bin/env bash
# Configures Git to use the tracked .githooks directory for pre-commit checks.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
chmod +x "$REPO_ROOT/.githooks/pre-commit" \
         "$REPO_ROOT/.skills/karpathy-coder/hooks/karpathy-gate.sh" \
         "$REPO_ROOT/.skills/wf-godot-conventions/scripts/check_gdscript_conventions.py"
git -C "$REPO_ROOT" config core.hooksPath .githooks
echo "[OK] Git hooks path set to .githooks (karpathy-coder + wf-godot-conventions active)."
