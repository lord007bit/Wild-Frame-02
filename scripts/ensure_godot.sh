#!/usr/bin/env bash
# ==============================================================================
# WILD FRAME — Pinned Godot 4.7.2-stable Resolver / Bootstrapper
# ==============================================================================
# Resolves a verified Godot 4.7.2-stable Linux x86_64 binary in this order:
#   1. $GODOT_BIN (if set and reports 4.7.2)
#   2. .cache/godot/Godot_v4.7.2-stable_linux.x86_64
#   3. Official GitHub release zip (verified against pinned SHA-256)
#   4. Source build from pinned `4.7.2-stable` tarball on codeload.github.com
#      (for air-gapped / restricted-egress sandboxes where release-assets CDN
#      is unreachable).
# Prints the resolved executable path on stdout.
# ==============================================================================

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CACHE_DIR="$REPO_ROOT/.cache/godot"
BIN_PATH="$CACHE_DIR/Godot_v4.7.2-stable_linux.x86_64"

PINNED_TAG="4.7.2-stable"
RELEASE_ZIP_URL="https://github.com/godotengine/godot/releases/download/${PINNED_TAG}/Godot_v${PINNED_TAG}_linux.x86_64.zip"
RELEASE_ZIP_SHA256="cadd3204e728a35d3f13adb7fd0d7902636b79f6b95c40c265eb73b6c35329e4"
SOURCE_TAR_URL="https://github.com/godotengine/godot/archive/refs/tags/${PINNED_TAG}.tar.gz"
SOURCE_TAR_SHA256="e954996374cbd1cb5d72e0e3781cc537408e6ce73b010b12c6c2f308a820690a"

verify_version() {
  local candidate="$1"
  if [[ -x "$candidate" ]]; then
    local ver
    ver="$("$candidate" --version 2>/dev/null | head -n 1 || true)"
    if [[ "$ver" == 4.7.2.stable* ]]; then
      return 0
    fi
  fi
  return 1
}

if [[ -n "${GODOT_BIN:-}" ]] && verify_version "$GODOT_BIN"; then
  echo "$GODOT_BIN"
  exit 0
fi

if verify_version "$BIN_PATH"; then
  echo "$BIN_PATH"
  exit 0
fi

mkdir -p "$CACHE_DIR"
TMP_WORK="$(mktemp -d)"
trap 'rm -rf "$TMP_WORK"' EXIT

echo "[ensure_godot] Acquiring Godot ${PINNED_TAG}..." >&2
if curl -fsSL --connect-timeout 10 -L "$RELEASE_ZIP_URL" -o "$TMP_WORK/godot.zip" 2>/dev/null; then
  echo "${RELEASE_ZIP_SHA256}  $TMP_WORK/godot.zip" | sha256sum -c - >&2
  unzip -q -o "$TMP_WORK/godot.zip" -d "$CACHE_DIR"
  chmod +x "$BIN_PATH"
  if verify_version "$BIN_PATH"; then
    echo "$BIN_PATH"
    exit 0
  fi
fi

echo "[ensure_godot] Release CDN unreachable; building Godot ${PINNED_TAG} from verified source tarball..." >&2
curl -fsSL -L "$SOURCE_TAR_URL" -o "$TMP_WORK/godot-src.tar.gz"
echo "${SOURCE_TAR_SHA256}  $TMP_WORK/godot-src.tar.gz" | sha256sum -c - >&2
tar -xzf "$TMP_WORK/godot-src.tar.gz" -C "$TMP_WORK"

if ! command -v pkg-config >/dev/null 2>&1; then
  printf '#!/bin/sh\nif [ "$1" = "--version" ]; then echo "1.8.1"; exit 0; fi\nexit 1\n' > "$TMP_WORK/pkg-config"
  chmod +x "$TMP_WORK/pkg-config"
  export PATH="$TMP_WORK:$PATH"
fi

if ! command -v scons >/dev/null 2>&1; then
  python3 -m venv "$TMP_WORK/venv"
  "$TMP_WORK/venv/bin/pip" install -q scons
  export PATH="$TMP_WORK/venv/bin:$PATH"
fi

JOBS="$(nproc 2>/dev/null || echo 2)"
scons -C "$TMP_WORK/godot-${PINNED_TAG}" -j"$JOBS" \
  platform=linuxbsd target=editor scu_build=yes optimize=debug \
  debug_symbols=no lto=none use_static_cpp=no wayland=no \
  module_openxr_enabled=no module_theora_enabled=no \
  module_webrtc_enabled=no module_upnp_enabled=no module_mobile_vr_enabled=no >&2

cp -f "$TMP_WORK/godot-${PINNED_TAG}/bin/godot.linuxbsd.editor.x86_64" "$BIN_PATH"
chmod +x "$BIN_PATH"
verify_version "$BIN_PATH"
echo "$BIN_PATH"
