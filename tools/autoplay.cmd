@echo off
rem Scripted visual playtest with screenshots in out\autoplay\. Opens a real window.
rem   tools\autoplay.cmd               1920x1080
rem   tools\autoplay.cmd 1280x800      Steam Deck size (any WxH works)
setlocal
cd /d "%~dp0.."
call "%~dp0_godot.cmd" || exit /b 1
set "SIZE=%~1"
if "%SIZE%"=="" set "SIZE=1920x1080"
set "SCENARIO=%~2"
if "%SCENARIO%"=="" set "SCENARIO=smoke"
"%GODOT_BIN%" --path . --resolution %SIZE% -- --autoplay=%SCENARIO%
exit /b %ERRORLEVEL%
