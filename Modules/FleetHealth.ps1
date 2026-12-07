function Invoke-Fleet { param([string[]]$Computers,[object]$Cred)
  $ic=@{ComputerName=$Computers;ErrorAction='SilentlyContinue';ErrorVariable='errs'}; if($Cred){ $ic.Credential=$Cred }
  $got=@(Invoke-Command @ic -ScriptBlock {
    $o=Get-CimInstance Win32_OperatingSystem; $d=Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'"
    [pscustomobject]@{Uptime=[math]::Round(((Get-Date)-$o.LastBootUpTime).TotalDays,1);Disk=[math]::Round(100-100*$d.FreeSpace/$d.Size);RAM=[math]::Round(100-100*$o.FreePhysicalMemory/$o.TotalVisibleMemorySize)
      ;Svc=@(Get-CimInstance Win32_Service -Filter "StartMode='Auto' AND State<>'Running'").Count;FwOff=@(Get-NetFirewallProfile | Where-Object { [string]$_.Enabled -eq 'False' }).Count;OS=$o.Caption} })
  $seen=@{}; $out=New-Object Collections.ArrayList; $rank=@{Red=0;Amber=1;Unknown=2;Green=3}
  $add={ param($st,$c,$u,$d,$r,$s,$f,$why) [void]$out.Add([pscustomobject]@{Rank=$rank[$st];Status=$st;Computer=$c;'Uptime days'=$u;'Disk %'=$d;'RAM %'=$r;'Stopped auto svc'=$s;'Firewall off'=$f;Detail=$why}) }
  foreach($r in $got){
    $seen[[string]$r.PSComputerName]=1; $red=@(); $amb=@()
    if($r.Disk -ge 90){ $red+="disk $($r.Disk)% used" } elseif($r.Disk -ge 80){ $amb+="disk $($r.Disk)% used" }
    if($r.RAM -ge 95){ $red+="RAM $($r.RAM)% used" } elseif($r.RAM -ge 85){ $amb+="RAM $($r.RAM)% used" }
    if($r.FwOff -gt 0){ $red+="firewall off on $($r.FwOff) profile(s)" }
    if($r.Svc -gt 0){ $amb+="$($r.Svc) automatic service(s) not running" }
    if($r.Uptime -gt 30){ $amb+="not restarted for $($r.Uptime) days" }
    $st=if($red){'Red'}elseif($amb){'Amber'}else{'Green'}
    & $add $st $r.PSComputerName $r.Uptime $r.Disk $r.RAM $r.Svc $r.FwOff $(if($red -or $amb){(@($red)+@($amb)) -join '; '}else{$r.OS}) }
  foreach($e in $errs){ $n=[string]$e.TargetObject; if($n -and -not $seen.ContainsKey($n)){ $seen[$n]=1; & $add 'Red' $n '' '' '' '' '' ("Unreachable: " + ((($e.Exception.Message) -replace '\s+',' ')[0..150] -join '')) } }
  foreach($c in $Computers){ if(-not $seen.ContainsKey($c)){ & $add 'Unknown' $c '' '' '' '' '' 'No response and no error returned.' } }
  $out | Sort-Object Rank,Computer | Select-Object Status,Computer,'Uptime days','Disk %','RAM %','Stopped auto svc','Firewall off',Detail }
