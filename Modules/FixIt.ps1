function Invoke-Fix { param([string]$Action,[string]$BackupDir)
  $row = { param($step,$s,$d) [pscustomobject]@{Step=$step;Status=$s;Detail=$d} }
  $run = { param($label,[scriptblock]$sb) try{ $o=(& $sb 2>&1 | Out-String).Trim(); & $row $label 'Done' $o }catch{ & $row $label 'Failed' $_.Exception.Message } }
  $bk  = { $f=Join-Path $BackupDir ('network-config-{0:yyyyMMdd-HHmmss}.txt' -f (Get-Date)); netsh dump | Set-Content $f -Encoding UTF8; $f }
  try{
    switch($Action){
      'Backup'  { & $row 'Backup' 'Done' "Network configuration saved to $(& $bk). Restore with: netsh exec <file>" }
      'FlushDns'{ & $run 'Flush DNS cache' { Clear-DnsClientCache -ErrorAction Stop; 'DNS resolver cache cleared.' } }
      'FlushArp'{ & $run 'Clear ARP cache' { netsh interface ip delete arpcache; 'ARP cache cleared.' } }
      'RenewIp' { & $run 'Release IP' { ipconfig /release }; & $run 'Renew IP' { ipconfig /renew } }
      'Winsock' { & $row 'Backup' 'Done' (& $bk); & $run 'Reset Winsock' { netsh winsock reset }; & $row 'Next step' 'RESTART' 'Restart the computer to finish the Winsock reset.' }
      'IpReset' { & $row 'Backup' 'Done' (& $bk); & $run 'Reset TCP/IP stack' { netsh int ip reset }; & $row 'Next step' 'RESTART' 'Restart the computer to finish. Re-enter static IP settings if you used any (backup above).' }
      'RestartSvc' { foreach($n in 'NlaSvc','netprofm','Dhcp'){ & $run "Restart service $n" { Restart-Service -Name $n -Force -ErrorAction Stop; "$n restarted." } } }
      'ResetWifi'  { & $run 'Restart WLAN AutoConfig' { Restart-Service WlanSvc -Force -ErrorAction Stop; 'WlanSvc restarted.' }
                     foreach($a in @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { $_.PhysicalMediaType -match '802.11' })){ $nm=$a.Name; & $run "Restart adapter $nm" { Restart-NetAdapter -Name $nm -Confirm:$false -ErrorAction Stop; "$nm restarted." } } }
      'Smart'   {
        & $row 'Backup' 'Done' (& $bk)
        $diag=@(Invoke-Diag -Action 'Diagnose'); foreach($d in $diag){ & $row "Check: $($d.Test)" $d.Status $d.Detail }
        $c=[string]$diag[-1].Detail
        if($c -like 'Gateway unreachable*'){ & $row 'Decision' 'FIXING' 'Local link problem: renewing the IP lease.'; Invoke-Fix -Action 'RenewIp' -BackupDir $BackupDir }
        elseif($c -like 'Internet works but DNS*'){ & $row 'Decision' 'FIXING' 'DNS problem: flushing the DNS cache and renewing the lease.'; Invoke-Fix -Action 'FlushDns' -BackupDir $BackupDir; Invoke-Fix -Action 'RenewIp' -BackupDir $BackupDir }
        elseif($c -like 'Gateway OK but no internet*'){ & $row 'Decision' 'NO LOCAL FIX' 'The router or internet provider is the likely cause: restart the router, then contact the provider.' }
        else { & $row 'Decision' 'HEALTHY' $c } }
    }
  } catch { & $row $Action 'Failed' $_.Exception.Message } }
