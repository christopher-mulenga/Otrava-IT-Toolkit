function Invoke-Diag { param([string]$Action,[string]$Target,[int]$Port=443)
  $row  = { param($t,$test,$s,$ms='',$loss='',$port='',$d='') [pscustomobject]@{Target=$t;Test=$test;Status=$s;ResponseMs=$ms;PacketLoss=$loss;Port=$port;Detail=$d} }
  $ping = { param($h,$n) $ok=@(); for($i=0;$i -lt $n;$i++){ try{ $r=(New-Object Net.NetworkInformation.Ping).Send($h,2000); if($r.Status -eq 'Success'){ $ok+=$r.RoundtripTime } }catch{} }
            $avg=''; if($ok.Count){ $avg=[math]::Round(($ok | Measure-Object -Average).Average,1) }
            [pscustomobject]@{Sent=$n;Ok=$ok.Count;Avg=$avg;Loss=[math]::Round(100*($n-$ok.Count)/$n)} }
  $ip = $null; $isIp = [Net.IPAddress]::TryParse($Target,[ref]$ip)
  switch($Action){
    'Ping' {
      $r = & $ping $Target 4
      $st='Reachable'; $d='OK'
      if($r.Ok -eq 0){ $st='Unreachable'; $d='No reply: host down, ICMP blocked, or no route.' } elseif($r.Loss -gt 0){ $d='Packet loss detected - check cabling, Wi-Fi signal or congestion.' }
      & $row $Target 'Ping (4 packets)' $st $r.Avg "$($r.Loss) %" '' $d }
    'Traceroute' {
      $hops = @((Test-NetConnection $Target -TraceRoute -WarningAction SilentlyContinue).TraceRoute)
      if(-not $hops){ & $row $Target 'Traceroute' 'Failed' '' '' '' 'No route information returned.' }
      for($i=0;$i -lt $hops.Count;$i++){ $h=$hops[$i]; if($h -eq '0.0.0.0'){ $h='* (no reply)' }; & $row $Target "Hop $($i+1)" 'Responded' '' '' '' $h } }
    'DNS Lookup' {
      try{ Resolve-DnsName $Target -ErrorAction Stop | ForEach-Object {
             $d = if($_.IPAddress){$_.IPAddress}elseif($_.NameHost){$_.NameHost}elseif($_.NameExchange){$_.NameExchange}else{($_.Strings -join ' ')}
             & $row $Target "DNS $($_.Type)" 'Resolved' '' '' '' $d } }
      catch{ & $row $Target 'DNS Lookup' 'Failed' '' '' '' "Could not resolve: $($_.Exception.Message)" } }
    'Reverse DNS' {
      if(-not $isIp){ & $row $Target 'Reverse DNS' 'Invalid' '' '' '' 'Reverse lookup needs an IP address.'; return }
      try{ Resolve-DnsName $Target -Type PTR -ErrorAction Stop | ForEach-Object { & $row $Target 'PTR' 'Resolved' '' '' '' $_.NameHost } }
      catch{ & $row $Target 'Reverse DNS' 'Failed' '' '' '' 'No PTR record found.' } }
    'Test Port' {
      $sw=[Diagnostics.Stopwatch]::StartNew(); $c=New-Object Net.Sockets.TcpClient
      try{ $a=$c.BeginConnect($Target,$Port,$null,$null)
           if($a.AsyncWaitHandle.WaitOne(3000) -and $c.Connected){ & $row $Target 'TCP Port' 'Open' $sw.ElapsedMilliseconds '' $Port 'Connection succeeded.' }
           else{ & $row $Target 'TCP Port' 'Closed/Filtered' '' '' $Port 'No connection within 3 s: closed, firewalled or host down.' } }
      catch{ & $row $Target 'TCP Port' 'Error' '' '' $Port $_.Exception.Message } finally{ $c.Close() } }
    'Test Website' {
      $u = if($Target -match '^https?://'){$Target}else{"https://$Target"}; $sw=[Diagnostics.Stopwatch]::StartNew()
      try{ $w=Invoke-WebRequest $u -UseBasicParsing -Method Head -TimeoutSec 8 -ErrorAction Stop; & $row $u 'HTTP' 'Reachable' $sw.ElapsedMilliseconds '' '' "HTTP $([int]$w.StatusCode)" }
      catch{ & $row $u 'HTTP' 'Failed' '' '' '' $_.Exception.Message } }
    'PathPing' { $o=(pathping -n -h 15 -q 5 -p 200 $Target 2>&1 | Out-String); foreach($l in ($o -split "`r?`n")){ if($l.Trim()){ & $row $Target 'PathPing' 'Output' '' '' '' $l.Trim() } } }
    'MTU Test' {
      $lo=500; $hi=1472; $best=0; $png=New-Object Net.NetworkInformation.Ping; $opt=New-Object Net.NetworkInformation.PingOptions(64,$true)
      while($lo -le $hi){ $mid=[int](($lo+$hi)/2); $ok=$false; try{ $ok=($png.Send($Target,1500,(New-Object byte[] $mid),$opt).Status -eq 'Success') }catch{}; if($ok){ $best=$mid; $lo=$mid+1 }else{ $hi=$mid-1 } }
      if($best){ & $row $Target 'MTU' 'Measured' '' '' '' "Largest unfragmented payload $best bytes, path MTU $($best+28) bytes (standard Ethernet is 1500)." } else { & $row $Target 'MTU' 'Failed' '' '' '' 'No reply with Do-Not-Fragment: host may block ICMP.' } }
    'Speed Test' {
      [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12; $sw=[Diagnostics.Stopwatch]::StartNew()
      try{ $d=(New-Object Net.WebClient).DownloadData('https://speed.cloudflare.com/__down?bytes=25000000'); $sec=$sw.Elapsed.TotalSeconds
           & $row 'speed.cloudflare.com' 'Download' 'Done' $sw.ElapsedMilliseconds '' '' ('{0:N1} Mbps ({1:N1} MB in {2:N1} s)' -f ($d.Length*8/1e6/$sec),($d.Length/1MB),$sec) }
      catch{ & $row 'speed.cloudflare.com' 'Download' 'Failed' '' '' '' $_.Exception.Message } }
    'Diagnose' {
      $cfg = Get-NetIPConfiguration -ErrorAction SilentlyContinue | Where-Object { $_.IPv4DefaultGateway -and $_.NetAdapter.Status -eq 'Up' } | Select-Object -First 1
      if(-not $cfg){ & $row 'this PC' 'Adapter' 'FAIL' '' '' '' 'No connected adapter with a default gateway. Check cable/Wi-Fi, enable the adapter, or verify DHCP.'; return }
      & $row $cfg.InterfaceAlias 'Adapter' 'PASS' '' '' '' "Connected - IP $($cfg.IPv4Address.IPAddress)"
      $gw = $cfg.IPv4DefaultGateway.NextHop
      $g  = & $ping $gw 3;       & $row $gw 'Gateway' $(if($g.Ok){'PASS'}else{'FAIL'}) $g.Avg "$($g.Loss) %" '' $(if($g.Ok){'Gateway responds.'}else{'Gateway not answering ping.'})
      $i  = & $ping '1.1.1.1' 3; & $row '1.1.1.1' 'Internet (IP)' $(if($i.Ok){'PASS'}else{'FAIL'}) $i.Avg "$($i.Loss) %" '' $(if($i.Ok){'Internet reachable by IP.'}else{'No route to the internet.'})
      $dnsOk = $true; try{ [void](Resolve-DnsName 'microsoft.com' -Type A -ErrorAction Stop) }catch{ $dnsOk=$false }
      & $row ($cfg.DNSServer.ServerAddresses -join ', ') 'DNS resolution' $(if($dnsOk){'PASS'}else{'FAIL'}) '' '' '' $(if($dnsOk){'Names resolve.'}else{'Name resolution failed.'})
      $msg = if(-not $g.Ok){'Gateway unreachable: check cable/Wi-Fi, router power and the IP / subnet / gateway settings.'}
             elseif(-not $i.Ok){'Gateway OK but no internet: likely router, ISP or upstream firewall issue.'}
             elseif(-not $dnsOk){'Internet works but DNS fails: try another DNS server or flush the DNS cache.'}
             else{'No fault found in the basic checks.'}
      & $row 'Summary' 'Conclusion' $(if($g.Ok -and $i.Ok -and $dnsOk){'HEALTHY'}else{'PROBLEM'}) '' '' '' $msg }
  }
}
