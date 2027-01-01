@echo off
chcp 65001 >nul
if "%~1"=="" goto :start_bridge
if /i "%~1"=="-h" goto :show_help
if /i "%~1"=="--help" goto :show_help
if "%~1"=="/?" goto :show_help
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\local-mcp-cli.ps1" %*
exit /b %ERRORLEVEL%

:show_help
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\local-mcp-cli.ps1" help
exit /b %ERRORLEVEL%

:start_bridge
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\start-local-mcp.ps1"
set "RC=%ERRORLEVEL%"
pause
exit /b %RC%
