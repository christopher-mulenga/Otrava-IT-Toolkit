function Invoke-Firewall { param([string]$Action,[string]$Name,[string]$Direction,[string]$Protocol,[string]$Port,[string]$RuleAction,[string]$BackupDir)
  if(-not $Direction){ $Direction='Inbound' }
  $row = { param($s,$d) [pscustomobject]@{Action=$Action;Target=$Name;Status=$s;Detail=$d} }
  try{
    $bf=$null
    if($Action -in 'Enable','Disable','Create','RuleOn','RuleOff','RuleDelete'){   # automatic backup before any change
      $bf = Join-Path $BackupDir ('firewall-{0:yyyyMMdd-HHmmss}.wfw' -f (Get-Date)); [void](netsh advfirewall export $bf) }
    switch($Action){
      'Status'  { Get-NetFirewallProfile | Select-Object Name,@{n='Enabled';e={[string]$_.Enabled}},@{n='DefaultInbound';e={[string]$_.DefaultInboundAction}},@{n='DefaultOutbound';e={[string]$_.DefaultOutboundAction}},@{n='LogBlocked';e={[string]$_.LogBlocked}} }
      'Rules'   { Get-NetFirewallRule -Direction $Direction | Select-Object DisplayName,Name,@{n='Enabled';e={[string]$_.Enabled}},@{n='Action';e={[string]$_.Action}},@{n='Direction';e={[string]$_.Direction}},@{n='Profile';e={[string]$_.Profile}} }
      'Blocked' {
        try{ Get-WinEvent -FilterHashtable @{LogName='Security';Id=5157} -MaxEvents 100 -ErrorAction Stop | ForEach-Object { $m=$_.Message
               [pscustomobject]@{Time=$_.TimeCreated;Application=[regex]::Match($m,'Application Name:\s+(.+)').Groups[1].Value.Trim();Destination=[regex]::Match($m,'Destination Address:\s+(.+)').Groups[1].Value.Trim();Port=[regex]::Match($m,'Destination Port:\s+(.+)').Groups[1].Value.Trim()} } }
        catch{ & $row 'Unavailable' 'No blocked-connection events. Run as Administrator and enable auditing: Filtering Platform Connection (failure).' } }
      'Export'  { $f=Join-Path $BackupDir ('firewall-export-{0:yyyyMMdd-HHmmss}.wfw' -f (Get-Date)); [void](netsh advfirewall export $f); & $row 'Done' "Exported to $f" }
      'Enable'  { Set-NetFirewallProfile -Profile Domain,Private,Public -Enabled True -ErrorAction Stop; & $row 'Done' "Firewall enabled on all profiles. Backup: $bf" }
      'Disable' { Set-NetFirewallProfile -Profile Domain,Private,Public -Enabled False -ErrorAction Stop; & $row 'Done' "Firewall DISABLED on all profiles. Backup: $bf" }
      'RuleOn'  { Enable-NetFirewallRule -Name $Name -ErrorAction Stop; & $row 'Done' "Rule enabled. Backup: $bf" }
      'RuleOff' { Disable-NetFirewallRule -Name $Name -ErrorAction Stop; & $row 'Done' "Rule disabled. Backup: $bf" }
      'RuleDelete' { Remove-NetFirewallRule -Name $Name -ErrorAction Stop; & $row 'Done' "Rule deleted. Restore with: netsh advfirewall import `"$bf`"" }
      'Create'  { [void](New-NetFirewallRule -DisplayName "Otrava - $Name" -Direction $Direction -Protocol $Protocol -LocalPort $Port -Action $RuleAction -ErrorAction Stop); & $row 'Done' "Rule 'Otrava - $Name' created ($Direction $Protocol $Port $RuleAction). Backup: $bf" }
    }
  } catch { & $row 'Failed' $_.Exception.Message } }
