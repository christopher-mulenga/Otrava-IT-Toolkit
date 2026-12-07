# Packaging as an .exe (optional)
The toolkit works as a script and is built to also run as a compiled executable with ps2exe (community tool; test on your PCs, and expect some antivirus products to flag unsigned compiled scripts - code-sign the exe in production).
```powershell
Install-Module ps2exe -Scope CurrentUser
cd C:\Otrava-IT-Toolkit
Invoke-PS2EXE .\Main.ps1 .\OtravaToolkit.exe -STA -noConsole -requireAdmin -title "Otrava IT Toolkit" -company "Otrava IT" -version 1.5.0
```
Keep `Config\`, `Modules\`, `Run-Scheduled.ps1`, `Logs\`, `Reports\`, `Backups\` in the same folder as the exe (the exe loads modules from beside itself). Scheduled tasks still call `Run-Scheduled.ps1` with powershell.exe, so that file must stay next to the exe. Without `-requireAdmin` the exe starts as the current user and can relaunch elevated from Settings & About.
