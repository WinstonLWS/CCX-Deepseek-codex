@echo off
setlocal enabledelayedexpansion

cd /d "{{CCX_DIR}}"

REM Check if CCX is already running and healthy (port 3000 listening)
netstat -ano 2>nul | findstr /R ":3000.*LISTENING" >nul
if not errorlevel 1 (
    exit /b 0
)

REM Port 3000 not listening - kill any zombie ccx processes
tasklist /fi "imagename eq ccx-windows-amd64.exe" 2>nul | find /i "ccx-windows-amd64.exe" >nul
if not errorlevel 1 (
    taskkill /f /im ccx-windows-amd64.exe >nul 2>&1
    timeout /t 3 >nul
)

REM Start CCX hidden - no console window to accidentally close
wscript.exe "{{CCX_DIR}}\start-ccx-hidden.vbs"

REM Wait for port 3000 to become available (max 30s)
set TRIES=0
:waitloop
timeout /t 2 >nul
set /a TRIES+=1

netstat -ano 2>nul | findstr /R ":3000.*LISTENING" >nul
if not errorlevel 1 exit /b 0

if !TRIES! leq 15 goto waitloop

echo [WARN] CCX started but port 3000 not responding after 30s
exit /b 1
