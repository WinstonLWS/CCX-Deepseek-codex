@echo off
cd /d "{{CCX_DIR}}"
echo ============================================
echo         CCX 代理网关 - 启动脚本
echo ============================================
echo.

REM Check if already running
tasklist /fi "imagename eq ccx-windows-amd64.exe" 2>nul | find /i "ccx-windows-amd64.exe" >nul
if not errorlevel 1 (
    echo [信息] CCX 已在运行中
    echo [信息] 管理界面: http://localhost:3000/
    echo.
    start http://localhost:3000/
    echo 浏览器已打开 CCX 管理界面
    timeout /t 5 >nul
    exit /b 0
)

echo 正在启动 CCX...
start "" /D "{{CCX_DIR}}" "{{CCX_DIR}}\ccx-windows-amd64.exe"

REM Wait for startup
set TRIES=0
:waitloop
timeout /t 2 >nul
set /a TRIES+=1

tasklist /fi "imagename eq ccx-windows-amd64.exe" 2>nul | find /i "ccx-windows-amd64.exe" >nul
if errorlevel 1 (
    if %TRIES% geq 5 (
        echo [错误] CCX 启动失败
        pause
        exit /b 1
    )
    goto waitloop
)

echo [成功] CCX 已启动
echo [信息] 管理界面: http://localhost:3000/
echo.
timeout /t 3 >nul
start http://localhost:3000/
echo 浏览器已打开 CCX 管理界面
timeout /t 5 >nul
exit /b 0
