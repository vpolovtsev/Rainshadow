@echo off
setlocal
cd /d "%~dp0"
if not exist ".work" mkdir ".work"
if not exist ".work\profile" mkdir ".work\profile"
set "TEMP=%CD%\.work"
set "TMP=%TEMP%"
set "APPDATA=%CD%\.work\profile"
set "LOCALAPPDATA=%APPDATA%"
if not exist "player\Rainshadow.exe" call Build.cmd || exit /b 2
start "" /b /wait "player\Rainshadow.exe" --headless --accessibility-driver dummy --log-file "%CD%\.work\balance.log" -- --check-balance
set "RESULT=%ERRORLEVEL%"
type ".work\balance.log"
if %RESULT% == 0 (echo No balance errors.) else (echo Review the messages above. No files were changed.)
if /i not "%~1"=="--quiet" pause
exit /b %RESULT%
