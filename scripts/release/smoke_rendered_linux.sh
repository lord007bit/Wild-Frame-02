#!/usr/bin/env bash
# Rendered smoke test of the exported Linux build on a virtual display (Xvfb + Mesa:
# llvmpipe for OpenGL, lavapipe for Vulkan). Unlike the --headless smoke (dummy
# renderer), this compiles every shader and allocates real GPU buffers, textures and
# render targets for the menu, the loading screen and the reserve, which is where the
# reported Windows crash happened.
#
# Usage: smoke_rendered_linux.sh <WildFrame-*-linux-x86_64.tar.gz> <gl_compatibility|forward_plus> [frames]
set -uo pipefail
ARCHIVE="$1"
METHOD="$2"
FRAMES="${3:-60}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORK="$(mktemp -d)"
tar -xzf "$ARCHIVE" -C "$WORK"
chmod +x "$WORK/WildFrame.x86_64"
export LIBGL_ALWAYS_SOFTWARE=1
export XDG_DATA_HOME="$WORK/userdata"
LOG="$PWD/smoke_rendered_${METHOD}.log"
(
  cd "$WORK"
  timeout 1500 xvfb-run -a -s "-screen 0 1280x720x24" \
    ./WildFrame.x86_64 --rendering-method "$METHOD" --audio-driver Dummy \
    --resolution 960x540 -- --smoke-boot "--smoke-frames=$FRAMES" --no-graphics-fallback
) > "$LOG" 2>&1
rc=$?
tail -n 60 "$LOG"
echo "exit code: $rc"
mkdir -p "$PWD/smoke_logs_${METHOD}"
cp -r "$XDG_DATA_HOME"/godot/app_userdata/*/logs/. "$PWD/smoke_logs_${METHOD}/" 2>/dev/null || true
python3 "$HERE/analyze_smoke_log.py" "$LOG" --label "linux rendered ${METHOD}" --max-errors 40 \
  --trace "$PWD/smoke_logs_${METHOD}/wildframe_trace.log"
