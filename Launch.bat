@echo off
cd /d "%~dp0"
powershell.exe -NoProfile -Command "Get-ChildItem -Recurse '%~dp0' | Unblock-File" >nul 2>&1
powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -File "%~dp0Main.ps1"
if errorlevel 1 (
  echo.
  echo The toolkit stopped with an error - read the message above, or open startup-error.log
  pause
)
