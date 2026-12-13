@echo off
rem Warcraft III Lua Local VM - run test suite
setlocal
set "SIMDIR=%~dp0"
if not exist "%SIMDIR%bin\lua53.exe" (
    echo [sim] missing bin\lua53.exe, running setup.cmd ...
    call "%SIMDIR%setup.cmd"
    if errorlevel 1 exit /b 2
)
"%SIMDIR%bin\lua53.exe" "%SIMDIR%tests\run.lua" %*
exit /b %errorlevel%
