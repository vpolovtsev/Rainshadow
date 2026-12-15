@echo off
setlocal
set "MODE="
if /i "%~1"=="--compare" set "MODE=--compare"
call "%~dp0Play.cmd" --resolution 1280x720 -- --edit-balance %MODE%
exit /b %ERRORLEVEL%
