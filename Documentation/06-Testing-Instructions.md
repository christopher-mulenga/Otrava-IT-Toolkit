# Testing Instructions
Run each test twice: as a standard user (privileged actions must show "Administrator rights are required", read-only pages must work) and as Administrator.
1. **Start-up:** Launch.bat opens the window; Dashboard fills in; Refresh works; Logs\ gets a file.
2. **Network Information:** load all 13 views; search; Export creates .html/.csv/.txt.
3. **Diagnostics:** ping 127.0.0.1 (reachable), ping 192.0.2.1 (unreachable), invalid target `bad name!` (warning), DNS Lookup microsoft.com, Test Port 443 on a known host, Diagnose Network. Repeat with the adapter disabled / cable unplugged.
4. **Network Configuration (use a test VM):** select adapter; invalid IP, prefix 40, gateway outside subnet must be rejected; apply static IP; verify a JSON appears in Backups\; Use DHCP; set DNS with presets; Reset DNS; release/renew; disable/enable adapter. Force a failure (e.g. duplicate gateway rules) to see rollback.
5. **Firewall / Services:** create, disable, enable, delete a test rule; export config; Disable Firewall must double-warn (cancel it); try stopping `RpcSs` (refused); start/stop `Spooler`.
6. **Maintenance:** each check button; Clean User Temp; Run Basic Maintenance; SFC and DISM as admin.
7. **Audit:** run with and without admin; export report.
8. **Discovery:** scan a small lab /28; a public range must be refused; verify warning dialog.
9. **Remote:** Test Connection to an unreachable name (clear error), to a valid PC; run each button; wrong credentials show the access-denied message.
10. **Wi-Fi, DHCP, Performance, Scheduler:** scan/diagnose; DHCP Diagnose; start/stop monitor and export; schedule DailyHealth, Run Task Now, confirm report appears, remove task.
11. **Reports & Logs:** open report, Activity History, Clear Logs (confirm).
12. **Resilience:** run with no network; with missing DhcpServer module; resize/minimise the window during a long task.
