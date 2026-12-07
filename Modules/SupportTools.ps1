function Get-SelfTestRows {
  $rows=New-Object Collections.ArrayList
  $add={ param($c,$s,$d) [void]$rows.Add([pscustomobject]@{Check=$c;Status=$s;Detail=$d}) }
  & $add 'Toolkit' 'INFO' "$($App.Short) $($App.Version) - $($App.Root)"
  & $add 'PowerShell' $(if($PSVersionTable.PSVersion.Major -ge 5){'PASS'}else{'FAIL'}) "Version $($PSVersionTable.PSVersion), $([Threading.Thread]::CurrentThread.GetApartmentState()) thread"
  try{ $os=Get-CimInstance Win32_OperatingSystem; & $add 'Windows' 'INFO' "$($os.Caption) build $($os.BuildNumber)" }catch{ & $add 'Windows' 'WARN' $_.Exception.Message }
  $adm=Test-Admin; & $add 'Administrator' $(if($adm){'PASS'}else{'WARN'}) $(if($adm){'Running elevated.'}else{'Standard user: changes are refused. Use Settings & About > Relaunch as Administrator.'})
  $fn='C','Write-Log','Invoke-Async','Get-DashboardData','Get-NetworkData','Invoke-Diag','Invoke-NetConfig','Invoke-Dhcp','Invoke-Firewall','Invoke-Svc','Invoke-Maint','Invoke-Audit','Invoke-Discovery','Invoke-Remote','Invoke-Wifi','Invoke-Schedule','Invoke-Fix','Invoke-Fleet','Invoke-Snapshot','New-ClientReport'
  $miss=@($fn | Where-Object { -not (Get-Command $_ -ErrorAction SilentlyContinue) }); & $add 'Modules loaded' $(if($miss){'FAIL'}else{'PASS'}) $(if($miss){"Missing: $($miss -join ', '). Re-extract the full zip."}else{"All $($fn.Count) core functions present."})
  foreach($d in $App.Logs,$App.Reports,$App.Backups){ $ok=$true; try{ $t=Join-Path $d '.w'; Set-Content $t 'x'; Remove-Item $t -Force }catch{ $ok=$false }; & $add "Folder $(Split-Path $d -Leaf)" $(if($ok){'PASS'}else{'FAIL'}) $(if($ok){"Writable: $d"}else{"Not writable: $d - choose another reports folder or move the toolkit."}) }
  $w=Get-Service WinRM -ErrorAction SilentlyContinue; & $add 'WinRM (remote pages)' $(if($w -and $w.Status -eq 'Running'){'PASS'}else{'INFO'}) $(if($w){"Service $($w.Status). Remote targets also need WinRM enabled."}else{'Service not found.'})
  & $add 'DHCP Server tools' $(if(Get-Module -ListAvailable DhcpServer){'PASS'}else{'INFO'}) $(if(Get-Module -ListAvailable DhcpServer){'Installed.'}else{'Not installed - only needed for the DHCP server buttons (RSAT).'})
  $wl=Get-Service WlanSvc -ErrorAction SilentlyContinue; & $add 'Wi-Fi service' $(if($wl){'PASS'}else{'INFO'}) $(if($wl){"WlanSvc $($wl.Status)"}else{'Not present (desktop/server without Wi-Fi).'})
  & $add 'Task Scheduler cmdlets' $(if(Get-Command Register-ScheduledTask -ErrorAction SilentlyContinue){'PASS'}else{'WARN'}) 'Needed for Automated Maintenance.'
  & $add 'Defender cmdlets' $(if(Get-Command Get-MpComputerStatus -ErrorAction SilentlyContinue){'PASS'}else{'INFO'}) 'Used by Security Audit (third-party antivirus is read from Security Center).'
  & $add 'Chart component' $(if('System.Windows.Forms.DataVisualization.Charting.Chart' -as [type]){'PASS'}else{'INFO'}) 'Live chart in Performance Monitor.'
  $net=try{ (New-Object Net.NetworkInformation.Ping).Send('1.1.1.1',1500).Status -eq 'Success' }catch{ $false }; & $add 'Internet (1.1.1.1)' $(if($net){'PASS'}else{'WARN'}) $(if($net){'Reachable.'}else{'No reply: offline, or ICMP blocked.'})
  $dns=try{ [void](Resolve-DnsName 'microsoft.com' -Type A -ErrorAction Stop); $true }catch{ $false }; & $add 'DNS resolution' $(if($dns){'PASS'}else{'WARN'}) $(if($dns){'Names resolve.'}else{'Name resolution failed.'})
  $rows }

function New-SupportBundle { param($Rows)
  $stamp='{0:yyyyMMdd-HHmmss}' -f (Get-Date); $tmp=Join-Path $env:TEMP "otrava-support-$stamp"; [void](New-Item $tmp -ItemType Directory -Force)
  $Rows | Export-Csv "$tmp\self-test.csv" -NoTypeInformation -Encoding UTF8
  Get-ChildItem $App.Logs -Filter *.log -ErrorAction SilentlyContinue | Where-Object { $_.LastWriteTime -gt (Get-Date).AddDays(-7) } | Copy-Item -Destination $tmp
  $se=Join-Path $App.Root 'startup-error.log'; if(Test-Path $se){ Copy-Item $se $tmp }
  (ipconfig /all) | Set-Content "$tmp\ipconfig.txt" -Encoding UTF8
  $cs=Get-CimInstance Win32_ComputerSystem; $os=Get-CimInstance Win32_OperatingSystem
  "Toolkit $($App.Version)`r`nComputer $($cs.Name) ($($cs.Manufacturer) $($cs.Model))`r`n$($os.Caption) $($os.Version)`r`nPowerShell $($PSVersionTable.PSVersion)`r`nUser $env:USERDOMAIN\$env:USERNAME`r`nGenerated $(Get-Date)" | Set-Content "$tmp\system.txt" -Encoding UTF8
  $zip=Join-Path $App.Reports "Otrava-Support-$env:COMPUTERNAME-$stamp.zip"
  Compress-Archive -Path "$tmp\*" -DestinationPath $zip -Force; Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue; $zip }
