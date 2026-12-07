# Installation Guide - Otrava IT Network Maintenance & Management Toolkit
Support: otrava.it@gmail.com

1. Copy the whole `Otrava-IT-Toolkit` folder to the PC, e.g. `C:\Otrava-IT-Toolkit`. Keep the folder structure (Main.ps1, Config, Modules, Launch.bat, Run-Scheduled.ps1).
2. If Windows blocked the download: right-click the folder's files > Properties > Unblock, or run in PowerShell:
   `Get-ChildItem C:\Otrava-IT-Toolkit -Recurse | Unblock-File`
3. Start it by double-clicking `Launch.bat` (uses Windows PowerShell 5.1, STA, execution policy bypass for this process only).
4. For changes (IP, DNS, firewall, services, scheduling) start it as Administrator: right-click `Launch.bat` > Run as administrator, or use Settings & About > Relaunch as Administrator.
5. Optional - remote management: on each remote PC run `Enable-PSRemoting -Force` (Administrator). For DHCP server tools on Windows 10/11 install "RSAT: DHCP Server Tools" (Settings > Optional features).
6. Reports are saved in `Reports\`, logs in `Logs\`, automatic backups in `Backups\`. The reports folder can be changed in Settings & About.
