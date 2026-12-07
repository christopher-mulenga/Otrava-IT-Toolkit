function Invoke-Remote { param([string]$Computer,[string]$Action,[string]$Name,[object]$Cred)
  $row = { param($s,$d) [pscustomobject]@{Computer=$Computer;Action=$Action;Status=$s;Detail=$d} }
  $ic  = @{ComputerName=$Computer;ErrorAction='Stop'}; if($Cred){ $ic.Credential=$Cred }   # current user by default; alternate credentials are never stored
  try{
    if($Action -eq 'Test'){
      $p=try{ (New-Object Net.NetworkInformation.Ping).Send($Computer,2000).Status }catch{ 'Error' }
      & $row $(if($p -eq 'Success'){'PASS'}else{'FAIL'}) "Ping: $p"
      $c=New-Object Net.Sockets.TcpClient; $ok=$false
      try{ $a=$c.BeginConnect($Computer,5985,$null,$null); $ok=($a.AsyncWaitHandle.WaitOne(2500) -and $c.Connected) }catch{} finally{ $c.Close() }
      & $row $(if($ok){'PASS'}else{'FAIL'}) "WinRM port 5985 $(if($ok){'open'}else{'closed or filtered'})"
      try{ [void](Test-WSMan -ComputerName $Computer -ErrorAction Stop); & $row 'PASS' 'WinRM service responds' }catch{ & $row 'FAIL' "WinRM: $($_.Exception.Message)" }
      return }
    try{ [void](Test-WSMan -ComputerName $Computer -ErrorAction Stop) }
    catch{ & $row 'WinRM unavailable' "Cannot reach WinRM on $Computer. On the remote PC run 'Enable-PSRemoting -Force' as Administrator, allow TCP 5985 in its firewall, and for non-domain PCs add it to TrustedHosts. Detail: $($_.Exception.Message)"; return }
    switch($Action){
      'SysInfo'   { Invoke-Command @ic -ScriptBlock { $o=Get-CimInstance Win32_OperatingSystem; $s=Get-CimInstance Win32_ComputerSystem; [pscustomobject]@{Computer=$env:COMPUTERNAME;OS=$o.Caption;Version=$o.Version;Model=$s.Model;'RAM GB'=[math]::Round($s.TotalPhysicalMemory/1GB,1);LastBoot=$o.LastBootUpTime;LoggedOnUser=$s.UserName} } }
      'IPConfig'  { Invoke-Command @ic -ScriptBlock { Get-NetIPAddress -AddressFamily IPv4 | Select-Object InterfaceAlias,IPAddress,PrefixLength; } }
      'Processes' { Invoke-Command @ic -ScriptBlock { Get-Process | Sort-Object WorkingSet64 -Descending | Select-Object -First 40 Name,Id,@{n='MemoryMB';e={[math]::Round($_.WorkingSet64/1MB)}} } }
      'Services'  { Invoke-Command @ic -ScriptBlock { Get-CimInstance Win32_Service | Select-Object Name,DisplayName,State,StartMode } }
      'Disks'     { Invoke-Command @ic -ScriptBlock { Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' | Select-Object DeviceID,@{n='SizeGB';e={[math]::Round($_.Size/1GB,1)}},@{n='FreeGB';e={[math]::Round($_.FreeSpace/1GB,1)}} } }
      'Events'    { Invoke-Command @ic -ScriptBlock { Get-WinEvent -FilterHashtable @{LogName='System';Level=1,2;StartTime=(Get-Date).AddDays(-1)} -MaxEvents 50 -ErrorAction SilentlyContinue | Select-Object TimeCreated,Id,ProviderName,@{n='Message';e={($_.Message -split "`n")[0]}} } }
      'Report'    { Invoke-Command @ic -ScriptBlock {
                      $o=Get-CimInstance Win32_OperatingSystem; $d=Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'"; $up=(Get-Date)-$o.LastBootUpTime
                      [pscustomobject]@{Computer=$env:COMPUTERNAME;OS=$o.Caption;Uptime=('{0}d {1}h' -f $up.Days,$up.Hours);'RAM used %'=[math]::Round(100-100*$o.FreePhysicalMemory/$o.TotalVisibleMemorySize);'System disk used %'=[math]::Round(100-100*$d.FreeSpace/$d.Size)
                        ;'Stopped auto services'=@(Get-CimInstance Win32_Service -Filter "StartMode='Auto' AND State<>'Running'").Count;'Firewall profiles off'=@(Get-NetFirewallProfile | Where-Object { [string]$_.Enabled -eq 'False' }).Count;'Time'=(Get-Date)} } }
      'RestartService' { Invoke-Command @ic -ArgumentList $Name -ScriptBlock { param($n) Restart-Service -Name $n -Force -ErrorAction Stop } ; & $row 'Done' "Service '$Name' restarted." }
      'Restart'   { Invoke-Command @ic -ScriptBlock { Restart-Computer -Force }; & $row 'Done' 'Restart command sent.' }
      'Shutdown'  { Invoke-Command @ic -ScriptBlock { Stop-Computer -Force };    & $row 'Done' 'Shutdown command sent.' }
    }
  } catch { & $row 'Failed' "$($_.Exception.Message)  (Access denied = account lacks admin rights on the remote PC; try alternate credentials.)" } }
