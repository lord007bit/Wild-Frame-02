#!/usr/bin/env bash
# Rendered smoke test of the exported Linux build on a virtual display (Xvfb + Mesa:
# llvmpipe for OpenGL, lavapipe for Vulkan). Unlike the --headless smoke (dummy
# renderer), this compiles every shader and allocates real GPU buffers, textures and
# render targets for the menu, the loading screen and the reserve, which is where the
# reported Windows crash happened.
#
# Usage: smoke_rendered_linux.sh <WildFrame-*-linux-x86_64.tar.gz> <gl_compatibility|forward_plus> [frames]
#
# gl_compatibility: the safe renderer must load the reserve and render cleanly.
#
# forward_plus: launched like a double-click (the project default renderer, automatic
# fallback on). It passes when the reserve renders cleanly on Vulkan. If the Vulkan
# driver kills the process instead (lavapipe crashes inside Mesa's LLVM JIT on the
# first reserve frame), the player-facing recovery is checked end to end instead:
#   launch 1  no script errors or Vulkan resource errors before the driver crash
#   launch 2  finds the crash sentinel and writes user://graphics_override.cfg
#   launch 3  a plain launch again comes up on OpenGL and renders the reserve cleanly
# Any other failure fails the release.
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
USERDIR="$XDG_DATA_HOME/godot/app_userdata/WILD FRAME"
ANALYZE="$HERE/analyze_smoke_log.py"

LAST_RC=0
# run_game <log> <timeout> [engine args...] -- [user args...]
run_game() {
  local log="$1" limit="$2"
  shift 2
  (
    cd "$WORK"
    timeout "$limit" xvfb-run -a -s "-screen 0 1280x720x24" \
      ./WildFrame.x86_64 --audio-driver Dummy --resolution 960x540 "$@"
  ) > "$log" 2>&1
  LAST_RC=$?
  # A relaunch spawned by the game outlives its parent; never let it run on.
  pkill -x "WildFrame.x86_6" 2>/dev/null || true
  echo "$(basename "$log"): exit code $LAST_RC"
  return 0
}

keep_logs() {
  mkdir -p "$PWD/smoke_logs_${METHOD}"
  cp -r "$USERDIR"/logs/. "$PWD/smoke_logs_${METHOD}/" 2>/dev/null || true
}

LOG="$PWD/smoke_rendered_${METHOD}.log"
if [ "$METHOD" != "forward_plus" ]; then
  run_game "$LOG" 1500 --rendering-method "$METHOD" -- --smoke-boot "--smoke-frames=$FRAMES" --no-graphics-fallback
  tail -n 60 "$LOG"
  keep_logs
  exec python3 "$ANALYZE" "$LOG" --label "linux rendered ${METHOD}" --max-errors 40 \
    --trace "$PWD/smoke_logs_${METHOD}/wildframe_trace.log"
fi

# --- forward_plus ------------------------------------------------------------------
run_game "$LOG" 1500 -- --smoke-boot "--smoke-frames=$FRAMES"
tail -n 40 "$LOG"
keep_logs
if python3 "$ANALYZE" "$LOG" --label "linux rendered forward_plus" --max-errors 40 \
    --require "Forward\+" > "$PWD/verdict_launch1.txt"; then
  cat "$PWD/verdict_launch1.txt"
  exit 0
fi
grep -v '^::' "$PWD/verdict_launch1.txt" || true
# 128+N = killed by signal N (SIGSEGV 139, SIGABRT 134, SIGBUS 135); 124 = our timeout.
if [ "$LAST_RC" -le 128 ] || [ "$LAST_RC" -eq 124 ]; then
  # Not a driver crash (script error, hang, missing resource...): report it as is.
  cat "$PWD/verdict_launch1.txt"
  exit 1
fi
echo "::warning title=linux rendered forward_plus::The Vulkan driver (Mesa lavapipe, software) crashed the game; checking the automatic OpenGL recovery instead."
status=0
python3 "$ANALYZE" "$LOG" --label "forward_plus launch 1 (before the driver crash)" --max-errors 40 \
  --allow-crash --require "Forward\+" --require "map load requested" || status=1

# Diagnostic: where the crash happened (driver vs game code).
if command -v gdb > /dev/null || sudo apt-get install -y -q gdb > /dev/null 2>&1; then
  GDB_DATA="$WORK/gdb_userdata"
  mkdir -p "$GDB_DATA"
  (cd "$WORK" && XDG_DATA_HOME="$GDB_DATA" timeout 600 xvfb-run -a -s "-screen 0 1280x720x24" \
    gdb -q -batch -ex "handle SIGUSR1 SIGUSR2 SIGPIPE nostop noprint" -ex run -ex "bt 12" \
    --args ./WildFrame.x86_64 --audio-driver Dummy --resolution 960x540 \
    -- --smoke-boot "--smoke-frames=$FRAMES" --no-graphics-fallback) > "$PWD/gdb_forward_plus.log" 2>&1
  pkill -x "WildFrame.x86_6" 2>/dev/null || true
  python3 - "$PWD/gdb_forward_plus.log" <<'PY'
import re, sys
lines = open(sys.argv[1], errors="replace").read().splitlines()
keep = [l[:200] for l in lines if re.match(r"#\d+ |Thread .*received signal", l)][:14]
msg = "\n".join(keep) or "no crash under gdb"
print("::notice title=forward_plus crash backtrace::" + msg.replace("%", "%25").replace("\r", "%0D").replace("\n", "%0A"))
PY
fi

# Launch 2: the crash sentinel must move the game to the safe renderer.
run_game "$PWD/smoke_recovery_launch2.log" 600 -- --smoke-boot "--smoke-frames=$FRAMES"
OVERRIDE="$USERDIR/graphics_override.cfg"
if grep -q 'renderer/rendering_method="gl_compatibility"' "$OVERRIDE" 2>/dev/null; then
  echo "::notice title=forward_plus recovery::launch 2 found the crash sentinel and wrote graphics_override.cfg (gl_compatibility)"
else
  echo "::error title=forward_plus recovery::launch 2 did not switch to the safe renderer (no gl_compatibility override after the crash)"
  tail -n 30 "$PWD/smoke_recovery_launch2.log"
  status=1
fi

# Launch 3: a plain launch must now load and render the reserve on OpenGL.
LOG3="$PWD/smoke_recovery_launch3.log"
run_game "$LOG3" 1500 -- --smoke-boot "--smoke-frames=$FRAMES"
tail -n 30 "$LOG3"
keep_logs
python3 "$ANALYZE" "$LOG3" --label "forward_plus recovery launch 3 (OpenGL)" --max-errors 40 \
  --require "OpenGL API" --trace "$PWD/smoke_logs_${METHOD}/wildframe_trace.log" || status=1
exit "$status"
