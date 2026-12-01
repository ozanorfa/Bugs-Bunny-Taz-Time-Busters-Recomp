@echo off
setlocal
rem Bugs Bunny and Taz: Time Busters Recompiled, from the game ZIP the host
rem shared, with a log. When the game closes, the log, the last-run report
rem and (after a crash) the crash note go into one ZIP under reports\: send
rem that file.
rem The same options as Play.bat.
cd /d "%~dp0"
if not defined PSX_GL_MAX_DIM set "PSX_GL_MAX_DIM=2048"
if not defined PSX_GL_HIRES_WINDOW set "PSX_GL_HIRES_WINDOW=0"
if not defined PSX_OVERLAY_AUTOCOMPILE_OFF set "PSX_OVERLAY_AUTOCOMPILE_OFF=1"
if not defined PSX_NET_LIVENESS_MS set "PSX_NET_LIVENESS_MS=5000"
if not exist "BugsBunnyTaz_Recompiled.exe" goto :missing
tasklist /fi "imagename eq BugsBunnyTaz_Recompiled.exe" 2>nul | find /i "BugsBunnyTaz_Recompiled.exe" >nul
if not errorlevel 1 goto :running
if not exist "logs" mkdir "logs"
if not exist "reports" mkdir "reports"
if exist "psx_crash.txt" move /y "psx_crash.txt" "logs\previous_crash.txt" >nul
echo.
echo   Playing with a log: "%CD%\logs\last_run.log"
echo   Keep this window open; when the game closes it collects one file
echo   for you to send.
echo.
"BugsBunnyTaz_Recompiled.exe" --game "%CD%\game_3p.toml" --memcard-dir "%CD%\saves" > "logs\last_run.log" 2>&1
set "RC=%ERRORLEVEL%"
>>"logs\last_run.log" echo [Play_with_log.bat] the game ended with exit code %RC%
set "STAMP=run"
for /f %%t in ('powershell -NoProfile -Command "Get-Date -Format yyyyMMdd-HHmmss"') do set "STAMP=%%t"
set "REPORT=%CD%\reports\BugsBunnyTaz_%COMPUTERNAME%_%STAMP%.zip"
powershell -NoProfile -Command "$f = @('logs\last_run.log','psx_last_run_report.json','psx_crash.txt') | Where-Object { Test-Path $_ }; if ($f) { Compress-Archive -Path $f -DestinationPath '%REPORT:'=''%' -Force }; Get-ChildItem 'reports\*.zip' | Sort-Object LastWriteTime -Descending | Select-Object -Skip 20 | Remove-Item" >nul 2>nul
echo   The game has ended.
if not exist "%REPORT%" goto :no_report
echo   Send this one file:
echo     "%REPORT%"
start "" explorer /select,"%REPORT%"
goto :done
:no_report
echo   Send this file:
echo     "%CD%\logs\last_run.log"
start "" explorer /select,"%CD%\logs\last_run.log"
:done
echo.
pause
exit /b 0
:running
echo   The game is already open (look for it in the taskbar).
pause
exit /b 0
:missing
echo BugsBunnyTaz_Recompiled.exe is not in this folder. Extract the whole ZIP
echo (right-click it, Extract All...) and start Play_with_log.bat from the new folder.
pause
exit /b 1
