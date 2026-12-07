function Get-DashboardData {
  $os  = Get-CimInstance Win32_OperatingSystem
  $cfg = Get-NetIPConfiguration -ErrorAction SilentlyContinue | Where-Object { $_.IPv4DefaultGateway -and $_.NetAdapter.Status -eq 'Up' } | Select-Object -First 1
  $cpu = [int](Get-CimInstance Win32_Processor | Measure-Object LoadPercentage -Average).Average
  $ram = [int][math]::Round((1 - $os.FreePhysicalMemory / $os.TotalVisibleMemorySize) * 100)
  $dk  = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'"
  $dsk = [int][math]::Round((1 - $dk.FreeSpace / $dk.Size) * 100)
  $up  = (Get-Date) - $os.LastBootUpTime
  $fw  = try{ (Get-NetFirewallProfile -ErrorAction Stop | ForEach-Object { "$($_.Name): $(if($_.Enabled){'On'}else{'Off'})" }) -join '  ' }catch{ 'Unavailable' }
  $av  = try{ (Get-CimInstance -Namespace root/SecurityCenter2 -ClassName AntivirusProduct -ErrorAction Stop).displayName -join ', ' }catch{ 'Not reported (Server / no Security Center)' }
  if(-not $av){ $av = 'None detected' }
  $net = try{ (New-Object Net.NetworkInformation.Ping).Send('1.1.1.1',2000).Status -eq 'Success' }catch{ $false }
  $na  = @(Get-NetAdapter -ErrorAction SilentlyContinue)
  [pscustomobject][ordered]@{
    'Computer'=$env:COMPUTERNAME; 'User'="$env:USERDOMAIN\$env:USERNAME"; 'Windows'="$($os.Caption) ($($os.Version))"
    'IP Address'=$(if($cfg){ $cfg.IPv4Address.IPAddress -join ', ' }else{ 'None' })
    'MAC Address'=$(if($cfg){ $cfg.NetAdapter.MacAddress }else{ 'n/a' })
    'Gateway'=$(if($cfg){ $cfg.IPv4DefaultGateway.NextHop }else{ 'None' })
    'DNS Servers'=$(if($cfg){ $cfg.DNSServer.ServerAddresses -join ', ' }else{ 'None' })
    'Adapters'="$(@($na | Where-Object Status -eq 'Up').Count) up / $($na.Count) total"
    'Internet'=$(if($net){ 'Online' }else{ 'Offline' })
    'CPU'="$cpu %"; 'RAM'="$ram %"; 'Disk'="$dsk % ($env:SystemDrive)"
    'Uptime'='{0}d {1}h {2}m' -f $up.Days,$up.Hours,$up.Minutes
    'Firewall'=$fw; 'Antivirus'=$av
  }
}
