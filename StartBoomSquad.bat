@echo off
title Boom Squad Dev Launcher
cd /d "%~dp0"

echo Checking Rojo Live Sync on port 34872...
netstat -ano | findstr ":34872 " | findstr "LISTENING" >nul
if %errorlevel% neq 0 (
    echo Starting Rojo Live Sync server...
    where rojo >nul 2>&1
    if %errorlevel% equ 0 (
        start "Rojo Live Sync" /min rojo serve default.project.json
    ) else (
        start "Rojo Live Sync" /min "C:\Users\MyPC\AppData\Local\Microsoft\WinGet\Packages\Rojo.Rojo_Microsoft.Winget.Source_8wekyb3d8bbwe\rojo.exe" serve default.project.json
    )
    timeout /t 2 /nobreak >nul
) else (
    echo Rojo Live Sync is already running!
)

echo Opening places\BoomSquad.rbxl in Roblox Studio...
start "" "%~dp0places\BoomSquad.rbxl"
echo Done! In Roblox Studio, click Plugins -> Rojo -> Connect.
