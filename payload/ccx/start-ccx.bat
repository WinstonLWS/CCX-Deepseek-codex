@echo off
cd /d "%~dp0"
start "" /D "%~dp0" "%~dp0ccx-windows-amd64.exe"
echo CCX starting...
echo Management UI: http://localhost:3000/
timeout /t 5 >nul
