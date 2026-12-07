function Invoke-Wifi { param([string]$Action,[string]$Ssid)
  $row = { param($s,$d) [pscustomobject]@{Action=$Action;Target=$Ssid;Status=$s;Detail=$d} }
  $chk = { param($n,$s,$d) [pscustomobject]@{Check=$n;Status=$s;Detail=$d} }
  try{
    switch($Action){
      'Networks' {
        $cur=$null
        foreach($l in (netsh wlan show networks mode=bssid)){
          if($l -match '^SSID \d+ : (.*)$'){ if($cur){ $cur }; $n=$matches[1].Trim(); if(-not $n){ $n='(hidden)' }; $cur=[pscustomobject]@{SSID=$n;Authentication='';Signal='';Radio=''} }
          elseif($cur -and $l -match '^\s+Authentication\s+:\s(.*)$'){ $cur.Authentication=$matches[1] }
          elseif($cur -and $l -match '^\s+Signal\s+:\s(.*)$' -and -not $cur.Signal){ $cur.Signal=$matches[1] }
          elseif($cur -and $l -match '^\s+Radio type\s+:\s(.*)$' -and -not $cur.Radio){ $cur.Radio=$matches[1] } }
        if($cur){ $cur } else { & $row 'None' 'No networks found. Check that the Wi-Fi adapter is on and the WLAN AutoConfig service is running.' } }
      'Current'  { Get-NetworkData -Kind 'Wi-Fi Connection' }
      'Profiles' { Get-NetworkData -Kind 'Saved Wi-Fi Profiles' }
      'Connect'  { $o=(netsh wlan connect name="$Ssid" 2>&1 | Out-String).Trim(); & $row $(if($LASTEXITCODE -eq 0){'Requested'}else{'Failed'}) $o }
      'Disconnect' { $o=(netsh wlan disconnect 2>&1 | Out-String).Trim(); & $row 'Done' $o }
      'Report'   { $o=(netsh wlan show wlanreport 2>&1 | Out-String).Trim(); $f="$env:ProgramData\Microsoft\Windows\WlanReport\wlan-report-latest.html"
                   & $row $(if(Test-Path $f){'Done'}else{'Failed'}) $(if(Test-Path $f){"Report created: $f (use Open Wi-Fi Report)"}else{"Needs Administrator rights. $o"}) }
      'Diagnose' {
        $svc=Get-Service WlanSvc -ErrorAction SilentlyContinue
        & $chk 'WLAN AutoConfig service' $(if($svc -and $svc.Status -eq 'Running'){'PASS'}else{'FAIL'}) $(if($svc){"Service is $($svc.Status)"}else{'Service not present - this PC may have no Wi-Fi support (e.g. Server without Wireless LAN feature).'})
        $ad=@(Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { $_.PhysicalMediaType -match '802.11' })
        if(-not $ad){ & $chk 'Wireless adapter' 'FAIL' 'No Wi-Fi adapter found. Check the driver and that Wi-Fi is not switched off in hardware.'; return }
        foreach($a in $ad){ & $chk "Adapter $($a.Name)" $(if($a.Status -eq 'Up'){'PASS'}else{'FAIL'}) "Status $($a.Status), speed $($a.LinkSpeed)" }
        $i=netsh wlan show interfaces | Out-String
        if($i -match 'State\s+:\s(\w+)' -and $matches[1] -eq 'connected'){
          & $chk 'Connection' 'PASS' 'Connected to a wireless network.'
          if($i -match 'Signal\s+:\s(\d+)%'){ $s=[int]$matches[1]; & $chk 'Signal strength' $(if($s -ge 50){'PASS'}else{'WARN'}) "$s% $(if($s -lt 50){'- weak: move closer to the access point or reduce interference.'})" }
          $gw=(Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Sort-Object RouteMetric | Select-Object -First 1).NextHop
          if($gw){ $ok=try{ (New-Object Net.NetworkInformation.Ping).Send($gw,2000).Status -eq 'Success' }catch{ $false }; & $chk 'Gateway' $(if($ok){'PASS'}else{'FAIL'}) $(if($ok){"Gateway $gw responds."}else{"Gateway $gw not answering: check the router or IP settings."}) } }
        else { & $chk 'Connection' 'FAIL' 'Not connected. Use Scan Networks, select a saved profile and press Connect.' } }
    }
  } catch { & $row 'Failed' $_.Exception.Message } }
