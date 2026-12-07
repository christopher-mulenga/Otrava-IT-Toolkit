function Invoke-Audit {
  $R=New-Object Collections.ArrayList
  $rank=@{Critical=0;High=1;Medium=2;Low=3;Informational=4}
  $add ={ param($sev,$cat,$find,$det,$rec) [void]$R.Add([pscustomobject]@{Rank=$rank[$sev];Severity=$sev;Category=$cat;Finding=$find;Detail=$det;Recommendation=$rec}) }
  $safe={ param($name,[scriptblock]$sb) try{ & $sb }catch{ & $add 'Informational' $name 'Check could not run' $_.Exception.Message 'Run as Administrator, or the feature may not exist on this Windows edition.' } }
  $admin=([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
  if(-not $admin){ & $add 'Informational' 'Audit' 'Not running as Administrator' 'Event log, SMB and driver checks may be incomplete.' 'Relaunch the toolkit as Administrator for a full audit.' }

  & $safe 'Firewall' { $p=@(Get-NetFirewallProfile); foreach($x in $p){ if([string]$x.Enabled -eq 'False'){ $sev=if($x.Name -eq 'Public'){'Critical'}else{'High'}; & $add $sev 'Firewall' "Firewall disabled on the $($x.Name) profile" 'Windows Firewall is turned off.' 'Firewall page > Enable Firewall.' } }
    if(@($p | Where-Object { [string]$_.Enabled -eq 'True' }).Count -eq $p.Count){ & $add 'Informational' 'Firewall' 'All firewall profiles are enabled' '' '' } }
  & $safe 'Antivirus' { $m=Get-MpComputerStatus -ErrorAction Stop; $age=((Get-Date)-$m.AntivirusSignatureLastUpdated).Days
    if(-not $m.RealTimeProtectionEnabled){ & $add 'High' 'Antivirus' 'Defender real-time protection is off' '' 'Enable real-time protection, or confirm another antivirus is active.' }
    if($age -gt 7){ & $add 'Medium' 'Antivirus' "Defender signatures are $age days old" '' 'Update protection definitions.' }
    else { & $add 'Informational' 'Antivirus' "Windows Defender active, signatures $age day(s) old" '' '' } }
  & $safe 'Antivirus' { foreach($a in (Get-CimInstance -Namespace root/SecurityCenter2 -ClassName AntivirusProduct -ErrorAction Stop)){ & $add 'Informational' 'Antivirus' "Registered product: $($a.displayName)" '' '' } }
  & $safe 'Remote access' {
    if((Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server').fDenyTSConnections -eq 0){
      if((Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server\WinStations\RDP-Tcp').UserAuthentication -eq 0){ & $add 'High' 'Remote access' 'RDP enabled without Network Level Authentication' '' 'Require NLA in System Properties > Remote.' }
      else { & $add 'Medium' 'Remote access' 'Remote Desktop (RDP) is enabled' 'Reachable if TCP 3389 is open.' 'Disable it if unused, or restrict access with firewall rules or a VPN.' } }
    else { & $add 'Informational' 'Remote access' 'Remote Desktop is disabled' '' '' }
    if((Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Remote Assistance' -ErrorAction SilentlyContinue).fAllowToGetHelp -eq 1){ & $add 'Low' 'Remote access' 'Remote Assistance is enabled' '' 'Disable it if not needed.' }
    $w=Get-Service WinRM -ErrorAction SilentlyContinue; if($w -and $w.Status -eq 'Running'){ & $add 'Informational' 'Remote access' 'WinRM (PowerShell Remoting) is running' '' 'Expected on managed computers; restrict by firewall.' } }
  & $safe 'SMB' { $c=Get-SmbServerConfiguration -ErrorAction Stop
    if($c.EnableSMB1Protocol){ & $add 'Critical' 'SMB' 'SMBv1 is enabled' 'Legacy protocol with known critical vulnerabilities.' 'Disable SMBv1 (Windows Features or Set-SmbServerConfiguration).' } else { & $add 'Informational' 'SMB' 'SMBv1 is disabled' '' '' }
    if(-not $c.RequireSecuritySignature){ & $add 'Low' 'SMB' 'SMB signing is not required' '' 'Require SMB signing where compatible.' } }
  & $safe 'Shares' { $s=@(Get-SmbShare -ErrorAction Stop | Where-Object { $_.Name -notmatch '\$$' })
    if($s.Count){ & $add 'Medium' 'Shares' "$($s.Count) non-default network share(s)" (($s.Name) -join ', ') 'Review share and NTFS permissions; remove unneeded shares.' } else { & $add 'Informational' 'Shares' 'No custom network shares' '' '' } }
  & $safe 'Accounts' { $a=@(Get-LocalGroupMember Administrators -ErrorAction Stop); $sev=if($a.Count -gt 3){'Medium'}else{'Informational'}
    & $add $sev 'Accounts' "$($a.Count) member(s) in the local Administrators group" (($a.Name) -join ', ') 'Keep administrator membership to the minimum needed.'
    $g=Get-LocalUser Guest -ErrorAction SilentlyContinue; if($g -and $g.Enabled){ & $add 'Medium' 'Accounts' 'Guest account is enabled' '' 'Disable the Guest account.' } }
  & $safe 'Ports' { $l=@(Get-NetTCPConnection -State Listen | Where-Object { $_.LocalAddress -in '0.0.0.0','::' })
    $risky=@{23='Telnet';21='FTP';5900='VNC';445='SMB';139='NetBIOS';3389='RDP';5985='WinRM';135='RPC'}
    foreach($k in $risky.Keys){ if($l.LocalPort -contains $k){ $sev=if($k -in 23,21,5900){'High'}else{'Medium'}; & $add $sev 'Ports' "$($risky[$k]) (TCP $k) listens on all interfaces" 'Reachable from the network unless the firewall blocks it.' 'Disable the service or restrict it with a firewall rule.' } }
    & $add 'Informational' 'Ports' "$($l.Count) TCP port(s) listening on all interfaces" '' 'Review in Network Information > Listening Ports.' }
  & $safe 'Interfaces' { Get-NetAdapter | Where-Object { $_.Status -eq 'Up' -and -not $_.HardwareInterface } | ForEach-Object { & $add 'Informational' 'Interfaces' "Virtual adapter active: $($_.Name)" $_.InterfaceDescription 'Confirm this VPN / VM / hypervisor adapter is expected.' } }
  & $safe 'Processes' { $h=@(Get-CimInstance Win32_Process | Where-Object { $_.ExecutablePath -match '\\(Temp|Downloads)\\' })
    foreach($p in ($h | Select-Object -First 15)){ & $add 'Medium' 'Processes' "Process running from a temp/download folder: $($p.Name)" $p.ExecutablePath 'Verify the file is legitimate and scan it with antivirus.' }
    if(-not $h){ & $add 'Informational' 'Processes' 'No processes running from temp or download folders' '' '' } }
  & $safe 'Drivers' { foreach($d in @(Get-CimInstance Win32_PnPSignedDriver | Where-Object { $_.DeviceClass -eq 'NET' -and $_.DriverDate -and $_.DriverDate -lt (Get-Date).AddYears(-3) })){
      & $add 'Low' 'Drivers' "Network driver older than 3 years: $($d.DeviceName)" "Version $($d.DriverVersion), dated $($d.DriverDate.ToString('yyyy-MM-dd'))" 'Check the manufacturer or Windows Update for a newer driver.' } }
  if($admin){ & $safe 'Event logs' { $n=@(Get-WinEvent -FilterHashtable @{LogName='Security';Id=4625;StartTime=(Get-Date).AddDays(-1)} -ErrorAction SilentlyContinue).Count
      if($n -gt 20){ & $add 'Medium' 'Event logs' "$n failed logon attempts in the last 24 hours" '' 'Check for password guessing; review source addresses in the Security log.' } else { & $add 'Informational' 'Event logs' "$n failed logon attempt(s) in the last 24 hours" '' '' } } }
  & $safe 'Event logs' { $n=@(Get-WinEvent -FilterHashtable @{LogName='System';ProviderName='Tcpip';Id=4199;StartTime=(Get-Date).AddDays(-30)} -ErrorAction SilentlyContinue).Count
    if($n){ & $add 'Medium' 'Event logs' "$n IP address conflict event(s) in 30 days" 'Tcpip event 4199.' 'Find the duplicate address with Network Discovery and fix DHCP / static assignments.' } else { & $add 'Informational' 'Event logs' 'No IP conflicts logged in 30 days' '' '' } }
  & $safe 'Event logs' { $n=@(Get-WinEvent -FilterHashtable @{LogName='System';ProviderName='Microsoft-Windows-DHCP-Client';Level=2,3;StartTime=(Get-Date).AddDays(-7)} -ErrorAction SilentlyContinue).Count
    if($n){ & $add 'Low' 'Event logs' "$n DHCP client warning/error event(s) in 7 days" '' 'Check the DHCP server and network connection.' } }

  $sum=(@('Critical','High','Medium','Low','Informational') | ForEach-Object { $t=$_; "$t`: $(@($R | Where-Object { $_.Severity -eq $t }).Count)" }) -join '    '
  [void]$R.Add([pscustomobject]@{Rank=-1;Severity='Informational';Category='Summary';Finding='Audit complete';Detail=$sum;Recommendation="Computer $env:COMPUTERNAME, $(Get-Date -Format 'yyyy-MM-dd HH:mm')"})
  $R | Sort-Object Rank,Category | Select-Object Severity,Category,Finding,Detail,Recommendation }
