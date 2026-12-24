@echo off
cd /d "%~dp0"
if exist ".local\venv\Scripts\python.exe" (
    ".local\venv\Scripts\python.exe" -m tools.launch_bedroom --wardrobe
) else (
    ".local\godot\Godot_v4.8-stable_win64.exe" --path desktop -- --wardrobe
)
if errorlevel 1 pause
