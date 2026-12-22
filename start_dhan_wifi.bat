@echo off
title Dhan Manager (WiFi)
cd /d "%~dp0"
echo Dhan Manager - open on phones and tablets on the same WiFi
echo.
set /p DHAN_PIN=Choose a PIN for other devices (at least 4 digits): 
echo.
start "" http://localhost:8080
python tool\dhan_server.py --port 8080 --wifi --pin %DHAN_PIN%
if errorlevel 1 (
  echo.
  echo Could not start. Is Python installed, and is another copy already running?
  pause
)
