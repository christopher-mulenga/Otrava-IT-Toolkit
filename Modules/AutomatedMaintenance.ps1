function Invoke-Schedule { param([string]$Action,[string]$Routine,[string]$Frequency,[string]$Time,[string]$Root,[string]$Task)
  $row = { param($s,$d) [pscustomobject]@{Action=$Action;Task=$Task;Status=$s;Detail=$d} }
  try{
    switch($Action){
      'List'    { $t=@(Get-ScheduledTask -TaskName 'Otrava-*' -ErrorAction SilentlyContinue)
                  if(-not $t){ & $row 'None' 'No Otrava tasks scheduled yet.' }
                  foreach($x in $t){ $i=$x | Get-ScheduledTaskInfo; [pscustomobject]@{TaskName=$x.TaskName;State=[string]$x.State;NextRun=$i.NextRunTime;LastRun=$i.LastRunTime;LastResult=$i.LastTaskResult} } }
      'Register'{ $name="Otrava-$Routine"; $Task=$name
                  $act=New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -ExecutionPolicy Bypass -File `"$Root\Run-Scheduled.ps1`" -Routine $Routine"
                  $trg=if($Frequency -eq 'Daily'){ New-ScheduledTaskTrigger -Daily -At ([datetime]$Time) } else { New-ScheduledTaskTrigger -Weekly -DaysOfWeek Monday -At ([datetime]$Time) }
                  $adm=([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
                  $pri=New-ScheduledTaskPrincipal -UserId "$env:USERDOMAIN\$env:USERNAME" -LogonType Interactive -RunLevel $(if($adm){'Highest'}else{'Limited'})   # no password is stored
                  [void](Register-ScheduledTask -TaskName $name -Action $act -Trigger $trg -Principal $pri -Description 'Otrava IT Toolkit automated routine' -Force -ErrorAction Stop)
                  & $row 'Scheduled' "$Routine - $Frequency at $Time. Runs while $env:USERNAME is logged on; reports go to the Reports folder." }
      'Enable'  { [void](Enable-ScheduledTask -TaskName $Task -ErrorAction Stop); & $row 'Done' 'Task enabled.' }
      'Disable' { [void](Disable-ScheduledTask -TaskName $Task -ErrorAction Stop); & $row 'Done' 'Task disabled.' }
      'Remove'  { Unregister-ScheduledTask -TaskName $Task -Confirm:$false -ErrorAction Stop; & $row 'Done' 'Task removed.' }
      'RunNow'  { Start-ScheduledTask -TaskName $Task -ErrorAction Stop; & $row 'Started' 'Task started; check the Reports folder in a minute.' }
    }
  } catch { & $row 'Failed' $_.Exception.Message } }
