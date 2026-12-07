function Invoke-Svc { param([string]$Action,[string]$Name)
  $row = { param($s,$d) [pscustomobject]@{Action=$Action;Service=$Name;Status=$s;Detail=$d} }
  try{
    switch($Action){
      'List'       { Get-CimInstance Win32_Service | Sort-Object DisplayName | Select-Object Name,DisplayName,State,StartMode,StartName }
      'StoppedAuto'{ Get-CimInstance Win32_Service -Filter "StartMode='Auto' AND State<>'Running'" | Select-Object Name,DisplayName,State,StartMode,ExitCode }
      'Start'      { Start-Service -Name $Name -ErrorAction Stop;   & $row 'Done' "Now: $((Get-Service $Name).Status)" }
      'Stop'       { Stop-Service -Name $Name -Force -ErrorAction Stop; & $row 'Done' "Now: $((Get-Service $Name).Status)" }
      'Restart'    { Restart-Service -Name $Name -Force -ErrorAction Stop; & $row 'Done' "Now: $((Get-Service $Name).Status)" }
    }
  } catch { & $row 'Failed' $_.Exception.Message } }
