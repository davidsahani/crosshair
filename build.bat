@echo off
setlocal

set "PROJECT_ROOT=%~dp0"
if "%PROJECT_ROOT:~-1%"=="\" set "PROJECT_ROOT=%PROJECT_ROOT:~0,-1%"
set "BUILD_DIR=%PROJECT_ROOT%\build"
set "SETTINGS_DIR=%PROJECT_ROOT%\settings"

rem Clean build directory for fresh build
if exist "%BUILD_DIR%" rmdir /s /q "%BUILD_DIR%"

echo.
echo === Building Crosshair (C++ Release) ===
echo.

if not exist "%BUILD_DIR%" mkdir "%BUILD_DIR%"

cmake -S "%PROJECT_ROOT%" -B "%BUILD_DIR%" -DCMAKE_BUILD_TYPE=Release
if %ERRORLEVEL% neq 0 (
    echo CMake configure failed!
    exit /b 1
)

cmake --build "%BUILD_DIR%" --config Release
if %ERRORLEVEL% neq 0 (
    echo CMake build failed!
    exit /b 1
)

echo.
echo === Building Flutter Settings App (Release) ===
echo.

pushd "%SETTINGS_DIR%"
call flutter clean
if %ERRORLEVEL% neq 0 (
    popd
    echo Flutter clean failed!
    exit /b 1
)
call flutter build windows --release
if %ERRORLEVEL% neq 0 (
    popd
    echo Flutter build failed!
    exit /b 1
)
popd

echo.
echo === Copying Settings build output to build\Release ===
echo.

set "SOURCE=%SETTINGS_DIR%\build\windows\x64\runner\Release"
set "DEST=%BUILD_DIR%\Release"

if not exist "%DEST%" mkdir "%DEST%"

xcopy "%SOURCE%\*" "%DEST%" /E /Y /I
if %ERRORLEVEL% neq 0 (
    echo Copy failed!
    exit /b 1
)

echo.
echo === Build complete ===
echo.
