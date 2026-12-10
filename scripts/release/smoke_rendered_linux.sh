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
status=0
python3 "$HERE/analyze_smoke_log.py" "$LOG" --label "linux rendered ${METHOD}" --max-errors 40 \
  --trace "$PWD/smoke_logs_${METHOD}/wildframe_trace.log" || status=1

# Diagnostics only (never change the verdict): when the run fails, retry with single
# graphics features switched off through a seeded user://settings.cfg, and once under gdb,
# so the annotations say which feature (or which library) the crash comes from.
probe() {
  local name="$1" settings="$2" frames="$3" udir="$WORK/probe_$1"
  mkdir -p "$udir/godot/app_userdata/WILD FRAME"
  printf '[settings]\n%b' "$settings" > "$udir/godot/app_userdata/WILD FRAME/settings.cfg"
  local plog="$PWD/probe_${METHOD}_${name}.log"
  (cd "$WORK" && XDG_DATA_HOME="$udir" timeout 600 xvfb-run -a -s "-screen 0 1280x720x24" \
    ./WildFrame.x86_64 --rendering-method "$METHOD" --audio-driver Dummy --resolution 960x540 \
    -- --smoke-boot "--smoke-frames=$frames" --no-graphics-fallback) > "$plog" 2>&1
  local prc=$?
  local verdict="crash/fail (exit $prc)"
  grep -q "booted cleanly under Godot" "$plog" && verdict="clean (exit $prc)"
  local last; last="$(grep -v '^\s*$' "$plog" | grep -v 'requires tangents\|^\s*at:' | tail -n 2 | tr '\n' ' ' | cut -c1-300)"
  echo "::notice title=probe ${METHOD} ${name}::${verdict}; last: ${last}"
}
# The player-facing recovery path: launch 1 dies mid-load on Vulkan and leaves the
# crash sentinel; launch 2 sees it, writes user://graphics_override.cfg and relaunches on
# the OpenGL renderer; launch 3 (a plain double-click again) must come up on OpenGL.
recovery_probe() {
  local rdir="$WORK/probe_recovery" n out=""
  mkdir -p "$rdir"
  for n in 1 2 3; do
    (cd "$WORK" && XDG_DATA_HOME="$rdir" timeout 600 xvfb-run -a -s "-screen 0 1280x720x24" \
      ./WildFrame.x86_64 --audio-driver Dummy --resolution 960x540 -- --smoke-boot "--smoke-frames=$FRAMES") \
      > "$PWD/probe_${METHOD}_recovery_$n.log" 2>&1
    local rc=$? r="fail"
    grep -q "booted cleanly under Godot" "$PWD/probe_${METHOD}_recovery_$n.log" && r="clean"
    local api; api="$(grep -m1 -oE 'OpenGL API [^ ]+|Vulkan [0-9.]+ - [A-Za-z+]+' "$PWD/probe_${METHOD}_recovery_$n.log")"
    out="${out}launch $n: ${r} exit ${rc} (${api}); "
  done
  local ov="$rdir/godot/app_userdata/WILD FRAME/graphics_override.cfg"
  [ -f "$ov" ] && out="${out}override: $(tr '\n' ' ' < "$ov" | cut -c1-160)" || out="${out}override: none"
  echo "::notice title=probe ${METHOD} crash recovery::${out}"
}
if [ "$status" -ne 0 ] && [ "${WF_SMOKE_PROBES:-1}" = "1" ]; then
  probe one_frame "" 1
  probe no_volumetric_fog "volumetric_fog=false\n" "$FRAMES"
  probe no_ao_no_bloom "ambient_occlusion=false\nbloom=false\n" "$FRAMES"
  probe quality_low "quality=0\n" "$FRAMES"
  probe all_off "quality=0\nvolumetric_fog=false\nambient_occlusion=false\nbloom=false\ncolor_grading=false\n" "$FRAMES"
  recovery_probe
  if command -v gdb > /dev/null || sudo apt-get install -y -q gdb > /dev/null 2>&1; then
    gudir="$WORK/probe_gdb"; mkdir -p "$gudir"
    (cd "$WORK" && XDG_DATA_HOME="$gudir" timeout 900 xvfb-run -a -s "-screen 0 1280x720x24" \
      gdb -q -batch -ex "handle SIGUSR1 SIGUSR2 SIGPIPE nostop noprint" -ex run -ex "bt 30" -ex "info sharedlibrary" \
      --args ./WildFrame.x86_64 --rendering-method "$METHOD" --audio-driver Dummy --resolution 960x540 \
      -- --smoke-boot "--smoke-frames=$FRAMES" --no-graphics-fallback) > "$PWD/probe_${METHOD}_gdb.log" 2>&1
    bt="$(grep -E '^#[0-9]+ |received signal|Thread .* received' "$PWD/probe_${METHOD}_gdb.log" | head -n 32 | cut -c1-200)"
    python3 - "$METHOD" "$bt" <<'PY'
import sys
msg = sys.argv[2] or "no backtrace (process did not crash under gdb)"
msg = msg.replace("%", "%25").replace("\r", "%0D").replace("\n", "%0A")
print(f"::notice title=probe {sys.argv[1]} gdb backtrace::{msg}")
PY
  fi
fi
exit "$status"
