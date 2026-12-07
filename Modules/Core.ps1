function C([string]$hex){ [Drawing.ColorTranslator]::FromHtml($hex) }

function Write-Log { param([string]$Message,[string]$Level='INFO')
  $line = '{0:yyyy-MM-dd HH:mm:ss} [{1}] [{2}\{3}] {4}' -f (Get-Date),$Level,$env:COMPUTERNAME,$env:USERNAME,$Message
  try{ Add-Content -Path (Join-Path $App.Logs ('toolkit-{0:yyyyMMdd}.log' -f (Get-Date))) -Value $line }catch{}
  if($Script:LogBox){ $Script:LogBox.AppendText($line + "`r`n") }
  if($Script:StatusLbl){ $Script:StatusLbl.Text=$Message; $Script:StatusLbl.ForeColor = C $Theme[@{INFO='Muted';OK='Ok';WARN='Warn';ERROR='Bad'}[$Level]] }
}

function Test-Admin { ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator) }

function Test-Target([string]$t){
  if([string]::IsNullOrWhiteSpace($t)){ return $false }
  $ip=$null; if([Net.IPAddress]::TryParse($t,[ref]$ip)){ return $true }
  return ($t -match '^(?=.{1,253}$)[a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?(\.[a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)*$')
}

function ConvertTo-DataTable($objs){
  $dt = New-Object System.Data.DataTable
  $objs = @($objs | Where-Object { $_ })
  if($objs.Count -eq 0){ return ,$dt }
  foreach($p in $objs[0].PSObject.Properties){ [void]$dt.Columns.Add($p.Name) }
  foreach($o in $objs){ $r=$dt.NewRow(); foreach($p in $o.PSObject.Properties){ if($dt.Columns.Contains($p.Name)){ $r[$p.Name]=[string]$p.Value } }; $dt.Rows.Add($r) }
  return ,$dt
}

function Export-Report { param($Data,[string]$Title)
  $name = ($Title -replace '\W','_') + ('-{0:yyyyMMdd-HHmmss}' -f (Get-Date))
  $base = Join-Path $App.Reports $name
  $Data | Export-Csv "$base.csv" -NoTypeInformation -Encoding UTF8
  ("{0} - {1}`r`nComputer: {2}  User: {3}  Date: {4}`r`n" -f $App.Short,$Title,$env:COMPUTERNAME,$env:USERNAME,(Get-Date)) + ($Data | Format-Table -AutoSize | Out-String -Width 220) | Set-Content "$base.txt" -Encoding UTF8
  $css = 'body{font-family:Segoe UI;background:#16181D;color:#D3D8DF;padding:24px}table{border-collapse:collapse}th,td{border:1px solid #323843;padding:6px 10px;text-align:left}th{background:#23272F}'
  $pre = "<h2>$($App.Short) - $Title</h2><p>Computer: $env:COMPUTERNAME | User: $env:USERNAME | $(Get-Date) | Support: $($App.Email)</p>"
  $Data | ConvertTo-Html -Head "<style>$css</style>" -PreContent $pre | Set-Content "$base.html" -Encoding UTF8
  Write-Log "Report exported: $base (.html/.csv/.txt)" 'OK'
  return $base
}

# Runs $Work in a background job so the GUI never freezes; calls $Done($results,$Context) on completion.
function Invoke-Async { param([scriptblock]$Work,[object[]]$Arguments=@(),[string[]]$Functions=@(),$Context=$null,[scriptblock]$Done)
  $defs = ($Functions | ForEach-Object { "function $_ {`n" + (Get-Command $_ -CommandType Function).Definition + "`n}" }) -join "`n"
  $job  = Start-Job -InitializationScript ([scriptblock]::Create($defs)) -ScriptBlock $Work -ArgumentList $Arguments
  $Script:Busy++; $Script:Progress.Visible=$true
  $t = New-Object Windows.Forms.Timer; $t.Interval=300
  $t.Tag = @{Job=$job;Done=$Done;Ctx=$Context}
  $t.Add_Tick({
    $j=$this.Tag.Job
    if($j.State -eq 'Running'){ return }
    $this.Stop()
    $r=@(Receive-Job $j -ErrorAction SilentlyContinue -ErrorVariable je)
    foreach($x in $je){ Write-Log "$x" 'ERROR' }
    Remove-Job $j -Force
    $Script:Busy--; if($Script:Busy -le 0){ $Script:Progress.Visible=$false }
    $d=$this.Tag.Done; $c=$this.Tag.Ctx; $this.Dispose()
    try{ & $d $r $c }catch{ Write-Log $_.Exception.Message 'ERROR' }
  })
  $t.Start()
}

function Save-UserSettings([hashtable]$h){
  foreach($k in $h.Keys){ $Script:User[$k]=$h[$k] }
  try{ $Script:User | ConvertTo-Json | Set-Content $App.UserFile -Encoding UTF8 }catch{ Write-Log "Could not save settings: $($_.Exception.Message)" 'WARN' } }
