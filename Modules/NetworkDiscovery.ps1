function Invoke-Discovery { param([string]$Cidr,[int]$TimeoutMs=800,[int]$Threads=32,[int]$DelayMs=0,[int[]]$Ports=@())
  $parts=$Cidr -split '/'; $pf=[int]$parts[1]
  $b=([Net.IPAddress]::Parse($parts[0])).GetAddressBytes(); [array]::Reverse($b); $n=[BitConverter]::ToUInt32($b,0)
  $mask=[uint32]([math]::Pow(2,32)-[math]::Pow(2,32-$pf)); $net=[uint32]($n -band $mask); $count=[uint32]([math]::Pow(2,32-$pf))
  $ips=for($i=1;$i -lt ($count-1);$i++){ $bb=[BitConverter]::GetBytes([uint32]($net+$i)); [array]::Reverse($bb); ([Net.IPAddress]$bb).ToString() }
  $work={ param($ip,$to,$ports)
    $r=[pscustomobject]@{IP=$ip;Up=$false;Ms='';Host='';Open=''}
    try{ $p=(New-Object Net.NetworkInformation.Ping).Send($ip,$to); if($p.Status -eq 'Success'){ $r.Up=$true; $r.Ms=$p.RoundtripTime } }catch{}
    if($r.Up){
      try{ $r.Host=([Net.Dns]::GetHostEntry($ip)).HostName }catch{}
      $o=@(); foreach($pt in $ports){ $c=New-Object Net.Sockets.TcpClient; try{ $a=$c.BeginConnect($ip,$pt,$null,$null); if($a.AsyncWaitHandle.WaitOne($to) -and $c.Connected){ $o+=$pt } }catch{} finally{ $c.Close() } }
      $r.Open=$o -join ',' }
    $r }
  $pool=[runspacefactory]::CreateRunspacePool(1,$Threads); $pool.Open(); $jobs=@()
  foreach($ip in $ips){   # launches are paced by DelayMs so the scan stays rate-limited
    $ps=[powershell]::Create(); $ps.RunspacePool=$pool; [void]$ps.AddScript($work).AddArgument($ip).AddArgument($TimeoutMs).AddArgument($Ports)
    $jobs+=[pscustomobject]@{PS=$ps;H=$ps.BeginInvoke()}; if($DelayMs -gt 0){ Start-Sleep -Milliseconds $DelayMs } }
  $res=@(foreach($j in $jobs){ $j.PS.EndInvoke($j.H); $j.PS.Dispose() }); $pool.Close()
  $up=@($res | Where-Object { $_.Up })
  if(-not $up){ [pscustomobject]@{IP=$Cidr;Hostname='';MAC='';ResponseMs='';OpenPorts='';Note='No responding hosts (hosts may block ping)'}; return }
  $arp=@{}; Get-NetNeighbor -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.LinkLayerAddress -and $_.LinkLayerAddress -ne '00-00-00-00-00-00' } | ForEach-Object { $arp[$_.IPAddress]=$_.LinkLayerAddress }
  $dupes=@($up | ForEach-Object { $arp[$_.IP] } | Where-Object { $_ } | Group-Object | Where-Object { $_.Count -gt 1 } | ForEach-Object { $_.Name })
  $up | Sort-Object { [version]$_.IP } | ForEach-Object { $m=$arp[$_.IP]; $note=''; if($m -and ($m -in $dupes)){ $note='Same MAC as another IP: possible duplicate, multi-homed host or proxy ARP' }
    [pscustomobject]@{IP=$_.IP;Hostname=$_.Host;MAC=$m;ResponseMs=$_.Ms;OpenPorts=$_.Open;Note=$note} } }
