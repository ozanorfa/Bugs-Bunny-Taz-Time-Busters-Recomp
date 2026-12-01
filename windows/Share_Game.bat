@echo off
setlocal EnableExtensions DisableDelayedExpansion
title Bugs Bunny and Taz Recompiled - make the game ZIP for friends
rem Puts the game that Setup.bat built on this PC into one ZIP for friends.
rem From psxrecomp 6cf17f85 on (this project since 2026-12-01), every PC in a
rem match must run the very same game file: a game each PC builds itself has
rem its own build date inside and cannot join. So the host builds once with
rem Setup.bat, runs this file, and gives the ZIP to the friends. They extract
rem it and start Play.bat; nothing is built or installed on their PCs, and
rem each of them chooses their own disc once (no game data is in the ZIP).
rem The host plays from the same build (the desktop shortcut) or from the ZIP.
rem After every new Setup.bat run (a new build), make and send a new ZIP.
rem Works from the setup folder (next to Setup.bat) and from windows\ in the
rem install folder (C:\RecompDev\BugsBunnyTazRecomp, or BBT_DIR).
set "ROOT=%~dp0.."
if not exist "%ROOT%\build-game\BugsBunnyTaz_Recompiled.exe" set "ROOT=C:\RecompDev\BugsBunnyTazRecomp"
if defined BBT_DIR set "ROOT=%BBT_DIR%"
pushd "%ROOT%" 2>nul || goto :not_built
set "ROOT=%CD%"
set "BUILD=%ROOT%\build-game"
if not exist "%BUILD%\BugsBunnyTaz_Recompiled.exe" goto :not_built
if not exist "%ROOT%\windows\share\Play.bat" goto :no_share_files
set "VER=0"
if exist "%ROOT%\VERSION" for /f "usebackq delims=" %%V in ("%ROOT%\VERSION") do set "VER=%%V"
set "OUT=%ROOT%\share"
set "STAGE=%OUT%\BugsBunnyTaz_Recompiled"
set "ZIP=%OUT%\BugsBunnyTaz_Recompiled_v%VER%.zip"
echo.
echo   Making the game ZIP for your friends from:
echo     %BUILD%
echo.
if exist "%STAGE%" rmdir /s /q "%STAGE%"
if exist "%ZIP%" del /q "%ZIP%"
mkdir "%STAGE%" || goto :failed
rem The game: the exe and its files (DLLs, execution identity, configs).
copy /y "%BUILD%\BugsBunnyTaz_Recompiled.exe" "%STAGE%\" >nul || goto :failed
for %%F in ("%BUILD%\*.dll" "%BUILD%\*.execution.json" "%BUILD%\game_3p.toml" "%BUILD%\game_options.toml" "%BUILD%\psx_game_version.txt") do if exist "%%~F" copy /y "%%~F" "%STAGE%\" >nul
rem Its folders: the built-in OpenBIOS, the launcher's assets, and the mod
rem packages (only bundled\: mods\state.toml is this PC's own selection).
for %%D in (bios assets) do if exist "%BUILD%\%%D" robocopy "%BUILD%\%%D" "%STAGE%\%%D" /E /NFL /NDL /NJH /NJS /NP /R:1 /W:1 >nul
if exist "%BUILD%\mods\bundled" robocopy "%BUILD%\mods\bundled" "%STAGE%\mods\bundled" /E /NFL /NDL /NJH /NJS /NP /R:1 /W:1 >nul
if not exist "%STAGE%\bios" goto :failed
if not exist "%STAGE%\mods\bundled" goto :failed
rem The start files and the friends' instructions.
copy /y "%ROOT%\windows\share\Play.bat" "%STAGE%\" >nul || goto :failed
copy /y "%ROOT%\windows\share\Play_with_log.bat" "%STAGE%\" >nul || goto :failed
copy /y "%ROOT%\windows\share\START_HERE.txt" "%STAGE%\" >nul || goto :failed
if exist "%ROOT%\SOURCE_VERSION" copy /y "%ROOT%\SOURCE_VERSION" "%STAGE%\" >nul
rem The licences of everything compiled into the game: this project, the
rem framework (and its third-party notices), the launcher, the netplay
rem libraries and each shared core (recomp-image-core is PolyForm
rem Noncommercial; the others are MIT).
set "LIC=%STAGE%\licenses"
mkdir "%LIC%\psxrecomp\runtime" 2>nul
copy /y "%ROOT%\LICENSE" "%LIC%\BugsBunnyTazRecomp-LICENSE.txt" >nul
copy /y "%ROOT%\NOTICE.md" "%LIC%\BugsBunnyTazRecomp-NOTICE.md" >nul
for %%F in (LICENSE PERMISSIONS.md THIRD_PARTY_ATTRIBUTION.md) do if exist "%ROOT%\psxrecomp\%%F" copy /y "%ROOT%\psxrecomp\%%F" "%LIC%\psxrecomp\" >nul
if exist "%ROOT%\psxrecomp\runtime\licenses" robocopy "%ROOT%\psxrecomp\runtime\licenses" "%LIC%\psxrecomp\runtime" /E /NFL /NDL /NJH /NJS /NP /R:1 /W:1 >nul
call :lic_dir "%ROOT%\recomp-ui" recomp-ui
call :lic_dir "%ROOT%\psxrecomp\lib\recomp-net" recomp-net
call :lic_dir "%ROOT%\psxrecomp\lib\retcomm-rbengine" retcomm-rbengine
for /d %%C in ("%ROOT%\psxrecomp\external\shared-cores\*") do call :lic_dir "%%~fC" "%%~nxC"
if not exist "%LIC%\psxrecomp\LICENSE" goto :failed
rem SHARED_BUILD.txt: which build this is, with the exe's SHA-256. Every PC in
rem a match must show the same SHA-256; when a join is refused, compare it.
set "INFO=%STAGE%\SHARED_BUILD.txt"
> "%INFO%" echo Bugs Bunny and Taz: Time Busters Recompiled %VER%, built on %COMPUTERNAME%
if exist "%ROOT%\SOURCE_VERSION" for /f "usebackq delims=" %%L in ("%ROOT%\SOURCE_VERSION") do >> "%INFO%" echo source: %%L
for /f "usebackq delims=" %%H in (`powershell -NoProfile -Command "(Get-FileHash -Algorithm SHA256 -LiteralPath '%STAGE%\BugsBunnyTaz_Recompiled.exe').Hash"`) do >> "%INFO%" echo BugsBunnyTaz_Recompiled.exe SHA-256: %%H
>> "%INFO%" echo Every PC in a match must run this very same exe (the same SHA-256).
echo   Packing the ZIP ...
powershell -NoProfile -Command "Compress-Archive -Path '%STAGE%' -DestinationPath '%ZIP%' -Force"
if not exist "%ZIP%" goto :failed
rmdir /s /q "%STAGE%"
echo.
echo   Done. Give this one file to your friends (USB stick, Google Drive, ...):
echo     %ZIP%
echo   They extract it, start Play.bat and choose their own disc once.
echo   Everyone in a match must use this same build: after a new Setup.bat
echo   run, make and send a new ZIP.
start "" explorer /select,"%ZIP%"
popd
pause
exit /b 0
:lic_dir
rem %1 = a source folder, %2 = its name under licenses\: its LICENSE files,
rem LICENSE-SCOPE.md and its licenses\ (or LICENSES\) folder.
mkdir "%LIC%\%~2" 2>nul
for %%F in (LICENSE LICENSE.txt LICENSE.md COPYING LICENSE-SCOPE.md) do if exist "%~1\%%F" copy /y "%~1\%%F" "%LIC%\%~2\" >nul
if exist "%~1\licenses" robocopy "%~1\licenses" "%LIC%\%~2\licenses" /E /NFL /NDL /NJH /NJS /NP /R:1 /W:1 >nul
exit /b 0
:not_built
echo   The game is not built on this PC yet: run Setup.bat first, then this
echo   file. (Looked in "%ROOT%\build-game".)
pause
exit /b 1
:no_share_files
echo   windows\share\Play.bat is missing in "%ROOT%": run Setup.bat from the
echo   newest players' ZIP first (it brings these files), then this file.
popd
pause
exit /b 1
:failed
echo   The ZIP could not be made (copying or packing failed). Close the game
echo   if it is open, check the free disk space, and run this file again.
popd
pause
exit /b 1
