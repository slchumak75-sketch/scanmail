@echo off
chcp 1251 >nul
powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -File "%~dp0Setup.ps1" %*
exit /b %errorlevel%
