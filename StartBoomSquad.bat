@echo off
title Boom Squad Dev Launcher
cd /d "%~dp0"

echo [1/4] Checking for latest updates from GitHub...
git rev-parse --is-inside-work-tree >nul 2>&1
if %errorlevel% equ 0 (
    git fetch origin main >nul 2>&1
    git pull --ff-only origin main
    if %errorlevel% neq 0 (
        echo [INFO] Skipped auto-pull because you have local edits or diverged commits.
        echo        Run git status / git pull manually when ready.
    )
)

echo [2/4] Finding Rojo CLI...
set "ROJO_EXE=rojo"
where rojo >nul 2>&1
if %errorlevel% neq 0 if exist "%LOCALAPPDATA%\Programs\Rojo\rojo.exe" set "ROJO_EXE=%LOCALAPPDATA%\Programs\Rojo\rojo.exe"
if %errorlevel% neq 0 (
    set "ROJO_EXE=%LOCALAPPDATA%\Microsoft\WinGet\Packages\Rojo.Rojo_Microsoft.Winget.Source_8wekyb3d8bbwe\rojo.exe"
)

echo [3/4] Building local places\BoomSquad.rbxl from src\...
"%ROJO_EXE%" build default.project.json -o "places\BoomSquad.rbxl"
if %errorlevel% neq 0 (
    echo [ERROR] rojo build failed! Check your Rojo installation.
    pause
    exit /b 1
)

echo [4/4] Checking Rojo Live Sync on port 34872...
netstat -ano | findstr ":34872 " | findstr "LISTENING" >nul
if %errorlevel% neq 0 (
    echo Starting Rojo Live Sync server...
    start "Rojo Live Sync" /min "%ROJO_EXE%" serve default.project.json
    timeout /t 2 /nobreak >nul
) else (
    echo Rojo Live Sync is already running!
)

echo Opening places\BoomSquad.rbxl in Roblox Studio...
start "" "%~dp0places\BoomSquad.rbxl"
echo.
echo Ready! In Roblox Studio: Plugins -> Rojo -> Connect
echo Optional: Run AutoSyncPull.bat to auto-pull teammates' pushes every 15s.
