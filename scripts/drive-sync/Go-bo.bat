@echo off
powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -File "%~dp0dong-bo.ps1" -Mode Remove
if errorlevel 1 pause
