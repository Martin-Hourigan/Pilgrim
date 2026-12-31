@echo off
rem The attacks side by side, looping (tools/anims.gd).
set GODOT=C:\Users\Martin\Programming\Projects\Games\Godot\Godot_v4.5.1-stable_mono_win64\Godot_v4.5.1-stable_mono_win64\Godot_v4.5.1-stable_mono_win64.exe
cd /d "%~dp0"
start "" "%GODOT%" --path . --resolution 1440x390 --script res://tools/anims.gd
