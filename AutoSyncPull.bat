@echo off
title Boom Squad Auto-Pull Sync
cd /d "%~dp0"

echo Watching origin/main every 15 seconds for teammates' pushes...
echo (Only pulls when your working tree is clean, so your edits are never overwritten.)
echo Press Ctrl+C to stop.
echo.

:loop
git fetch origin main >nul 2>&1
for /f %%i in ('git rev-parse HEAD 2^>nul') do set "LOCAL_HASH=%%i"
for /f %%i in ('git rev-parse origin/main 2^>nul') do set "REMOTE_HASH=%%i"

if not "%LOCAL_HASH%"=="%REMOTE_HASH%" (
    git diff --quiet >nul 2>&1
    if %errorlevel% equ 0 (
        git diff --cached --quiet >nul 2>&1
        if %errorlevel% equ 0 (
            echo [%time%] New push detected! Pulling from origin/main...
            git pull --ff-only origin main
            echo [%time%] Synced! Rojo will update Studio automatically (hit Stop -> Play to test).
        ) else (
            echo [%time%] Remote updated, waiting for you to commit staged edits.
        )
    ) else (
        echo [%time%] Remote updated, waiting for you to commit local edits.
    )
)

timeout /t 15 /nobreak >nul
goto loop
