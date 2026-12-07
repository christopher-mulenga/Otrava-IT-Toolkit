function Invoke-Dhcp { param([string]$Action,[string]$Server,[string]$Scope,[string]$Ip,[string]$Mac,[string]$Name,[string]$Router,[string]$Dns,[string]$BackupDir)
  $row = { param($s,$d) [pscustomobject]@{Action=$Action;Status=$s;Detail=$d} }
  if(-not $Server){ $Server=$env:COMPUTERNAME }
  try{
    if($Action -notin 'Config','Events','Diagnose' -and -not (Get-Module -ListAvailable DhcpServer)){ & $row 'Unavailable' 'DHCP Server tools are not installed. Install "RSAT: DHCP Server Tools" (Windows 10/11) or the DHCP Server role (Windows Server).'; return }
    if($Action -in 'AddReservation','RemoveReservation','SetOptions'){   # refuse to change the server without a backup
      $bk=Join-Path $BackupDir ('dhcp-{0}-{1:yyyyMMdd-HHmmss}.xml' -f $Server,(Get-Date))
      try{ Export-DhcpServer -ComputerName $Server -File $bk -Leases -Force -ErrorAction Stop }catch{ & $row 'Failed' "Backup of the DHCP server failed, so nothing was changed: $($_.Exception.Message)"; return } }
    switch($Action){
      'Config' { Get-CimInstance Win32_NetworkAdapterConfiguration -Filter 'IPEnabled=True' | Select-Object Description,DHCPEnabled,DHCPServer,DHCPLeaseObtained,DHCPLeaseExpires,@{n='IPAddress';e={$_.IPAddress -join ', '}},@{n='DNS';e={$_.DNSServerSearchOrder -join ', '}} }
      'Events' { $e=@(Get-WinEvent -FilterHashtable @{LogName='System';ProviderName='Microsoft-Windows-DHCP-Client';StartTime=(Get-Date).AddDays(-7)} -MaxEvents 100 -ErrorAction SilentlyContinue)
                 if(-not $e){ & $row 'Info' 'No DHCP client events in the last 7 days.' } else { $e | Select-Object TimeCreated,LevelDisplayName,Id,@{n='Message';e={($_.Message -split "`n")[0]}} } }
      'Diagnose' {
        $cfg=@(Get-CimInstance Win32_NetworkAdapterConfiguration -Filter 'IPEnabled=True' | Where-Object { $_.DHCPEnabled })
        if(-not $cfg){ & $row 'Info' 'No active adapter uses DHCP (static addressing).' }
        foreach($c in $cfg){ $ip=@($c.IPAddress | Where-Object { $_ -match '^\d' })[0]
          if($ip -like '169.254.*'){ & $row 'FAIL' "$($c.Description): self-assigned (APIPA) address $ip - no DHCP server answered. Check cable/Wi-Fi, VLAN, DHCP relay and that the server scope has free addresses. Then Release and Renew." }
          else { & $row 'PASS' "$($c.Description): $ip from $($c.DHCPServer), lease expires $($c.DHCPLeaseExpires)"
                 $ok=try{ (New-Object Net.NetworkInformation.Ping).Send($c.DHCPServer,2000).Status -eq 'Success' }catch{ $false }
                 & $row $(if($ok){'PASS'}else{'WARN'}) $(if($ok){"DHCP server $($c.DHCPServer) answers ping."}else{"DHCP server $($c.DHCPServer) does not answer ping (it may block ICMP)."}) } }
        $n=@(Get-WinEvent -FilterHashtable @{LogName='System';ProviderName='Microsoft-Windows-DHCP-Client';Level=2,3;StartTime=(Get-Date).AddDays(-7)} -ErrorAction SilentlyContinue).Count
        & $row $(if($n){'WARN'}else{'PASS'}) "$n DHCP client warning/error event(s) in the last 7 days." }
      'Scopes'     { Get-DhcpServerv4Scope -ComputerName $Server -ErrorAction Stop | Select-Object ScopeId,Name,SubnetMask,StartRange,EndRange,State,@{n='LeaseDuration';e={[string]$_.LeaseDuration}} }
      'ScopeStats' { Get-DhcpServerv4ScopeStatistics -ComputerName $Server -ErrorAction Stop | Select-Object ScopeId,Free,InUse,Reserved,PercentageInUse }
      'Stats'      { Get-DhcpServerv4Statistics -ComputerName $Server -ErrorAction Stop | Select-Object TotalScopes,TotalAddresses,AddressesInUse,AddressesAvailable,PercentageInUse,Discovers,Offers,Requests,Acks,Naks,Declines }
      'Leases'     { Get-DhcpServerv4Lease -ComputerName $Server -ScopeId $Scope -ErrorAction Stop | Select-Object IPAddress,ClientId,HostName,AddressState,LeaseExpiryTime }
      'Free'       { Get-DhcpServerv4FreeIPAddress -ComputerName $Server -ScopeId $Scope -NumAddress 20 -ErrorAction Stop | ForEach-Object { [pscustomobject]@{FreeAddress=[string]$_} } }
      'Reservations' { Get-DhcpServerv4Reservation -ComputerName $Server -ScopeId $Scope -ErrorAction Stop | Select-Object IPAddress,ClientId,Name,Description }
      'Options'    { Get-DhcpServerv4OptionValue -ComputerName $Server -ScopeId $Scope -ErrorAction Stop | Select-Object OptionId,Name,@{n='Value';e={$_.Value -join ', '}} }
      'AddReservation'    { Add-DhcpServerv4Reservation -ComputerName $Server -ScopeId $Scope -IPAddress $Ip -ClientId $Mac -Name $(if($Name){$Name}else{$Ip}) -ErrorAction Stop; & $row 'Done' "Reservation $Ip for $Mac added. Server backup: $bk" }
      'RemoveReservation' { Remove-DhcpServerv4Reservation -ComputerName $Server -IPAddress $Ip -ErrorAction Stop; & $row 'Done' "Reservation $Ip removed. Server backup: $bk" }
      'SetOptions' { if($Router){ Set-DhcpServerv4OptionValue -ComputerName $Server -ScopeId $Scope -Router $Router -ErrorAction Stop }
                     if($Dns){ Set-DhcpServerv4OptionValue -ComputerName $Server -ScopeId $Scope -DnsServer ($Dns -split '\s*,\s*') -ErrorAction Stop }
                     & $row 'Done' "Scope options updated for $Scope. Server backup: $bk" }
    }
  } catch { & $row 'Failed' $_.Exception.Message } }
