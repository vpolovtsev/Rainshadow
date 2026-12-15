@echo off
setlocal
cd /d "%~dp0"
if not exist ".work" mkdir ".work"
set "TEMP=%CD%\.work"
set "TMP=%TEMP%"
if not exist ".work\profile" mkdir ".work\profile"
set "APPDATA=%CD%\.work\profile"
set "LOCALAPPDATA=%APPDATA%"
if not exist "player\Rainshadow.exe" goto rebuild
if exist "player\Rainshadow.pck" goto launch
:rebuild
call Build.cmd || goto failed
if not exist "player\Rainshadow.exe" goto failed
if not exist "player\Rainshadow.pck" goto failed
:launch
start "" /d "%CD%\player" "%CD%\player\Rainshadow.exe" --log-file "%CD%\.work\player.log" %*
exit /b %errorlevel%
:failed
echo Release not built. See .work\export.log.
pause
exit /b 1
