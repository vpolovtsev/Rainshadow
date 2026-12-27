@echo off
setlocal
cd /d "%~dp0"
if not exist ".work" mkdir ".work"
if not exist "player" mkdir "player"
type nul > "player\.gdignore"
set "TEMP=%CD%\.work"
set "TMP=%TEMP%"
if not exist ".work\profile" mkdir ".work\profile"
set "APPDATA=%CD%\.work\profile"
set "LOCALAPPDATA=%APPDATA%"
set "ENGINE=%CD%\runtime\Godot_v4.8-stable_win64_console.exe"
call "pipeline\grade\build.cmd" || exit /b 1
"%ENGINE%" --headless --accessibility-driver dummy --path "%CD%" --log-file "%CD%\.work\import.log" --import || exit /b 1
"%ENGINE%" --headless --accessibility-driver dummy --path "%CD%" --log-file "%CD%\.work\defaults.log" -- --check-balance >nul || exit /b 1
"%ENGINE%" --headless --accessibility-driver dummy --path "%CD%" --log-file "%CD%\.work\export.log" --export-release "Windows" "%CD%\player\Rainshadow.exe" || exit /b 1
copy /y "runtime\LICENSE.txt" "player\Godot.txt" >nul || exit /b 1
copy /y "runtime\third-party.txt" "player\Godot-licenses.txt" >nul || exit /b 1
copy /y "ui\*OFL.txt" "player\" >nul || exit /b 1
if not exist "player\credits" mkdir "player\credits"
copy /y "reference\*.txt" "player\credits\" >nul || exit /b 1
for %%D in (atmos cinders column costume drift drones flight fleet fracture frost growth hamlet loss people plumes rollover sky terrain tyres yards carriers patrol rotary airloss jets groundfall reports spaceport revetments field screens command wakes whiteout exhaust) do (
    copy /y "reference\%%D\SOURCES.txt" "player\credits\%%D.txt" >nul || exit /b 1
)
copy /y "reference\people\original\CC-BY-4.0.txt" "player\credits\" >nul || exit /b 1
if not exist "player\balance.json" copy /y "data\balance.json" "player\balance.json" >nul || exit /b 1
if exist "design\BALANCE.md" copy /y "design\BALANCE.md" "player\BALANCE.md" >nul || exit /b 1
echo Built: %CD%\player\Rainshadow.exe
