@echo off
setlocal
set "SIMDIR=%~dp0"
if not exist "%SIMDIR%bin\lua54.exe" (
    powershell -NoProfile -ExecutionPolicy Bypass -File "%SIMDIR%setup.ps1"
    if errorlevel 1 exit /b 2
)
"%SIMDIR%bin\lua54.exe" "%SIMDIR%tests\run.lua" %*
exit /b %errorlevel%
