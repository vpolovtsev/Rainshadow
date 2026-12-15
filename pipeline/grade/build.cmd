@echo off
setlocal
rem [FICTIONAL] Optional x64 map sampler. Godot supplies its own ABI header.
rem Run from the project root, after Build.cmd has selected the editor.
if not defined ENGINE exit /b 1
set "VSROOT="
set "DISCOVERY=%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe"
if not exist "%DISCOVERY%" goto portable
for /f "usebackq tokens=*" %%V in (`"%DISCOVERY%" -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath`) do set "VSROOT=%%V"
if not defined VSROOT goto portable
if not exist "%VSROOT%\VC\Auxiliary\Build\vcvars64.bat" goto portable
call "%VSROOT%\VC\Auxiliary\Build\vcvars64.bat" >nul || exit /b 1
if not exist ".work\grade" mkdir ".work\grade"
if not exist "code\native" mkdir "code\native"
pushd ".work\grade" || exit /b 1
"%ENGINE%" --headless --accessibility-driver dummy --dump-gdextension-interface || goto failed
cl.exe /nologo /std:c++17 /O2 /fp:precise /EHsc /MT /W4 /wd4191 /I. /LD "..\..\pipeline\grade\bridge.cpp" /Fe:rainshadow_grade.dll /link /NOLOGO /INCREMENTAL:NO /OPT:REF /OPT:ICF /Brepro || goto failed
popd
copy /y ".work\grade\rainshadow_grade.dll" "code\native\" >nul || exit /b 1
copy /y "pipeline\grade\rainshadow_grade.gdextension.in" "code\native\rainshadow_grade.gdextension" >nul || exit /b 1
echo Built the native terrain sampler.
exit /b 0

:failed
popd
exit /b 1

:portable
if exist "code\native\rainshadow_grade.gdextension" (
    echo Keeping the local terrain extension. The C++ tools are unavailable.
) else (
    echo Using the GDScript terrain sampler.
)
exit /b 0
