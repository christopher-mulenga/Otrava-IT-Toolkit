function Test-IPv4([string]$s){ $a=$null; return ([Net.IPAddress]::TryParse($s,[ref]$a) -and $a.AddressFamily -eq 'InterNetwork' -and $s -match '^\d{1,3}(\.\d{1,3}){3}$') }

function Test-SameSubnet($a,$b,[int]$p){
  $m=[uint32]([math]::Pow(2,32)-[math]::Pow(2,32-$p))
  $x=[BitConverter]::ToUInt32([byte[]]([Net.IPAddress]$a).GetAddressBytes()[3..0],0)
  $y=[BitConverter]::ToUInt32([byte[]]([Net.IPAddress]$b).GetAddressBytes()[3..0],0)
  return (($x -band $m) -eq ($y -band $m)) }

function Get-IPv4Snapshot { param($Alias)
  $i=Get-NetIPInterface -InterfaceAlias $Alias -AddressFamily IPv4 -ErrorAction Stop
  $a=Get-NetIPAddress -InterfaceAlias $Alias -AddressFamily IPv4 -ErrorAction SilentlyContinue | Select-Object -First 1
  $g=(Get-NetRoute -InterfaceAlias $Alias -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Select-Object -First 1).NextHop
  $d=(Get-DnsClientServerAddress -InterfaceAlias $Alias -AddressFamily IPv4).ServerAddresses
  [pscustomobject]@{Alias=$Alias;Dhcp=($i.Dhcp -eq 'Enabled');Ip=$a.IPAddress;Prefix=$a.PrefixLength;Gateway=$g;Dns=@($d)} }

function Set-IPv4 { param($Alias,[bool]$Dhcp,$Ip,$Prefix,$Gw,$Dns)
  Get-NetRoute -InterfaceAlias $Alias -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Remove-NetRoute -Confirm:$false -ErrorAction SilentlyContinue
  Get-NetIPAddress -InterfaceAlias $Alias -AddressFamily IPv4 -ErrorAction SilentlyContinue | Remove-NetIPAddress -Confirm:$false -ErrorAction SilentlyContinue
  if($Dhcp){
    Set-NetIPInterface -InterfaceAlias $Alias -AddressFamily IPv4 -Dhcp Enabled -ErrorAction Stop
    Set-DnsClientServerAddress -InterfaceAlias $Alias -ResetServerAddresses -ErrorAction Stop
  } else {
    Set-NetIPInterface -InterfaceAlias $Alias -AddressFamily IPv4 -Dhcp Disabled -ErrorAction Stop
    $p=@{InterfaceAlias=$Alias;IPAddress=$Ip;PrefixLength=[int]$Prefix;AddressFamily='IPv4';ErrorAction='Stop'}
    if($Gw){ $p.DefaultGateway=$Gw }
    [void](New-NetIPAddress @p)
    if($Dns){ Set-DnsClientServerAddress -InterfaceAlias $Alias -ServerAddresses $Dns -ErrorAction Stop }
  } }

function Invoke-NetConfig { param([string]$Action,[string]$Alias,[string]$Ip,[int]$Prefix,[string]$Gateway,[string[]]$Dns,[string]$BackupDir)
  $row = { param($s,$d) [pscustomobject]@{Action=$Action;Adapter=$Alias;Status=$s;Detail=$d} }
  try{
    switch($Action){
      { $_ -in 'Static','DHCP','SetDns','ResetDns' } {
        $snap = Get-IPv4Snapshot $Alias
        $f = Join-Path $BackupDir ('{0}-{1:yyyyMMdd-HHmmss}.json' -f ($Alias -replace '\W','_'),(Get-Date))
        $snap | ConvertTo-Json | Set-Content $f -Encoding UTF8
        try{
          switch($Action){
            'Static'  { Set-IPv4 $Alias $false $Ip $Prefix $Gateway $Dns }
            'DHCP'    { Set-IPv4 $Alias $true }
            'SetDns'  { Set-DnsClientServerAddress -InterfaceAlias $Alias -ServerAddresses $Dns -ErrorAction Stop }
            'ResetDns'{ Set-DnsClientServerAddress -InterfaceAlias $Alias -ResetServerAddresses -ErrorAction Stop }
          }
          & $row 'Applied' "Done. Previous settings saved to $f"
        } catch {
          $why=$_.Exception.Message
          if($Action -in 'SetDns','ResetDns'){ if($snap.Dhcp -or -not $snap.Dns){ Set-DnsClientServerAddress -InterfaceAlias $Alias -ResetServerAddresses } else { Set-DnsClientServerAddress -InterfaceAlias $Alias -ServerAddresses $snap.Dns } }
          else { Set-IPv4 $Alias $snap.Dhcp $snap.Ip $snap.Prefix $snap.Gateway $snap.Dns }
          & $row 'Rolled back' "Change failed ($why). Previous settings were restored."
        } }
      'Release'     { & $row 'Done' ((ipconfig /release "$Alias" 2>&1 | Out-String).Trim()) }
      'Renew'       { & $row 'Done' ((ipconfig /renew "$Alias" 2>&1 | Out-String).Trim()) }
      'FlushDns'    { Clear-DnsClientCache -ErrorAction Stop; & $row 'Done' 'DNS resolver cache cleared.' }
      'RegisterDns' { Register-DnsClient -ErrorAction Stop; & $row 'Done' 'DNS registration requested.' }
      'Enable'      { Enable-NetAdapter -Name $Alias -Confirm:$false -ErrorAction Stop; & $row 'Done' 'Adapter enabled.' }
      'Disable'     { Disable-NetAdapter -Name $Alias -Confirm:$false -ErrorAction Stop; & $row 'Done' 'Adapter disabled.' }
      'Restart'     { Restart-NetAdapter -Name $Alias -Confirm:$false -ErrorAction Stop; & $row 'Done' 'Adapter restarted.' }
    }
  } catch { & $row 'Failed' $_.Exception.Message }
}
