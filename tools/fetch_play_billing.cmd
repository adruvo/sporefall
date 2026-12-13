@echo off
rem Downloads the Google Play Billing plugin (Billing Library 9) into
rem addons\google_play_billing. Only Android exports need it.
rem   tools\fetch_play_billing.cmd           download when missing
rem   tools\fetch_play_billing.cmd --force   download again
rem Version and checksum are shared with tools/fetch_play_billing.sh (CI). Keep them equal.
rem When the version changes, check BILLING_LIBRARY in addons\mobile_export\plugin.gd too.
setlocal
cd /d "%~dp0.."
set "PB_VERSION=3.3.0"
set "PB_SHA256=20d75623d6f337f08d8283c83098b73678d5f575e39247af5a8eb80588b18568"
set "PB_URL=https://github.com/godot-sdk-integrations/godot-google-play-billing/releases/download/%PB_VERSION%/godot-google-play-billing.zip"
set "PB_DIR=addons\google_play_billing"
set "PB_TMP=%TEMP%\play-billing-fetch-%RANDOM%"

if /i "%~1"=="--force" goto download
if exist "%PB_DIR%\GodotGooglePlayBilling-release.aar" if exist "%PB_DIR%\GodotGooglePlayBilling-debug.aar" (
    echo Play Billing plugin %PB_VERSION% already present. Use --force to download again.
    exit /b 0
)

:download
mkdir "%PB_TMP%" || exit /b 1
echo Downloading the Play Billing plugin %PB_VERSION% ...
curl -fsSL -o "%PB_TMP%\billing.zip" "%PB_URL%" || goto fail
set "PB_ACTUAL="
for /f "skip=1 tokens=*" %%h in ('certutil -hashfile "%PB_TMP%\billing.zip" SHA256') do (
    if not defined PB_ACTUAL set "PB_ACTUAL=%%h"
)
set "PB_ACTUAL=%PB_ACTUAL: =%"
if /i not "%PB_ACTUAL%"=="%PB_SHA256%" (
    echo Checksum mismatch. Expected %PB_SHA256%, got %PB_ACTUAL%.
    goto fail
)
"%SystemRoot%\System32\tar.exe" -xf "%PB_TMP%\billing.zip" -C "%PB_TMP%" || goto fail
if not exist "%PB_DIR%" mkdir "%PB_DIR%"
copy /y "%PB_TMP%\GodotGooglePlayBilling\bin\debug\*.aar" "%PB_DIR%\" >nul || goto fail
copy /y "%PB_TMP%\GodotGooglePlayBilling\bin\release\*.aar" "%PB_DIR%\" >nul || goto fail
copy /y "%PB_TMP%\GodotGooglePlayBilling\LICENSE" "%PB_DIR%\" >nul || goto fail
rmdir /s /q "%PB_TMP%"
echo Play Billing plugin %PB_VERSION% is in %PB_DIR%
exit /b 0

:fail
rmdir /s /q "%PB_TMP%" 2>nul
echo Fetching the Play Billing plugin failed.
exit /b 1
