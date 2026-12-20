@echo off
rem Compare FL light paths side by side. ASCII only.
setlocal
if not defined GODOT_EXE set "GODOT_EXE=%LOCALAPPDATA%\Godot\Godot.exe"
"%GODOT_EXE%" --path "%~dp0..\.." -s res://toolkit/fl_paths/fl_paths.gd
