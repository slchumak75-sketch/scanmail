@echo off
chcp 1251 >nul
if not exist "%~dp0ScanMail.ps1" (
  echo Файл ScanMail.ps1 не найден рядом с этой командой.
  pause
  exit /b 1
)
powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -File "%~dp0ScanMail.ps1"
if errorlevel 1 pause
