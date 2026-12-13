@echo off
rem Warcraft III Lua Local VM - prepare the Lua 5.3 runtime
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0setup.ps1" %*
exit /b %errorlevel%
