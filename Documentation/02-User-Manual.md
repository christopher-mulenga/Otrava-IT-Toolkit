# User Manual
**General pattern:** press a *list/load* button, click a row to select it, then use an action button. Hover over any button for a tooltip. Every table can be filtered with *Search* and saved with *Export* (HTML, CSV, TXT). Progress shows as a bar above the activity log; the status line at the bottom of the sidebar shows the latest result.

| Page | What it does |
|---|---|
| Dashboard | Computer, user, Windows, IP, MAC, gateway, DNS, adapters, internet, CPU, RAM, disk, uptime, firewall, antivirus. Auto-refresh + Refresh button. |
| Network Information | 13 views: adapters, IPs, DHCP, DNS, routes, ARP, connections, listening ports, profiles, Wi-Fi, saved Wi-Fi names, public IP, host/DNS suffix. |
| Network Diagnostics | Ping, traceroute, DNS, reverse DNS, TCP port, website test, **Diagnose Network** (explains the likely fault). |
| Network Configuration | Static IP, DHCP, DNS (with presets), release/renew, flush/register DNS, enable/disable/restart adapters. Backup + rollback. |
| DHCP Management | Client lease diagnosis and events; optional DHCP Server scopes, leases, free IPs, reservations, options. |
| Firewall | Profiles, rules, create/enable/disable/delete rules, blocked log, export. Disabling asks twice-over warning. |
| Services | List, stopped automatic, start/stop/restart. Critical services are refused. |
| Computer Maintenance | Disk, processes, startup, updates, apps, system info, safe clean-up, SFC, DISM, **Run Basic Maintenance**. |
| Security Audit | Read-only findings: Critical / High / Medium / Low / Informational. |
| Network Discovery | Private CIDR scan with timeout, threads, speed and optional ports. |
| Remote Administration | Test connection first, then info, processes, services, disks, events, report, restart/shutdown. |
| Wi-Fi Management | Scan, current connection, saved profiles, connect, disconnect, diagnose, WLAN report. |
| Performance Monitor | Start/Stop live chart and table; export samples. |
| Automated Maintenance | Schedule DailyHealth / WeeklyMaintenance / SecurityAudit with Task Scheduler. |
| Reports & Logs | Open reports, activity history, clear logs (asks first). |
| Settings & About | Administrator status/relaunch, refresh interval, reports folder, help, version. |

Tips: use the Search box to filter by severity or text; saved Wi-Fi passwords are never displayed; nothing is changed without a confirmation.

## Copying results
- **Copy Results** (bottom bar): copies the table on the current page, with headers, to the clipboard (Dashboard: the status values). Paste into Notepad, Excel or e-mail.
- Right-click any table > *Copy selected rows* / *Copy all rows*; or select rows and press Ctrl+C.
- **Copy Log** / **Save Log As...** copy or save the activity log. Export keeps HTML/CSV/TXT reports in the Reports folder.
- Error pop-ups: press Ctrl+C while the pop-up is active. Console window: select text with the mouse and press Enter (classic console) or Ctrl+Shift+C (Windows Terminal).

## New in 1.6.0
| Page | What it does |
|---|---|
| Fix-It Toolbox | *Fix My Internet* (diagnose then repair) plus Flush DNS, Clear ARP, Renew IP, Restart Net Services, Reset Winsock / TCP-IP / Wi-Fi, Backup Config. Asks first; Administrator. |
| Self-Test & Support | Checks modules, folders, privileges, features; *Create Support Bundle* zips logs and system info (no passwords) to send to otrava.it@gmail.com. |
| Fleet Health | Many PCs at once over WinRM: Green / Amber / Red with reasons. Import a .txt/.csv list. |
| Config Snapshot | Save a baseline, later *Compare With Saved* to list Added / Changed / Removed items. |
| Client Report | Branded HTML (+PDF via Edge) health-check report: overall status, recommended actions, system, network, disks, security. |
| Network Diagnostics | Now also PathPing, MTU Test and Speed Test (downloads ~25 MB). |
