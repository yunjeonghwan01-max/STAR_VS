@echo off
rem Import adopted LAB art into the game. ASCII only.
rem Usage: Import_LAB.cmd [id] [release_id]   no arguments = update everything already imported
setlocal
if not defined GODOT_EXE set "GODOT_EXE=%LOCALAPPDATA%\Godot\Godot.exe"
"%GODOT_EXE%" --headless --path "%~dp0..\.." -s res://toolkit/lab_sync/lab_sync.gd -- %*
set "RESULT=%ERRORLEVEL%"
pause
exit /b %RESULT%
