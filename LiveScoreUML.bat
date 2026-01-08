@echo off
chcp 65001 >nul
title LiveScore UML Analyzer
color 0A

echo ========================================
echo    LIVE SCORE UML ANALYZER v2.0
echo ========================================
echo.

cd /d "C:\LiveScore"

REM Verifica PowerShell
where powershell >nul 2>&1
if %errorlevel% neq 0 (
    echo ERROR: PowerShell non trovato!
    pause
    exit /b 1
)

REM Esegui analisi UML
echo Avvio analisi UML...
powershell -ExecutionPolicy Bypass -NoProfile -File "UML-Analyzer-Final.ps1" %*

echo.
echo ========================================
echo    OPERAZIONE COMPLETATA
echo ========================================
echo.
pause
