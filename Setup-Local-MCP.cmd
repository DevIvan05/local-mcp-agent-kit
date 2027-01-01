@echo off
chcp 65001 >nul
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\local-mcp-cli.ps1" setup
set "RC=%ERRORLEVEL%"
if not "%RC%"=="0" pause
exit /b %RC%
