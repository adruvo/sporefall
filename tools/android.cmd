@echo off
rem Android builds. Needs JDK 17, the Android SDK and the Godot export templates, see
rem docs\mobile.md. Set ADB_SERIAL to pick a device when more than one is connected.
rem   tools\android.cmd debug       build\android\*-debug.apk (arm64 + x86_64)
rem   tools\android.cmd run         install the debug APK and start it
rem   tools\android.cmd args "..."  start arguments of the debug build, "" clears them
rem   tools\android.cmd log         what the running game prints
rem   tools\android.cmd release     signed AAB for Google Play, the key comes from the
rem                                 GODOT_ANDROID_KEYSTORE_RELEASE_* variables
setlocal
rem A Gradle daemon would keep the Godot console process waiting after the export.
set "GRADLE_OPTS=-Dorg.gradle.daemon=false"
cd /d "%~dp0.."
if "%ANDROID_HOME%"=="" set "ANDROID_HOME=%LOCALAPPDATA%\Android\Sdk"
set "ADB="%ANDROID_HOME%\platform-tools\adb.exe""
if not "%ADB_SERIAL%"=="" set "ADB=%ADB% -s %ADB_SERIAL%"
for /f "tokens=2 delims==" %%p in ('findstr /b "package/unique_name=" export_presets.cfg') do set "APP=%%~p"
if /i "%~1"=="debug" goto debug
if /i "%~1"=="run" goto run
if /i "%~1"=="args" goto args
if /i "%~1"=="log" goto log
if /i "%~1"=="release" goto release
echo Usage: tools\android.cmd debug ^| run ^| args "..." ^| log ^| release
exit /b 1

:debug
call :export debug "Android Debug" || exit /b 1
echo Debug APK: %OUT%
exit /b 0

:release
if "%GODOT_ANDROID_KEYSTORE_RELEASE_PATH%"=="" (
    echo No upload key: set GODOT_ANDROID_KEYSTORE_RELEASE_PATH, GODOT_ANDROID_KEYSTORE_RELEASE_USER
    echo and GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD. Never put the key into the repository.
    exit /b 1
)
call :export release "Android Play" || exit /b 1
echo Signed bundle: %OUT%
exit /b 0

:run
for %%f in (build\android\*-debug.apk) do set "APK=%%f"
if "%APK%"=="" (
    echo No debug APK. Run tools\android.cmd debug first.
    exit /b 1
)
%ADB% install -r "%APK%" || exit /b 1
%ADB% shell am force-stop %APP%
%ADB% shell am start -W -n %APP%/com.godot.game.GodotAppLauncher
exit /b %ERRORLEVEL%

:args
%ADB% shell "run-as %APP% sh -c 'mkdir -p files && echo \"%~2\" > files/dev_args.txt'"
exit /b %ERRORLEVEL%

:log
%ADB% logcat -s godot:V GodotActivity:I AndroidRuntime:E
exit /b %ERRORLEVEL%

rem %1 debug or release, %2 preset name
:export
call "%~dp0_godot.cmd" || exit /b 1
call "%~dp0fetch_play_billing.cmd" || echo WARNING: building without purchases.
set "OUT="
set "SEEN="
for /f "usebackq tokens=1,* delims==" %%a in ("export_presets.cfg") do (
    if "%%a=%%~b"=="name=%~2" set "SEEN=1"
    if "%%a"=="export_path" if defined SEEN if not defined OUT set "OUT=%%~b"
)
if not exist build\android mkdir build\android
if exist "%OUT%" del "%OUT:/=\%"
"%GODOT_BIN%" --headless --path . --import >nul 2>&1
set "TEMPLATE="
if not exist android\build\build.gradle set "TEMPLATE=--install-android-build-template"
"%GODOT_BIN%" --headless --path . %TEMPLATE% --export-%1 "%~2" "%OUT%"
if not exist "%OUT%" (
    echo Android export failed.
    exit /b 1
)
exit /b 0
