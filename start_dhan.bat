@echo off
title Dhan Manager
cd /d "%~dp0"
echo Starting Dhan Manager...
echo Data is saved in: %~dp0data\dhan_data.json
start "" http://localhost:8080
python tool\dhan_server.py --port 8080
if errorlevel 1 (
  echo.
  echo Could not start. Is Python installed, and is another copy already running?
  pause
)
