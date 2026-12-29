@echo off
powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -WindowStyle Hidden -File "%~dp0dong-bo.ps1" -Mode Now
if errorlevel 1 pause
