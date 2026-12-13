@echo off
set "SCRIPT=%~dp0software\scripts\install.ps1"
if not exist "%SCRIPT%" (
  echo Extract the whole ZIP first, then double-click install.cmd again.
  echo Once ZIP dosyasinin tamamini cikar, sonra install.cmd dosyasina tekrar cift tikla.
  pause
  exit /b 1
)
start "" powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%SCRIPT%"
