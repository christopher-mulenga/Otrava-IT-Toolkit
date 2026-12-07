# Troubleshooting Guide
| Symptom | Cause / fix |
|---|---|
| Window does not open | Run from a console: `powershell -STA -ExecutionPolicy Bypass -File Main.ps1` and read the error. Unblock files (see Installation). |
| "running scripts is disabled" | Use `Launch.bat` (bypass applies to the process only). |
| "Administrator rights are required" | Settings & About > Relaunch as Administrator. |
| Lists stay empty / error in log | Check `Logs\`. Some features do not exist on Windows Home/Server (e.g. Security Center antivirus, Wi-Fi on Server). |
| Remote: "WinRM unavailable" | On the remote PC: `Enable-PSRemoting -Force`, allow TCP 5985, add to TrustedHosts for workgroups, then Test Connection. |
| Remote: Access denied | Account is not an administrator on the remote PC; tick "Use alternate credentials". |
| DHCP server buttons greyed | Install RSAT: DHCP Server Tools. |
| Blocked connections log empty | Run as Administrator and enable auditing "Filtering Platform Connection" (failure). |
| Wi-Fi connect fails | Only saved profiles can be joined; use Windows Wi-Fi Settings for new secured networks. |
| Scheduled task did not run | User must be logged on; check task history; run `Run-Scheduled.ps1 -Routine DailyHealth` manually. |
| Network change broke connectivity | It rolls back automatically on failure; otherwise use the JSON in `Backups\` or "Use DHCP". |
Contact: otrava.it@gmail.com (attach the day's log file).
