@echo off
title IT Support Toolkit
cd /d "%~dp0"
if not exist "%~dp0IT-Support-Toolkit.ps1" (
    echo IT-Support-Toolkit.ps1 must be in the same folder as this .bat file.
    pause
    exit /b
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0IT-Support-Toolkit.ps1"
