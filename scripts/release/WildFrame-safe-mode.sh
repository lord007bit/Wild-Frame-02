#!/bin/sh
# WILD FRAME - Safe Mode launcher: OpenGL (Compatibility) renderer for older or
# integrated graphics whose Vulkan driver fails.
cd "$(dirname "$0")" || exit 1
exec ./WildFrame.x86_64 --rendering-method gl_compatibility "$@"
