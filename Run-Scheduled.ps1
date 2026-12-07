param([Parameter(Mandatory)][ValidateSet('DailyHealth','WeeklyMaintenance','SecurityAudit')][string]$Routine)
# Headless runner used by Windows Task Scheduler (and the "Run Routine Now" button). Writes a report to Reports\.
Add-Type -AssemblyName System.Drawing
. (@("$PSScriptRoot\Config\Settings.ps1","$PSScriptRoot\Settings.ps1") | Where-Object { Test-Path $_ } | Select-Object -First 1)
$modDir = if(Test-Path "$PSScriptRoot\Modules"){ "$PSScriptRoot\Modules" }else{ $PSScriptRoot }
foreach($m in 'Core','NetworkInfo','NetworkDiagnostics','ComputerMaintenance','ServicesManagement','SecurityAudit'){ . "$modDir\$m.ps1" }
Write-Log "Scheduled routine started: $Routine" 'INFO'
$rows=New-Object Collections.ArrayList
$add={ param($c,$s,$d) [void]$rows.Add([pscustomobject]@{Check=$c;Status=$s;Detail=$d}) }
try{
  switch($Routine){
    'DailyHealth' {
      Invoke-Diag -Action 'Diagnose' | ForEach-Object { & $add "Network: $($_.Test)" $_.Status $_.Detail }
      Invoke-Maint -Action 'DiskSpace' | ForEach-Object { & $add "Disk $($_.DeviceID)" $(if($_.UsedPct -ge 90){'WARN'}else{'OK'}) "$($_.UsedPct)% used, $($_.FreeGB) GB free" }
      $st=@(Invoke-Svc -Action 'StoppedAuto'); & $add 'Services' $(if($st.Count){'WARN'}else{'OK'}) "$($st.Count) automatic service(s) not running: $((($st | Select-Object -First 8).Name) -join ', ')"
      Get-NetFirewallProfile | ForEach-Object { & $add "Firewall $($_.Name)" $(if([string]$_.Enabled -eq 'True'){'OK'}else{'WARN'}) "Enabled: $($_.Enabled)" }
      Clear-DnsClientCache -ErrorAction SilentlyContinue; & $add 'DNS cache' 'OK' 'Flush attempted' }
    'WeeklyMaintenance' {
      Invoke-Maint -Action 'Basic' | ForEach-Object { & $add "Maintenance" $_.Status $_.Detail }
      Invoke-Maint -Action 'CheckUpdates' | ForEach-Object { & $add 'Windows Update' 'INFO' ($_.Title + $_.Detail) }
      Invoke-Audit | Where-Object { $_.Severity -in 'Critical','High' -or $_.Category -eq 'Summary' } | ForEach-Object { & $add "Audit: $($_.Category)" $_.Severity "$($_.Finding) $($_.Detail)" } }
    'SecurityAudit' { Invoke-Audit | ForEach-Object { & $add "Audit: $($_.Category)" $_.Severity "$($_.Finding) $($_.Detail)" } }
  }
  [void](Export-Report $rows "Scheduled-$Routine"); Write-Log "Scheduled routine finished: $Routine ($($rows.Count) checks)" 'OK'
} catch { Write-Log "Scheduled routine failed: $($_.Exception.Message)" 'ERROR' }
