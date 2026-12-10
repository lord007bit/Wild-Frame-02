@echo off
rem WILD FRAME - Safe Mode launcher.
rem Starts the game on the OpenGL (Compatibility) renderer for older or integrated
rem graphics chips whose Vulkan driver fails. The game also switches by itself when it
rem detects a failing driver; this launcher forces it from the very first frame.
cd /d "%~dp0"
start "" "%~dp0WildFrame.exe" --rendering-method gl_compatibility %*
