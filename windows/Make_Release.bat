@echo off
setlocal EnableExtensions DisableDelayedExpansion
title Bugs Bunny and Taz Recompiled - make the ready-built ZIP
rem Makes the ready-built ZIP (the one EXE every player uses: from psxrecomp
rem b34d101f on, every PC in a match must run the very same executable) with
rem the framework's release packager (packaging\release.toml, psxrecomp
rem docs\RELEASING_A_TITLE.md). Modelled on the Fighting Force project's
rem windows\Make_Release.bat.
rem Run it on the maintainer's Windows PC, in a git checkout of this
rem repository (git clone --recurse-submodules ...). The first time it asks
rem for your disc's .cue and prepares it in disc\ (the framework's
rem tools\prepare_disc.py: a working .bin/.cue and the boot EXE). The packager
rem regenerates the game C from it and boots the game once, hidden and muted,
rem to train its profile.
rem Needs:
rem   - Git (git on PATH) and Python 3.11+ (py or python on PATH, or
rem     PSX_RELEASE_PYTHON);
rem   - MSYS2 MinGW-w64 with gcc, g++, objdump, cmake and ninja in
rem     C:\msys64\mingw64\bin (or set BBT_TOOLCHAIN_BIN to another folder
rem     with the same five tools).
rem The result: dist\BugsBunnyTazRecomp-v<version>-playtest-windows-x64.zip and
rem its .sha256. It holds the compiled game, never disc data (the packager
rem refuses that). dist\ is ignored by git; a public release is published
rem only on the user's word.
rem Arguments pass to the packager (for example --allow-dirty to try
rem uncommitted changes; such a ZIP must not be shared).
cd /d "%~dp0.."
if not exist ".git" goto :no_git
set "PY="
if defined PSX_RELEASE_PYTHON set "PY=%PSX_RELEASE_PYTHON%"
if defined PY goto :have_python
where py >nul 2>nul
if not errorlevel 1 set "PY=py -3"
if defined PY goto :have_python
where python >nul 2>nul
if not errorlevel 1 set "PY=python"
if not defined PY goto :no_python
:have_python
set "TC=C:\msys64\mingw64\bin"
if defined BBT_TOOLCHAIN_BIN set "TC=%BBT_TOOLCHAIN_BIN%"
for %%T in (gcc.exe g++.exe objdump.exe cmake.exe ninja.exe) do if not exist "%TC%\%%T" goto :no_tc
where git >nul 2>nul
if errorlevel 1 goto :no_gitexe
tasklist /fi "imagename eq BugsBunnyTaz_Recompiled.exe" 2>nul | find /i "BugsBunnyTaz_Recompiled.exe" >nul
if not errorlevel 1 goto :running
echo   Getting the framework's parts (git submodules) ...
git submodule update --init --recursive
if errorlevel 1 goto :no_submodules
if exist "disc\BugsBunnyTaz_TimeBusters_USA.cue" if exist "disc\SLUS_011.44" goto :disc_ready
echo.
echo   Your disc is not prepared in this folder yet. Drag your .cue file
echo   (Bugs Bunny ^& Taz - Time Busters, USA) into this window and press
echo   Enter, or type its full path.
set "CUE="
set /p "CUE=  Disc .cue: "
if not defined CUE goto :no_disc
set "CUE=%CUE:"=%"
if not exist "%CUE%" goto :no_disc
%PY% psxrecomp\tools\prepare_disc.py --config game.toml --project-root . "%CUE%"
if errorlevel 1 goto :bad_disc
if not exist "disc\SLUS_011.44" goto :bad_disc
:disc_ready
echo.
echo   Making the ready-built ZIP. This builds the game again from your disc
echo   and boots it once, hidden and muted (profile training). Leave the PC
echo   alone until it ends with a success or a PACKAGING FAILED line.
echo.
powershell -NoProfile -ExecutionPolicy Bypass -File "psxrecomp\tools\package_title_release.ps1" --channel playtest --platform windows --toolchain-bin "%TC%" %*
set "RC=%ERRORLEVEL%"
echo.
if not "%RC%"=="0" goto :failed
echo   Done. The ZIP is in "%CD%\dist".
echo   Everyone plays from this same ZIP, you too: unzip it into a new folder
echo   and start Play.bat there (not the build in this folder).
start "" explorer "%CD%\dist"
pause
exit /b 0
:failed
echo   The packager stopped (exit code %RC%). Select all the text in this
echo   window, copy it and send it: the line PACKAGING FAILED says why.
pause
exit /b %RC%
:no_git
echo   This folder is not a git checkout. Clone the repository with its
echo   submodules first:
echo     git clone --recurse-submodules https://github.com/ozanorfa/Bugs-Bunny-Taz-Time-Busters-Recomp.git
echo   then run windows\Make_Release.bat from that folder.
pause
exit /b 1
:no_disc
echo   No disc file was given or it was not found. Run this file again and
echo   give the full path of your .cue file.
pause
exit /b 1
:bad_disc
echo   The disc could not be prepared (the lines above say why). Use the
echo   original USA disc: the .cue and its .bin file(s).
pause
exit /b 1
:no_python
echo   Python is not installed (neither py nor python is on PATH). Install
echo   Python 3.11 or newer from python.org, or set PSX_RELEASE_PYTHON.
pause
exit /b 1
:no_tc
echo   The compiler tools are missing from "%TC%".
echo   Install MSYS2 (https://www.msys2.org/), then in its "MSYS2 MINGW64"
echo   window run:
echo     pacman -S --needed mingw-w64-x86_64-gcc mingw-w64-x86_64-cmake mingw-w64-x86_64-ninja mingw-w64-x86_64-binutils
echo   Or set BBT_TOOLCHAIN_BIN to a folder with gcc, g++, objdump, cmake and ninja.
pause
exit /b 1
:no_gitexe
echo   Git is not installed (git is not on PATH). Install Git for Windows
echo   with the default options, then run this file again.
pause
exit /b 1
:no_submodules
echo   The submodules could not be fetched (git submodule update failed).
echo   Check the internet connection and run this file again.
pause
exit /b 1
:running
echo   The game is running. Close it (and its launcher) first.
pause
exit /b 1
