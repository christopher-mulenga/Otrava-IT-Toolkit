# Otrava IT Toolkit

**A Windows desktop toolkit for IT support, network diagnostics, computer maintenance, and system administration.**

Otrava IT Toolkit is a PowerShell-based Windows Forms application developed by Otrava Technologies. It brings commonly used computer and network support tasks into one graphical interface, with dashboards, diagnostic tools, configuration utilities, maintenance functions, security checks, reporting, and selected remote-administration capabilities.

<details>
<summary>Project information</summary>

- **Application:** Otrava IT Network Maintenance & Management Toolkit
- **Version:** 1.6.0
- **Platform:** Windows 10 and Windows 11
- **Runtime:** Windows PowerShell 5.1
- **Interface:** Windows Forms
- **Language:** PowerShell
- **Dependencies:** Windows and .NET components; no third-party runtime dependency is specified for normal script use
- **Support:** [otrava.it@gmail.com](mailto:otrava.it@gmail.com)

</details>

## Overview

The toolkit is intended for IT technicians, help-desk staff, network administrators, and technically confident Windows users who need a central place to inspect a computer, troubleshoot connectivity, carry out routine maintenance, and produce support reports.

It uses Windows PowerShell and built-in Windows management capabilities. Some operations are read-only, while others change network or system settings. Actions that can make changes are designed to request confirmation; administrator privileges are required for many system-level operations.

## Main features

| Area | Capabilities |
|---|---|
| Dashboard | Overview of computer identity, Windows version, network addresses, connectivity, CPU, memory, disk, uptime, firewall, and antivirus status |
| Network information | Adapter details, IP configuration, DHCP, DNS, routes, ARP, connections, listening ports, network profiles, Wi-Fi information, and public IP lookup |
| Network diagnostics | Ping, traceroute, DNS and reverse DNS lookup, TCP port tests, website checks, network diagnosis, PathPing, MTU testing, and an internet speed test |
| Network configuration | Static IP and DHCP configuration, DNS settings, release/renew, DNS cache operations, adapter controls, configuration backup, and rollback support |
| DHCP management | Client lease diagnosis and optional DHCP server scope, lease, reservation, and option information |
| Wi-Fi management | Nearby network scan, current connection details, saved profile names, connect/disconnect operations, diagnostics, and WLAN report |
| Computer maintenance | Disk and process information, startup items, installed applications, Windows updates, temporary-file cleanup, SFC, DISM, and basic maintenance |
| Security audit | Read-only checks with findings grouped by severity |
| Firewall management | Firewall profiles, rules, rule management, blocked-traffic information, and configuration export |
| Services management | Service inspection and selected start, stop, and restart operations; critical services are protected |
| Network discovery | Scan a private network range and inspect discovered devices and selected ports |
| Remote administration | Query selected system, process, service, disk, and event information from reachable remote Windows computers |
| Fleet health | Collect health information from multiple remote computers over WinRM |
| Performance monitor | Live performance samples with charting and export |
| Automated maintenance | Schedule DailyHealth, WeeklyMaintenance, and SecurityAudit routines using Windows Task Scheduler |
| Reports and logs | Export results as HTML, CSV, and TXT; review activity logs and generated reports |
| Configuration snapshots | Save a system configuration baseline and compare later results |
| Client reports | Generate a branded HTML health-check report, with PDF output through Microsoft Edge |
| Fix-It toolbox | Guided network repair actions, including DNS, ARP, IP renewal, network services, Winsock, TCP/IP, and Wi-Fi reset options |
| Self-test and support | Check toolkit components and create a support bundle containing logs and system information |

Feature availability depends on the Windows edition, installed optional components, network environment, permissions, and whether remote services are configured. The user manual describes the available pages and workflows in more detail.

## Screenshots

Screenshots have not yet been added to this repository. Add current screenshots of the running application here when they are available. Avoid using mock-ups as evidence of implemented functionality.

## Requirements

### Supported environment

- Windows 10 or Windows 11.
- Windows PowerShell 5.1.
- .NET Framework components required by Windows Forms and the charting interface.
- A local Windows account. Administrator access is needed for many configuration and maintenance operations.

The toolkit uses Windows components such as Windows Forms, CIM, NetTCPIP, NetAdapter, NetSecurity, DnsClient, ScheduledTasks, and related PowerShell modules.

### Optional components and permissions

| Function | Additional requirement |
|---|---|
| Network and computer inspection | Standard user access is sufficient for many read-only checks |
| Network configuration, firewall changes, service control, and system repair | Administrator privileges |
| DHCP server management | RSAT DHCP Server Tools |
| Remote administration and fleet health | WinRM/PowerShell remoting configured on target computers, appropriate permissions, and network access |
| Wi-Fi functions | Wireless LAN service and a supported Wi-Fi adapter |
| Scheduled tasks with highest privileges | Administrator privileges |
| Public IP lookup, website tests, speed test, and Windows Update search | Internet access |

Some tools may return limited information when run without elevation or when the relevant Windows feature is unavailable.

## Installation and launch

1. Download the repository using **Code → Download ZIP**, or clone it:

   ```powershell
   git clone https://github.com/christopher-mulenga/Otrava-IT-Toolkit.git
   cd Otrava-IT-Toolkit
   ```

2. Keep the complete folder structure intact. The application expects `Main.ps1`, `Config\`, and `Modules\` to remain together. Do not copy only the main script.

3. Start the application by double-clicking `Launch.bat`.

4. To perform tasks that require elevation, right-click `Launch.bat` and select **Run as administrator**, or use the administrator relaunch option in the application.

The launcher starts Windows PowerShell with `-NoProfile`, `-ExecutionPolicy Bypass` for that process, and `-STA` for the Windows Forms interface. It also attempts to unblock files in the toolkit folder. Review the scripts before running them, particularly when obtaining the project from an untrusted source.

### Alternative: run from PowerShell

From the project directory:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -File ".\Main.ps1"
```

If startup fails, check the error displayed by the application and the generated `startup-error.log`, if present.

## Project structure

```text
Otrava-IT-Toolkit/
├── Assets/                 # Application assets
├── Backups/                # Generated configuration backups
├── Config/
│   └── Settings.ps1        # Application settings and paths
├── Documentation/          # Installation, user, admin and testing guides
├── Logs/                   # Application activity logs
├── Modules/                # PowerShell feature modules
├── Reports/                # Generated reports
├── Launch.bat              # Windows launcher
├── Main.ps1                # Main Windows Forms application
└── Run-Scheduled.ps1       # Headless scheduled-maintenance runner
```

The `Logs`, `Reports`, and `Backups` directories are used for generated data. The application may create these folders when it starts.

## Documentation

The `Documentation` directory contains additional guidance:

| Document | Description |
|---|---|
| [Installation Guide](Documentation/01-Installation-Guide.md) | How to install and launch the toolkit |
| [User Manual](Documentation/02-User-Manual.md) | Description of application pages and common operations |
| [Administrator Manual](Documentation/03-Administrator-Manual.md) | Administrative operations and elevated tasks |
| [Troubleshooting Guide](Documentation/04-Troubleshooting-Guide.md) | Common problems and troubleshooting guidance |
| [Requirements](Documentation/05-Requirements.md) | Platform, PowerShell, and optional component requirements |
| [Testing Instructions](Documentation/06-Testing-Instructions.md) | Suggested manual test procedures |
| [Packaging Guide](Documentation/07-Packaging-Guide.md) | Optional packaging as an executable using ps2exe |

## Reports and generated files

- Reports are saved in the configured reports directory, which defaults to `Reports\`.
- Activity logs are stored in `Logs\`.
- Network configuration backups are stored in `Backups\`.
- Table exports can be generated in HTML, CSV, and TXT formats.
- The support-bundle function packages diagnostic logs and system information. Review the contents before sharing them because diagnostic files can contain information about the computer and network.

Do not commit generated reports, logs, backups, support bundles, or other files containing private system information unless there is a specific reason and they have been reviewed.

## Safety and responsible use

This toolkit can inspect and modify Windows network and system settings. Use it only on computers and networks that you own or are authorised to administer.

- Review a proposed change before confirming it.
- Create a backup before changing important network configuration.
- Test potentially disruptive operations in a lab or on a non-critical computer first.
- Do not run network discovery or remote-administration functions against systems without permission.
- Remote administration requires appropriate credentials, permissions, and WinRM configuration.
- Some operations can interrupt connectivity or affect running services.
- Security-audit results are diagnostic findings, not a guarantee that a computer is secure.
- Review support bundles and exported reports before sending them to another person.

The toolkit is an IT support utility. It does not replace a full endpoint-management, monitoring, backup, or enterprise security platform.

## Testing

Manual testing procedures are provided in [Documentation/06-Testing-Instructions.md](Documentation/06-Testing-Instructions.md). The guide recommends testing both as a standard user and as an administrator, and using a test machine or virtual machine for potentially disruptive configuration changes.

The presence of testing instructions does not mean every feature has been independently tested on every Windows edition or hardware configuration. Record the Windows version, PowerShell version, permissions, and test result when reporting an issue.

## Packaging as an executable

The project includes an optional guide for packaging the script with the community `ps2exe` module. This is not required to run the toolkit.

Compiled PowerShell executables may trigger antivirus warnings, especially when unsigned. Review the packaging instructions, test the output, and consider code signing before distributing an executable. Keep the `Config`, `Modules`, and scheduled runner files alongside the executable as described in the packaging guide.

## Contributing and issue reports

Bug reports, usability suggestions, and code contributions are welcome.

When reporting a problem, include:

- Windows edition and version.
- Windows PowerShell version (for example, the output of `$PSVersionTable`).
- Whether the toolkit was started as a standard user or administrator.
- The application page and operation involved.
- The exact error message and relevant log excerpt, after removing usernames, IP addresses, hostnames, and other private information where necessary.
- Steps to reproduce the problem.

Do not attach passwords, private keys, authentication tokens, or unredacted support bundles to public issues.

## License

This project is licensed under the **MIT License**. See the [LICENSE](LICENSE) file for the full terms.

The MIT License applies to the project code unless a file or component states otherwise. Windows, .NET, PowerShell, third-party tools, fonts, icons, and other external components remain subject to their respective licenses and terms.

## Maintainer

**Otrava Technologies**  
Email: [otrava.it@gmail.com](mailto:otrava.it@gmail.com)  
GitHub: [christopher-mulenga](https://github.com/christopher-mulenga)

---

If you find the toolkit useful, consider giving the repository a star and sharing constructive feedback.
