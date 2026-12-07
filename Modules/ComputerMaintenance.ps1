function Invoke-Maint { param([string]$Action)
  $row = { param($s,$d) [pscustomobject]@{Action=$Action;Status=$s;Detail=$d} }
  $clean = { param($path) $cut=(Get-Date).AddDays(-1); $n=0; $b=0   # only files older than 24 h; never touches folders or locked files
    Get-ChildItem $path -File -Recurse -Force -ErrorAction SilentlyContinue | Where-Object { $_.LastWriteTime -lt $cut } | ForEach-Object { try{ $l=$_.Length; Remove-Item $_.FullName -Force -ErrorAction Stop; $n++; $b+=$l }catch{} }
    "$n files removed, $([math]::Round($b/1MB,1)) MB freed from $path" }
  try{
    switch($Action){
      'DiskSpace'  { Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' | Select-Object DeviceID,VolumeName,@{n='SizeGB';e={[math]::Round($_.Size/1GB,1)}},@{n='FreeGB';e={[math]::Round($_.FreeSpace/1GB,1)}},@{n='UsedPct';e={[math]::Round(100-100*$_.FreeSpace/$_.Size)}} }
      'DiskHealth' { Get-PhysicalDisk | Select-Object FriendlyName,MediaType,HealthStatus,OperationalStatus,@{n='SizeGB';e={[math]::Round($_.Size/1GB)}} }
      'TopCPU'     { Get-Process | Sort-Object CPU -Descending | Select-Object -First 15 Name,Id,@{n='CPU_s';e={[math]::Round($_.CPU,1)}},@{n='MemoryMB';e={[math]::Round($_.WorkingSet64/1MB)}} }
      'TopMem'     { Get-Process | Sort-Object WorkingSet64 -Descending | Select-Object -First 15 Name,Id,@{n='MemoryMB';e={[math]::Round($_.WorkingSet64/1MB)}},@{n='CPU_s';e={[math]::Round($_.CPU,1)}} }
      'Startup'    { Get-CimInstance Win32_StartupCommand | Select-Object Name,Command,Location,User }
      'Updates'    { Get-HotFix | Sort-Object InstalledOn -Descending | Select-Object HotFixID,Description,InstalledOn,InstalledBy }
      'CheckUpdates' {
        $r=(New-Object -ComObject Microsoft.Update.Session).CreateUpdateSearcher().Search("IsInstalled=0 and Type='Software'")
        if($r.Updates.Count -eq 0){ & $row 'Up to date' 'No pending updates found.' } else { foreach($u in $r.Updates){ [pscustomobject]@{Title=$u.Title;SizeMB=[math]::Round($u.MaxDownloadSize/1MB,1);Reboot=$u.RebootRequired} } } }
      'Apps'       { Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*','HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*' -ErrorAction SilentlyContinue | Where-Object DisplayName | Sort-Object DisplayName | Select-Object DisplayName,DisplayVersion,Publisher,InstallDate }
      'SysInfo'    {
        $os=Get-CimInstance Win32_OperatingSystem; $cs=Get-CimInstance Win32_ComputerSystem; $bi=Get-CimInstance Win32_BIOS; $cpu=Get-CimInstance Win32_Processor | Select-Object -First 1
        @{Computer=$cs.Name;Manufacturer=$cs.Manufacturer;Model=$cs.Model;OS=$os.Caption;Build=$os.BuildNumber;Architecture=$os.OSArchitecture;CPU=$cpu.Name;Cores=$cpu.NumberOfCores;'RAM GB'=[math]::Round($cs.TotalPhysicalMemory/1GB,1);BIOS=$bi.SMBIOSBIOSVersion;'Last boot'=$os.LastBootUpTime}.GetEnumerator() | ForEach-Object { [pscustomobject]@{Property=$_.Key;Value=[string]$_.Value} } }
      'CleanUserTemp' { & $row 'Done' (& $clean $env:TEMP) }
      'CleanWinTemp'  { & $row 'Done' (& $clean "$env:SystemRoot\Temp") }
      'Recycle'    { Clear-RecycleBin -Force -ErrorAction Stop; & $row 'Done' 'Recycle Bin emptied.' }
      'SFC'        { $o=(sfc /scannow 2>&1 | Out-String) -replace "`0",''; & $row 'Finished' (($o -split "`r?`n" | Where-Object { $_.Trim() } | Select-Object -Last 3) -join ' ') }
      'DISM'       { $o=(DISM /Online /Cleanup-Image /CheckHealth 2>&1 | Out-String) -replace "`0",''; & $row 'Finished' (($o -split "`r?`n" | Where-Object { $_.Trim() } | Select-Object -Last 3) -join ' ') }
      'Basic'      {
        try{ Clear-DnsClientCache -ErrorAction Stop; & $row 'Done' 'DNS cache flushed.' }catch{ & $row 'Skipped' 'DNS flush needs Administrator rights.' }
        & $row 'Done' (& $clean $env:TEMP)
        Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' | ForEach-Object { $p=[math]::Round(100-100*$_.FreeSpace/$_.Size); & $row $(if($p -ge 90){'Warning'}else{'OK'}) "Disk $($_.DeviceID) $p% used, $([math]::Round($_.FreeSpace/1GB,1)) GB free" } }
    }
  } catch { & $row 'Failed' $_.Exception.Message } }
