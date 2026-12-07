function Get-ConfigSnapshot {
  $sec=[ordered]@{}
  $do={ param($name,[scriptblock]$sb) $h=[ordered]@{}; try{ & $sb $h }catch{ $h['(could not read)']=$_.Exception.Message }; $sec[$name]=$h }
  & $do 'IP' { param($h) Get-NetIPConfiguration | ForEach-Object { $h[$_.InterfaceAlias]="IP $($_.IPv4Address.IPAddress -join ',') GW $($_.IPv4DefaultGateway.NextHop) DNS $($_.DNSServer.ServerAddresses -join ',')" } }
  & $do 'FirewallProfiles' { param($h) Get-NetFirewallProfile | ForEach-Object { $h[$_.Name]="Enabled $($_.Enabled), inbound $($_.DefaultInboundAction)" } }
  & $do 'FirewallRules' { param($h) Get-NetFirewallRule | ForEach-Object { $h[$_.Name]="$($_.DisplayName) | $($_.Enabled) | $($_.Action) | $($_.Direction)" } }
  & $do 'Services' { param($h) Get-CimInstance Win32_Service | ForEach-Object { $h[$_.Name]=[string]$_.StartMode } }
  & $do 'ListeningPorts' { param($h) Get-NetTCPConnection -State Listen | ForEach-Object { $h["TCP/$($_.LocalPort)"]=(Get-Process -Id $_.OwningProcess -ErrorAction SilentlyContinue).ProcessName } }
  & $do 'Shares' { param($h) Get-SmbShare | ForEach-Object { $h[$_.Name]=$_.Path } }
  & $do 'Admins' { param($h) Get-LocalGroupMember Administrators | ForEach-Object { $h[$_.Name]=[string]$_.ObjectClass } }
  [ordered]@{Computer=$env:COMPUTERNAME;Taken=(Get-Date).ToString('s');Sections=$sec} }

function Invoke-Snapshot { param([string]$Action,[string]$Path,[string]$Dir)
  $row={ param($s,$d) [pscustomobject]@{Action=$Action;Status=$s;Detail=$d} }
  try{
    $now=Get-ConfigSnapshot
    if($Action -eq 'Take'){
      $d=Join-Path $Dir 'snapshots'; [void](New-Item $d -ItemType Directory -Force); $f=Join-Path $d ('snapshot-{0}-{1:yyyyMMdd-HHmmss}.json' -f $env:COMPUTERNAME,(Get-Date))
      $now | ConvertTo-Json -Depth 5 | Set-Content $f -Encoding UTF8
      & $row 'Saved' ("$f  (" + (($now.Sections.Keys | ForEach-Object { "$_ $($now.Sections[$_].Count)" }) -join ', ') + ')')
    } else {
      $base=Get-Content $Path -Raw | ConvertFrom-Json; $n=0
      foreach($s in $now.Sections.Keys){
        $b=@{}; if($base.Sections.$s){ foreach($p in $base.Sections.$s.PSObject.Properties){ $b[$p.Name]=[string]$p.Value } }; $cur=$now.Sections[$s]
        foreach($k in $cur.Keys){ if(-not $b.ContainsKey($k)){ $n++; [pscustomobject]@{Section=$s;Change='Added';Item=$k;Before='';After=[string]$cur[$k]} } elseif($b[$k] -ne [string]$cur[$k]){ $n++; [pscustomobject]@{Section=$s;Change='Changed';Item=$k;Before=$b[$k];After=[string]$cur[$k]} } }
        foreach($k in $b.Keys){ if(-not $cur.Contains($k)){ $n++; [pscustomobject]@{Section=$s;Change='Removed';Item=$k;Before=$b[$k];After=''} } } }
      if(-not $n){ [pscustomobject]@{Section='-';Change='None';Item='No differences';Before='';After="Compared with snapshot from $($base.Taken)"} } }
  } catch { & $row 'Failed' $_.Exception.Message } }
