@echo off
setlocal
rem Bugs Bunny and Taz: Time Busters Recompiled, from the game ZIP the host
rem shared (windows\Share_Game.bat on the host's PC: every PC in a match must
rem run this very same game file).
rem Start the game with this file (or Play_with_log.bat, which keeps a log),
rem not with the .exe directly: it sets the options every PC in a match was
rem tested with. The launcher opens first: Settings (controls) are there;
rem PLAY starts the game; NETPLAY - LAN / Direct IP is the room for a match.
rem Saves and settings stay in this folder.
cd /d "%~dp0"
rem The GPU surface is capped at 2x: in a match each PC draws its own view a
rem second time every frame, and at 4x that cost more than a whole frame.
rem To try a sharper picture, set PSX_GL_MAX_DIM=4096 before starting this.
if not defined PSX_GL_MAX_DIM set "PSX_GL_MAX_DIM=2048"
if not defined PSX_GL_HIRES_WINDOW set "PSX_GL_HIRES_WINDOW=0"
rem The runtime compiler for game code is off: the game is already compiled,
rem and the compiler would only cost CPU while you play.
if not defined PSX_OVERLAY_AUTOCOMPILE_OFF set "PSX_OVERLAY_AUTOCOMPILE_OFF=1"
rem A match ends on every PC when one PC hears nothing from another for this
rem long (the framework's default is 1.5 s). Every PC uses the same value.
if not defined PSX_NET_LIVENESS_MS set "PSX_NET_LIVENESS_MS=5000"
if not exist "BugsBunnyTaz_Recompiled.exe" goto :missing
start "" "BugsBunnyTaz_Recompiled.exe" --game "%CD%\game_3p.toml" --memcard-dir "%CD%\saves"
exit /b 0
:missing
echo BugsBunnyTaz_Recompiled.exe is not in this folder. Extract the whole ZIP
echo (right-click it, Extract All...) and start Play.bat from the new folder.
pause
exit /b 1
