@echo off
rem Pictures of every screen and dish at fixed moments, into out\gallery\NAME.
rem   tools\gallery.cmd NAME [WxH] [more arguments]   for example: after_phone_sk 1600x720 --phone
setlocal
cd /d "%~dp0.."
call "%~dp0_godot.cmd" || exit /b 1
set "SIZE=%~2"
if "%SIZE%"=="" set "SIZE=1920x1080"
"%GODOT_BIN%" --path . --resolution %SIZE% -- --gallery=%~1 %3 %4 %5
exit /b %ERRORLEVEL%
