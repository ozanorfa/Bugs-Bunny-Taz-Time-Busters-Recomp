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
