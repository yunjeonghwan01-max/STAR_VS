@echo off
cd /d "%~dp0..\.."
"%LOCALAPPDATA%\Godot\Godot.exe" --path . -s res://AI_comu/BO_Riposte/check.gd -- --play
