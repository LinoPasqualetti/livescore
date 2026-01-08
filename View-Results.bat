@echo off
title UML Results Viewer
cd /d "C:\LiveScore"
powershell -ExecutionPolicy Bypass -NoProfile -File "View-UML-Results.ps1"
pause
