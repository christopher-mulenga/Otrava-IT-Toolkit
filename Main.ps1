#Requires -Version 5.1
Add-Type -AssemblyName System.Windows.Forms,System.Drawing,System.Data
[Windows.Forms.Application]::EnableVisualStyles()
$Root = if($PSScriptRoot){ $PSScriptRoot }else{ Split-Path -Parent ([Diagnostics.Process]::GetCurrentProcess().MainModule.FileName) }   # works as .ps1 and as compiled .exe
function Show-StartupError($e){
  $m="Otrava IT Toolkit could not start.`r`n`r`n$($e.Exception.Message)`r`n$($e.InvocationInfo.PositionMessage)"
  try{ [IO.File]::WriteAllText((Join-Path $Root 'startup-error.log'),$m) }catch{}
  try{ [void][Windows.Forms.MessageBox]::Show($m,'Startup error',[Windows.Forms.MessageBoxButtons]::OK,[Windows.Forms.MessageBoxIcon]::Error) }catch{}
  Write-Host $m -ForegroundColor Red; exit 1 }
try{
$cfgFile = @("$Root\Config\Settings.ps1","$Root\Settings.ps1") | Where-Object { Test-Path $_ } | Select-Object -First 1
if(-not $cfgFile){ throw "Settings.ps1 was not found. Extract the WHOLE Otrava-IT-Toolkit.zip and keep its folders (Config, Modules) next to Main.ps1." }
. $cfgFile
$modDir = if(Test-Path "$Root\Modules"){ "$Root\Modules" }else{ $Root }
foreach($m in Get-ChildItem "$modDir\*.ps1" | Where-Object { $_.Name -notin 'Main.ps1','Run-Scheduled.ps1','Settings.ps1' }){ . $m.FullName }
foreach($fn in 'C','Write-Log','Invoke-Async','Get-DashboardData','Invoke-Diag','Get-NetworkData','Invoke-NetConfig'){ if(-not (Get-Command $fn -ErrorAction SilentlyContinue)){ throw "A module file defining '$fn' is missing. Extract the whole zip and keep the Modules folder." } }
$Script:Busy=0; $Script:DashBusy=$false; $Script:Pages=@{}; $Script:Cards=@{}; $Script:Nav=@{}
[Windows.Forms.Application]::SetUnhandledExceptionMode([Windows.Forms.UnhandledExceptionMode]::CatchException)
[Windows.Forms.Application]::add_ThreadException({ param($s,$e) Write-Log $e.Exception.Message 'ERROR' })

# ---------- UI helpers ----------
$tip = New-Object Windows.Forms.ToolTip
function New-Label($text,$x,$y,$size=9.5,$color='Text',$bold=$false,$w=900){
  $l=New-Object Windows.Forms.Label; $l.Text=$text; $l.AutoSize=$false; $l.Width=$w; $l.Height=[int]($size*2.3)
  $l.Location=New-Object Drawing.Point($x,$y); $l.ForeColor=C $Theme[$color]; $l.BackColor=[Drawing.Color]::Transparent
  $st = if($bold){'Bold'}else{'Regular'}; $l.Font=New-Object Drawing.Font('Segoe UI',[single]$size,[Drawing.FontStyle]$st); $l }
function New-Btn($parent,$text,$x,$y,$w,$tipText,[scriptblock]$onClick){
  $b=New-Object Windows.Forms.Button; $b.Text=$text; $b.Location=New-Object Drawing.Point($x,$y); $b.Size=New-Object Drawing.Size($w,32)
  $b.FlatStyle='Flat'; $b.BackColor=C $Theme.Card; $b.ForeColor=C $Theme.Text; $b.FlatAppearance.BorderColor=C $Theme.Border
  $b.FlatAppearance.MouseOverBackColor=C $Theme.Border; $b.Cursor='Hand'; $tip.SetToolTip($b,$tipText); $b.Add_Click($onClick); $parent.Controls.Add($b); $b }
function New-Text($parent,$x,$y,$w,$text=''){
  $t=New-Object Windows.Forms.TextBox; $t.Location=New-Object Drawing.Point($x,$y); $t.Width=$w; $t.Text=$text
  $t.BackColor=C $Theme.Card; $t.ForeColor=C $Theme.Text; $t.BorderStyle='FixedSingle'; $parent.Controls.Add($t); $t }
function Find-Grid($c){ foreach($x in $c.Controls){ if($x -is [Windows.Forms.DataGridView]){ return $x }; $r=Find-Grid $x; if($r){ return $r } } }
function Copy-GridText($g,[bool]$all){
  if(-not $g -or $g.Rows.Count -eq 0){ Write-Log 'Nothing to copy.' 'WARN'; return }
  $cols=@($g.Columns | Where-Object { $_.Visible })
  $rows= if($all){ @($g.Rows) }else{ @($g.SelectedRows | Sort-Object Index) }
  if($rows.Count -eq 0){ Write-Log 'Select one or more rows first.' 'WARN'; return }
  $lines=New-Object Collections.ArrayList; [void]$lines.Add((($cols | ForEach-Object { $_.HeaderText }) -join "`t"))
  foreach($r in $rows){ [void]$lines.Add((($cols | ForEach-Object { ([string]$r.Cells[$_.Index].Value) -replace '[\t\r\n]+',' ' }) -join "`t")) }
  try{ [Windows.Forms.Clipboard]::SetText(($lines -join "`r`n")); Write-Log "Copied $($rows.Count) row(s) to the clipboard - paste into Notepad, Excel or e-mail." 'OK' }catch{ Write-Log "Clipboard unavailable: $($_.Exception.Message)" 'ERROR' } }
function New-GridMenu{ $cm=New-Object Windows.Forms.ContextMenuStrip
  [void]$cm.Items.Add('Copy selected rows',$null,{ Copy-GridText $this.Owner.SourceControl $false })
  [void]$cm.Items.Add('Copy all rows (with headers)',$null,{ Copy-GridText $this.Owner.SourceControl $true })
  $cm }
function New-Grid{
  $g=New-Object Windows.Forms.DataGridView; $g.Dock='Fill'; $g.ReadOnly=$true; $g.AllowUserToAddRows=$false; $g.RowHeadersVisible=$false
  $g.BorderStyle='None'; $g.BackgroundColor=C $Theme.Bg; $g.GridColor=C $Theme.Border; $g.EnableHeadersVisualStyles=$false
  $g.ColumnHeadersDefaultCellStyle.BackColor=C $Theme.Card; $g.ColumnHeadersDefaultCellStyle.ForeColor=C $Theme.Muted
  $g.DefaultCellStyle.BackColor=C $Theme.Bg; $g.DefaultCellStyle.ForeColor=C $Theme.Text; $g.DefaultCellStyle.SelectionBackColor=C $Theme.Border; $g.DefaultCellStyle.SelectionForeColor=C $Theme.Text
  $g.AlternatingRowsDefaultCellStyle.BackColor=C $Theme.Side; $g.AutoSizeColumnsMode='DisplayedCells'; $g.AutoSizeRowsMode='DisplayedCells'; $g.DefaultCellStyle.WrapMode='True'; $g.SelectionMode='FullRowSelect'; $g.MultiSelect=$true; $g.ClipboardCopyMode='EnableAlwaysIncludeHeaderText'; $g.ContextMenuStrip=(New-GridMenu)
  $g.Add_DataBindingComplete({ foreach($c in $this.Columns){ if($c.Width -gt 420){ $c.AutoSizeMode='None'; $c.Width=420 } } }); $g.CellBorderStyle='SingleHorizontal'; $g }
function New-Page($key,$title,$desc,[int]$topH=140){
  $p=New-Object Windows.Forms.Panel; $p.Dock='Fill'; $p.Visible=$false
  $host_=New-Object Windows.Forms.Panel; $host_.Dock='Fill'; $host_.Padding=New-Object Windows.Forms.Padding(24,0,24,16); $g=New-Grid; $host_.Controls.Add($g)
  $top=New-Object Windows.Forms.Panel; $top.Dock='Top'; $top.Height=$topH; $dv=New-Object Windows.Forms.Panel; $dv.Dock='Bottom'; $dv.Height=1; $dv.BackColor=C $Theme.Border; $top.Controls.Add($dv)
  $top.Controls.Add((New-Label $title 24 14 17 'Text' $true)); $top.Controls.Add((New-Label $desc 24 50 9.5 'Muted'))
  $p.Controls.Add($host_); $p.Controls.Add($top); $Script:Content.Controls.Add($p); $Script:Pages[$key]=$p
  [pscustomobject]@{Page=$p;Top=$top;Grid=$g} }
function Set-GridFilter($g,$text){
  $dt=$g.DataSource; if(-not ($dt -is [Data.DataTable])){ return }
  if([string]::IsNullOrWhiteSpace($text)){ $dt.DefaultView.RowFilter=''; return }
  $t=($text -replace "[\[\]%*']",'')
  $dt.DefaultView.RowFilter = (($dt.Columns | ForEach-Object { "[$($_.ColumnName)] LIKE '%$t%'" }) -join ' OR ') }
function Start-GridTask { param($Grid,[scriptblock]$Work,[object[]]$ArgList=@(),[string]$Label,[string[]]$Fn=@())
  Write-Log "Started: $Label"
  Invoke-Async -Work $Work -Arguments $ArgList -Functions $Fn -Context @{Grid=$Grid;Label=$Label} -Done {
    param($r,$ctx)
    $rows=@($r | Where-Object { $_ } | Select-Object * -ExcludeProperty RunspaceId,PSComputerName,PSShowComputerName)
    $ctx.Grid.DataSource=(ConvertTo-DataTable $rows); $ctx.Grid.Tag=@{Rows=$rows;Label=$ctx.Label}
    Write-Log "Completed: $($ctx.Label) ($($rows.Count) rows)" 'OK' } }
function Export-Grid($g){
  $t=$g.Tag
  if(-not $t -or -not $t.Rows){ Write-Log 'Nothing to export - run a query first.' 'WARN'; return }
  [void](Export-Report $t.Rows $t.Label) }
function Show-Page($key){
  foreach($k in $Script:Pages.Keys){ $Script:Pages[$k].Visible = ($k -eq $key); $Script:Nav[$k].BackColor = $(if($k -eq $key){ C $Theme.Card }else{ C $Theme.Side }); $Script:Nav[$k].ForeColor = $(if($k -eq $key){ C $Theme.Text }else{ C $Theme.Muted }); $Script:Nav[$k].Font = $(if($k -eq $key){ $FBold }else{ $FReg }); $Script:NavBar[$k].Visible = ($k -eq $key) }
  if($key -eq 'Reports'){ Update-ReportList }
  if($key -eq 'Dashboard'){ Update-Dashboard } }

# ---------- Form & layout ----------
$Form=New-Object Windows.Forms.Form; $Form.Text=$App.Name; $wa=[Windows.Forms.Screen]::PrimaryScreen.WorkingArea; $Form.Size=New-Object Drawing.Size([math]::Min(1260,$wa.Width),[math]::Min(800,$wa.Height)); $Form.MinimumSize=New-Object Drawing.Size([math]::Min(1020,$wa.Width),[math]::Min(700,$wa.Height)); if($wa.Width -lt 1300 -or $wa.Height -lt 840){ $Form.WindowState='Maximized' }
$Form.StartPosition='CenterScreen'; $Form.BackColor=C $Theme.Bg; $Form.ForeColor=C $Theme.Text; $Form.Font=New-Object Drawing.Font('Segoe UI',9)
$Script:Content=New-Object Windows.Forms.Panel; $Script:Content.Dock='Fill'
$Script:LogBox=New-Object Windows.Forms.TextBox; $Script:LogBox.Multiline=$true; $Script:LogBox.ReadOnly=$true; $Script:LogBox.ScrollBars='Vertical'; $Script:LogBox.Dock='Bottom'; $Script:LogBox.Height=110
$Script:LogBox.BackColor=C $Theme.Side; $Script:LogBox.ForeColor=C $Theme.Muted; $Script:LogBox.BorderStyle='None'; $Script:LogBox.Font=New-Object Drawing.Font('Consolas',9)
$Script:Progress=New-Object Windows.Forms.ProgressBar; $Script:Progress.Dock='Bottom'; $Script:Progress.Height=5; $Script:Progress.Style='Marquee'; $Script:Progress.MarqueeAnimationSpeed=30; $Script:Progress.Visible=$false
$side=New-Object Windows.Forms.Panel; $side.Dock='Left'; $side.Width=224; $side.BackColor=C $Theme.Side
$logBar=New-Object Windows.Forms.Panel; $logBar.Dock='Bottom'; $logBar.Height=38; $logBar.BackColor=C $Theme.Side
New-Btn $logBar 'Copy Results' 12 3 120 'Copy the table on the current page (all rows, with headers) to the clipboard' {
  if($Script:Pages['Dashboard'].Visible){ [Windows.Forms.Clipboard]::SetText((($CardKeys | ForEach-Object { "$_`t$($Script:Cards[$_].Text)" }) -join "`r`n")); Write-Log 'Dashboard copied to the clipboard.' 'OK'; return }
  $pg=$Script:Pages.Values | Where-Object { $_.Visible } | Select-Object -First 1; $g=$null; if($pg){ $g=Find-Grid $pg }
  if($g){ Copy-GridText $g $true } else { Write-Log 'This page has no table to copy.' 'WARN' } } | Out-Null
New-Btn $logBar 'Copy Log' 138 3 100 'Copy the activity log text to the clipboard' { if($Script:LogBox.Text){ [Windows.Forms.Clipboard]::SetText($Script:LogBox.Text); Write-Log 'Activity log copied to the clipboard.' 'OK' } else { Write-Log 'The log is empty.' 'WARN' } } | Out-Null
New-Btn $logBar 'Save Log As...' 244 3 120 'Save the activity log text to a file' { $d=New-Object Windows.Forms.SaveFileDialog; $d.Filter='Text file (*.txt)|*.txt'; $d.FileName="Otrava-log-$(Get-Date -Format yyyyMMdd-HHmm).txt"; if($d.ShowDialog() -eq 'OK'){ Set-Content $d.FileName $Script:LogBox.Text -Encoding UTF8; Write-Log "Log saved to $($d.FileName)" 'OK' } } | Out-Null
$Form.Controls.AddRange(@($Script:Content,$logBar,$Script:LogBox,$Script:Progress,$side))

$FReg=New-Object Drawing.Font('Segoe UI',9.5); $FBold=New-Object Drawing.Font('Segoe UI Semibold',9.5); $Script:NavBar=@{}; $Script:Strips=@{}
$navPanel=New-Object Windows.Forms.Panel; $navPanel.Dock='Fill'; $navPanel.AutoScroll=$true; $navPanel.BackColor=C $Theme.Side
$brand=New-Object Windows.Forms.Panel; $brand.Dock='Top'; $brand.Height=84; $brand.BackColor=C $Theme.Side
$brand.Controls.Add((New-Label 'OTRAVA' 20 16 20 'Text' $true 190)); $brand.Controls.Add((New-Label 'IT Network Maintenance Toolkit' 22 54 8.5 'Muted' $false 196))
$navDefs=@(@('','OVERVIEW'),@('Dashboard','Dashboard'),@('Perf','Performance Monitor'),
  @('','NETWORK'),@('NetInfo','Network Information'),@('Diag','Network Diagnostics'),@('Config','Network Configuration'),@('DHCP','DHCP Management'),@('WiFi','Wi-Fi Management'),@('Discovery','Network Discovery'),@('Fix','Fix-It Toolbox'),
  @('','SYSTEM'),@('Maint','Computer Maintenance'),@('Services','Services'),@('Firewall','Firewall'),@('Sched','Automated Maintenance'),
  @('','SECURITY'),@('Audit','Security Audit'),@('Snapshot','Config Snapshot'),
  @('','REMOTE'),@('Remote','Remote Administration'),@('Fleet','Fleet Health'),
  @('','REPORTING'),@('Client','Client Report'),@('Reports','Reports && Logs'),
  @('','APPLICATION'),@('SelfTest','Self-Test && Support'),@('Settings','Settings && About'))
$y=4
foreach($n in $navDefs){
  if(-not $n[0]){ $hl=New-Label $n[1] 20 ($y+10) 7.5 'Muted' $true 180; $navPanel.Controls.Add($hl); $y+=30; continue }
  $b=New-Object Windows.Forms.Button; $b.Text='   '+$n[1]; $b.Tag=$n[0]; $b.Location=New-Object Drawing.Point(0,$y); $b.Size=New-Object Drawing.Size(206,30)
  $b.FlatStyle='Flat'; $b.FlatAppearance.BorderSize=0; $b.TextAlign='MiddleLeft'; $b.BackColor=C $Theme.Side; $b.ForeColor=C $Theme.Muted; $b.Font=$FReg; $b.FlatAppearance.MouseOverBackColor=C $Theme.Card; $b.Cursor='Hand'
  $bar=New-Object Windows.Forms.Panel; $bar.Width=3; $bar.Dock='Left'; $bar.BackColor=C $Theme.Accent; $bar.Visible=$false; $b.Controls.Add($bar); $Script:NavBar[$n[0]]=$bar
  $b.Add_Click({ Show-Page $this.Tag }); $navPanel.Controls.Add($b); $Script:Nav[$n[0]]=$b; $y+=31 }
$mail=New-Object Windows.Forms.LinkLabel; $mail.Text=$App.Email; $mail.Dock='Bottom'; $mail.Height=26; $mail.TextAlign='MiddleCenter'; $mail.LinkColor=C $Theme.Accent; $mail.ActiveLinkColor=C $Theme.Text; $mail.LinkBehavior='HoverUnderline'
$mail.Add_Click({ Start-Process "mailto:$($App.Email)" }); $tip.SetToolTip($mail,'Contact support')
$Script:StatusLbl=New-Label 'Ready' 12 0 8.5 'Muted' $false 200; $Script:StatusLbl.Dock='Bottom'; $Script:StatusLbl.Height=60; $Script:StatusLbl.Padding=New-Object Windows.Forms.Padding(12,0,8,0)
$side.Controls.Add($navPanel); $side.Controls.Add($brand); $side.Controls.Add($mail); $side.Controls.Add($Script:StatusLbl)

# ---------- Dashboard ----------
$dash=New-Object Windows.Forms.Panel; $dash.Dock='Fill'; $dash.Visible=$false
$flow=New-Object Windows.Forms.FlowLayoutPanel; $flow.Dock='Fill'; $flow.AutoScroll=$true; $flow.Padding=New-Object Windows.Forms.Padding(18,6,10,10)
$dtop=New-Object Windows.Forms.Panel; $dtop.Dock='Top'; $dtop.Height=118
$dtop.Controls.Add((New-Label 'Dashboard' 24 14 17 'Text' $true)); $dtop.Controls.Add((New-Label 'Live overview of this computer, its network and its security status. Refreshes automatically.' 24 50 9.5 'Muted'))
New-Btn $dtop 'Refresh' 24 78 100 'Refresh the dashboard now' { Update-Dashboard } | Out-Null
$dash.Controls.Add($flow); $dash.Controls.Add($dtop); $Script:Content.Controls.Add($dash); $Script:Pages['Dashboard']=$dash
$CardKeys='Computer','User','Windows','IP Address','MAC Address','Gateway','DNS Servers','Adapters','Internet','CPU','RAM','Disk','Uptime','Firewall','Antivirus'
foreach($k in $CardKeys){
  $c=New-Object Windows.Forms.Panel; $c.Size=New-Object Drawing.Size(290,74); $c.Margin=New-Object Windows.Forms.Padding(6); $c.BackColor=C $Theme.Card; $st=New-Object Windows.Forms.Panel; $st.Width=3; $st.Dock='Left'; $st.BackColor=C $Theme.Border; $c.Controls.Add($st); $Script:Strips[$k]=$st
  $c.Controls.Add((New-Label $k.ToUpper() 12 8 8 'Muted' $false 266)); $v=New-Label '...' 12 30 11.5 'Text' $true 268; $v.AutoEllipsis=$true; $c.Controls.Add($v); $Script:Cards[$k]=$v; $flow.Controls.Add($c) }
function Update-Dashboard {
  if($Script:DashBusy){ return }; $Script:DashBusy=$true
  Invoke-Async -Work { Get-DashboardData } -Functions @('Get-DashboardData') -Done {
    param($r,$ctx)
    $d=$r | Select-Object -First 1
    if($d){
      foreach($k in $CardKeys){ $Script:Cards[$k].Text=[string]$d.$k; $Script:Cards[$k].ForeColor=C $Theme.Text }
      foreach($k in 'CPU','RAM','Disk'){ $n=[int](([string]$d.$k) -replace '\D.*$',''); $Script:Cards[$k].ForeColor = C $Theme[$(if($n -ge 90){'Bad'}elseif($n -ge 75){'Warn'}else{'Ok'})] }
      $Script:Cards['Internet'].ForeColor = C $Theme[$(if($d.Internet -eq 'Online'){'Ok'}else{'Bad'})]
      if(([string]$d.Firewall) -match 'Off'){ $Script:Cards['Firewall'].ForeColor=C $Theme.Warn }
    }
    if($d){ foreach($k in $CardKeys){ $col=$Script:Cards[$k].ForeColor; if($col.ToArgb() -eq (C $Theme.Text).ToArgb()){ $col=C $Theme.Accent }; $Script:Strips[$k].BackColor=$col } }
    $Script:DashBusy=$false } }

# ---------- Network Information ----------
$gN=New-Page 'NetInfo' 'Network Information' 'Adapters, addresses, routes, connections, ports and Wi-Fi details. Saved Wi-Fi passwords are never shown.'
$cb=New-Object Windows.Forms.ComboBox; $cb.DropDownStyle='DropDownList'; $cb.Items.AddRange($Script:NetKinds); $cb.SelectedIndex=0; $cb.Location=New-Object Drawing.Point(24,96); $cb.Width=230; $cb.FlatStyle='Flat'; $cb.BackColor=C $Theme.Card; $cb.ForeColor=C $Theme.Text
$gN.Top.Controls.Add($cb); $tip.SetToolTip($cb,'Choose which information to display')
New-Btn $gN.Top 'Load' 264 94 90 'Run the selected query' { Start-GridTask $gN.Grid { param($k) Get-NetworkData -Kind $k } @($cb.SelectedItem) "NetInfo-$($cb.SelectedItem)" @('Get-NetworkData') } | Out-Null
$sN=New-Text $gN.Top 380 100 240; $tip.SetToolTip($sN,'Filter the results table'); $gN.Top.Controls.Add((New-Label 'Search' 630 102 9 'Muted' $false 60))
$sN.Add_TextChanged({ Set-GridFilter $gN.Grid $sN.Text })
New-Btn $gN.Top 'Export Report' 700 94 130 'Save the current table as HTML, CSV and TXT in the Reports folder' { Export-Grid $gN.Grid } | Out-Null

# ---------- Network Diagnostics ----------
$gD=New-Page 'Diag' 'Network Diagnostics' 'Test reachability, DNS, ports and websites, or let the toolkit diagnose the connection step by step.' 232
$gD.Top.Controls.Add((New-Label 'TARGET (IP / hostname / domain)' 24 76 8 'Muted' $false 260)); $gD.Top.Controls.Add((New-Label 'PORT' 300 76 8 'Muted' $false 60)); $gD.Top.Controls.Add((New-Label 'SEARCH RESULTS' 400 76 8 'Muted' $false 200))
$tTarget=New-Text $gD.Top 24 96 260 '8.8.8.8'; $tPort=New-Text $gD.Top 300 96 70 '443'; $sD=New-Text $gD.Top 400 96 240
$sD.Add_TextChanged({ Set-GridFilter $gD.Grid $sD.Text })
function Start-Diag($action){
  $t=$tTarget.Text.Trim()
  if($action -eq 'Speed Test' -and [Windows.Forms.MessageBox]::Show('The speed test downloads about 25 MB from speed.cloudflare.com. Continue?','Speed test',[Windows.Forms.MessageBoxButtons]::YesNo,[Windows.Forms.MessageBoxIcon]::Question) -ne 'Yes'){ return }
  if($action -notin 'Diagnose','Speed Test' -and -not (Test-Target $t)){ Write-Log "Invalid target '$t' - enter a valid IP address, hostname or domain." 'WARN'; return }
  $p=443; if($action -eq 'Test Port' -and (-not [int]::TryParse($tPort.Text,[ref]$p) -or $p -lt 1 -or $p -gt 65535)){ Write-Log 'Invalid port - use 1 to 65535.' 'WARN'; return }
  Start-GridTask $gD.Grid { param($a,$t,$p) Invoke-Diag -Action $a -Target $t -Port $p } @($action,$t,$p) "Diag-$action" @('Invoke-Diag') }
New-Btn $gD.Top 'Ping' 24 140 100 'Send 4 ICMP packets and measure response time and packet loss' { Start-Diag 'Ping' } | Out-Null
New-Btn $gD.Top 'Traceroute' 130 140 100 'Show the network hops to the target' { Start-Diag 'Traceroute' } | Out-Null
New-Btn $gD.Top 'DNS Lookup' 236 140 100 'Resolve a name to its DNS records' { Start-Diag 'DNS Lookup' } | Out-Null
New-Btn $gD.Top 'Reverse DNS' 342 140 100 'Find the host name for an IP address' { Start-Diag 'Reverse DNS' } | Out-Null
New-Btn $gD.Top 'Test Port' 448 140 100 'Check whether a TCP port accepts connections (3 s timeout)' { Start-Diag 'Test Port' } | Out-Null
New-Btn $gD.Top 'Test Website' 554 140 100 'Check HTTP/HTTPS response time of a website' { Start-Diag 'Test Website' } | Out-Null
New-Btn $gD.Top 'Diagnose Network' 660 140 140 'Adapter, gateway, internet and DNS checks with an explanation of the likely fault' { Start-Diag 'Diagnose' } | Out-Null
New-Btn $gD.Top 'Export' 806 140 90 'Save the current results as HTML, CSV and TXT' { Export-Grid $gD.Grid } | Out-Null
New-Btn $gD.Top 'PathPing' 24 180 100 'Per-hop packet loss along the route (takes 1-3 minutes)' { Start-Diag 'PathPing' } | Out-Null
New-Btn $gD.Top 'MTU Test' 130 180 100 'Find the largest packet that passes without fragmenting' { Start-Diag 'MTU Test' } | Out-Null
New-Btn $gD.Top 'Speed Test' 236 180 100 'Download ~25 MB to estimate your internet speed' { Start-Diag 'Speed Test' } | Out-Null

# ---------- Network Configuration ----------
$gC=New-Page 'Config' 'Network Configuration' 'IP address, DNS, DHCP and adapter control. Every change asks for confirmation, is backed up to the Backups folder and is rolled back if it fails.' 262
$Script:SelAlias=$null
$Presets=[ordered]@{ 'Custom (manual)'=$null; 'Cloudflare'=@('1.1.1.1','1.0.0.1'); 'Google'=@('8.8.8.8','8.8.4.4'); 'Quad9'=@('9.9.9.9','149.112.112.112') }
function Start-NetCfg($action,$confirmText,[hashtable]$p=@{}){
  if(-not (Test-Admin)){ Write-Log 'Administrator rights are required for this change. Use Settings > Relaunch as Administrator.' 'WARN'; return }
  if(-not $Script:SelAlias){ Write-Log 'Select an adapter first: press Load Adapters, then click a row.' 'WARN'; return }
  if([Windows.Forms.MessageBox]::Show("$confirmText`r`n`r`nAdapter: $($Script:SelAlias)",'Confirm change',[Windows.Forms.MessageBoxButtons]::YesNo,[Windows.Forms.MessageBoxIcon]::Warning) -ne 'Yes'){ Write-Log "Cancelled: $action"; return }
  Write-Log "Applying $action on $($Script:SelAlias)" 'WARN'
  Start-GridTask $gC.Grid { param($a,$al,$ip,$pf,$gate,$dns,$bk) Invoke-NetConfig -Action $a -Alias $al -Ip $ip -Prefix $pf -Gateway $gate -Dns $dns -BackupDir $bk } @($action,$Script:SelAlias,$p.Ip,[int]$p.Prefix,$p.Gateway,@($p.Dns),$App.Backups) "NetCfg-$action" @('Invoke-NetConfig','Set-IPv4','Get-IPv4Snapshot') }
$gC.Grid.Add_SelectionChanged({ try{ $v=$gC.Grid.CurrentRow.Cells['Name'].Value; if($v){ $Script:SelAlias=[string]$v; $lblSel.Text="Selected adapter: $v" } }catch{} })
$lblSel=New-Label 'Selected adapter: none' 520 206 9.5 'Accent' $true 380; $gC.Top.Controls.Add($lblSel)
New-Btn $gC.Top 'Load Adapters' 24 94 100 'Load all adapters, then click a row to select one' { Start-GridTask $gC.Grid { Get-NetworkData -Kind 'Adapters' } @() 'NetCfg-Adapters' @('Get-NetworkData') } | Out-Null
New-Btn $gC.Top 'Enable' 130 94 100 'Enable the selected adapter' { Start-NetCfg 'Enable' 'Enable this adapter?' } | Out-Null
New-Btn $gC.Top 'Disable' 236 94 100 'Disable the selected adapter' { Start-NetCfg 'Disable' 'Disabling an adapter will interrupt any connection that uses it. Continue?' } | Out-Null
New-Btn $gC.Top 'Restart' 342 94 100 'Restart the selected adapter' { Start-NetCfg 'Restart' 'Restarting the adapter briefly disconnects it. Continue?' } | Out-Null
New-Btn $gC.Top 'Release' 448 94 100 'Release the DHCP lease' { Start-NetCfg 'Release' 'Releasing the DHCP lease will disconnect this adapter until it is renewed. Continue?' } | Out-Null
New-Btn $gC.Top 'Renew' 554 94 100 'Request a new DHCP lease' { Start-NetCfg 'Renew' 'Request a new DHCP lease?' } | Out-Null
New-Btn $gC.Top 'Flush DNS' 660 94 100 'Clear the DNS resolver cache' { Start-NetCfg 'FlushDns' 'Clear the DNS resolver cache?' } | Out-Null
New-Btn $gC.Top 'Register DNS' 766 94 110 'Re-register this computer in DNS' { Start-NetCfg 'RegisterDns' 'Re-register this computer in DNS?' } | Out-Null
$ly=140; foreach($l in @(@('IP ADDRESS',24),@('PREFIX',174),@('GATEWAY',234),@('DNS 1',384),@('DNS 2',524),@('DNS PRESET',664))){ $gC.Top.Controls.Add((New-Label $l[0] $l[1] $ly 8 'Muted' $false 130)) }
$tAddr=New-Text $gC.Top 24 158 140; $tPf=New-Text $gC.Top 174 158 50 '24'; $tGw=New-Text $gC.Top 234 158 140; $tD1=New-Text $gC.Top 384 158 130; $tD2=New-Text $gC.Top 524 158 130
$cbP=New-Object Windows.Forms.ComboBox; $cbP.DropDownStyle='DropDownList'; $cbP.Items.AddRange(@($Presets.Keys)); $cbP.SelectedIndex=0; $cbP.Location=New-Object Drawing.Point(664,158); $cbP.Width=200; $cbP.FlatStyle='Flat'; $cbP.BackColor=C $Theme.Card; $cbP.ForeColor=C $Theme.Text; $gC.Top.Controls.Add($cbP)
$cbP.Add_SelectedIndexChanged({ $v=$Presets[[string]$cbP.SelectedItem]; if($v){ $tD1.Text=$v[0]; $tD2.Text=$v[1] } })
function Get-DnsInput { $d=@($tD1.Text.Trim(),$tD2.Text.Trim() | Where-Object { $_ }); foreach($x in $d){ if(-not (Test-IPv4 $x)){ Write-Log "Invalid DNS server address: $x" 'WARN'; return $null } }; return ,$d }
New-Btn $gC.Top 'Apply Static IP' 24 200 130 'Set the IP, prefix, gateway and DNS entered above' {
  $ip=$tAddr.Text.Trim(); $gate=$tGw.Text.Trim(); $pf=0
  if(-not (Test-IPv4 $ip)){ Write-Log 'Invalid IP address.' 'WARN'; return }
  if(-not [int]::TryParse($tPf.Text,[ref]$pf) -or $pf -lt 1 -or $pf -gt 32){ Write-Log 'Invalid prefix - use 1 to 32.' 'WARN'; return }
  if($gate -and -not (Test-IPv4 $gate)){ Write-Log 'Invalid gateway address.' 'WARN'; return }
  if($gate -and -not (Test-SameSubnet $ip $gate $pf)){ Write-Log 'The gateway is not inside the subnet of the IP address.' 'WARN'; return }
  $dns=Get-DnsInput; if($null -eq $dns){ return }
  Start-NetCfg 'Static' "Apply static IPv4 $ip/$pf?`r`nThis may disconnect this computer. Current settings are backed up first and restored automatically if the change fails." @{Ip=$ip;Prefix=$pf;Gateway=$gate;Dns=$dns} } | Out-Null
New-Btn $gC.Top 'Use DHCP' 160 200 110 'Switch the adapter to automatic (DHCP) addressing and DNS' { Start-NetCfg 'DHCP' 'Switch to DHCP? Static IP and DNS settings will be replaced and this computer may briefly disconnect.' } | Out-Null
New-Btn $gC.Top 'Set DNS' 276 200 100 'Apply the DNS servers entered above' {
  $dns=Get-DnsInput; if($null -eq $dns -or $dns.Count -eq 0){ Write-Log 'Enter at least one DNS server.' 'WARN'; return }
  Start-NetCfg 'SetDns' "Set DNS to $($dns -join ', ')?`r`nPublic DNS providers can see your queries and may filter content - this affects privacy and filtering." @{Dns=$dns} } | Out-Null
New-Btn $gC.Top 'Reset DNS' 382 200 100 'Return DNS servers to automatic' { Start-NetCfg 'ResetDns' 'Reset DNS servers to automatic?' } | Out-Null
$gC.Top.Controls.Add((New-Label 'Backups are saved as JSON in the Backups folder. Changes need Administrator rights.' 24 238 8.5 'Muted' $false 700))

# ---------- Firewall ----------
$gF=New-Page 'Firewall' 'Firewall Management' 'View profiles and rules, create, enable, disable or delete rules. The firewall is never changed silently, and a backup is saved before every change.' 240
$Script:SelRule=$null; $MB=[Windows.Forms.MessageBoxDefaultButton]::Button2
function Start-Fw($action,$confirm=$null,[bool]$admin=$false,[hashtable]$p=@{}){
  if($admin -and -not (Test-Admin)){ Write-Log 'Administrator rights are required. Use Settings > Relaunch as Administrator.' 'WARN'; return }
  if($confirm -and [Windows.Forms.MessageBox]::Show($confirm,'Confirm firewall change',[Windows.Forms.MessageBoxButtons]::YesNo,[Windows.Forms.MessageBoxIcon]::Warning,$MB) -ne 'Yes'){ Write-Log "Cancelled: $action"; return }
  Start-GridTask $gF.Grid { param($a,$n,$d,$pr,$po,$ra,$bk) Invoke-Firewall -Action $a -Name $n -Direction $d -Protocol $pr -Port $po -RuleAction $ra -BackupDir $bk } @($action,[string]$p.Name,[string]$p.Dir,[string]$p.Proto,[string]$p.Port,[string]$p.Act,$App.Backups) "Firewall-$action" @('Invoke-Firewall') }
function Start-FwRule($action,$confirm){
  if(-not $Script:SelRule){ Write-Log 'Select a rule first: press Inbound or Outbound Rules, then click a row.' 'WARN'; return }
  Start-Fw $action "$confirm`r`n`r`nRule: $($Script:SelRuleName)" $true @{Name=$Script:SelRule} }
$gF.Grid.Add_SelectionChanged({ try{ $n=$gF.Grid.CurrentRow.Cells['Name'].Value; $d=$gF.Grid.CurrentRow.Cells['DisplayName'].Value; if($n -and $d){ $Script:SelRule=[string]$n; $Script:SelRuleName=[string]$d; $lblRule.Text="Selected rule: $d" } }catch{} })
$lblRule=New-Label 'Selected rule: none' 360 138 9.5 'Accent' $true 300; $gF.Top.Controls.Add($lblRule)
New-Btn $gF.Top 'Status' 24 94 100 'Show firewall profiles' { Start-Fw 'Status' } | Out-Null
New-Btn $gF.Top 'Inbound Rules' 130 94 100 'List inbound rules' { Start-Fw 'Rules' $null $false @{Dir='Inbound'} } | Out-Null
New-Btn $gF.Top 'Outbound Rules' 236 94 110 'List outbound rules' { Start-Fw 'Rules' $null $false @{Dir='Outbound'} } | Out-Null
New-Btn $gF.Top 'Blocked Log' 352 94 100 'Show recent blocked connections (needs auditing and Administrator)' { Start-Fw 'Blocked' } | Out-Null
New-Btn $gF.Top 'Export Config' 458 94 110 'Export the firewall configuration to the Backups folder' { Start-Fw 'Export' } | Out-Null
New-Btn $gF.Top 'Enable Firewall' 574 94 120 'Turn the firewall on for all profiles' { Start-Fw 'Enable' 'Enable Windows Firewall on all profiles?' $true } | Out-Null
New-Btn $gF.Top 'Disable Firewall' 700 94 130 'Turn the firewall off (strong warning)' { Start-Fw 'Disable' "WARNING: Disabling the firewall leaves this computer exposed to network attacks.`r`n`r`nOnly continue if you are sure and have another protection in place. Disable the firewall on ALL profiles?" $true } | Out-Null
New-Btn $gF.Top 'Enable Rule' 24 132 100 'Enable the selected rule' { Start-FwRule 'RuleOn' 'Enable this rule?' } | Out-Null
New-Btn $gF.Top 'Disable Rule' 130 132 100 'Disable the selected rule' { Start-FwRule 'RuleOff' 'Disable this rule?' } | Out-Null
New-Btn $gF.Top 'Delete Rule' 236 132 100 'Permanently delete the selected rule' { Start-FwRule 'RuleDelete' 'Permanently delete this rule? A backup is saved first.' } | Out-Null
$gF.Top.Controls.Add((New-Label 'Search' 700 142 9 'Muted' $false 50)); $sF=New-Text $gF.Top 752 138 200; $sF.Add_TextChanged({ Set-GridFilter $gF.Grid $sF.Text })
$fy=178; foreach($l in @(@('RULE NAME',24),@('PORT',254),@('DIRECTION',334),@('PROTOCOL',444),@('ACTION',534))){ $gF.Top.Controls.Add((New-Label $l[0] $l[1] $fy 8 'Muted' $false 110)) }
$tRn=New-Text $gF.Top 24 196 220; $tRp=New-Text $gF.Top 254 196 70 '8080'
function New-Combo($x,$w,$items){ $c=New-Object Windows.Forms.ComboBox; $c.DropDownStyle='DropDownList'; $c.Items.AddRange($items); $c.SelectedIndex=0; $c.Location=New-Object Drawing.Point($x,196); $c.Width=$w; $c.FlatStyle='Flat'; $c.BackColor=C $Theme.Card; $c.ForeColor=C $Theme.Text; $gF.Top.Controls.Add($c); $c }
$cDir=New-Combo 334 100 @('Inbound','Outbound'); $cPro=New-Combo 444 80 @('TCP','UDP'); $cAct=New-Combo 534 80 @('Allow','Block')
New-Btn $gF.Top 'Create Rule' 630 194 110 'Create a rule from the fields on the left' {
  $n=$tRn.Text.Trim(); $po=$tRp.Text.Trim()
  if($n -notmatch '^[\w .-]{1,60}$'){ Write-Log 'Enter a rule name (letters, digits, space, . - _ ; max 60).' 'WARN'; return }
  if($po -notmatch '^\d{1,5}(-\d{1,5})?$' -or (($po -split '-') | Where-Object { [int]$_ -lt 1 -or [int]$_ -gt 65535 })){ Write-Log 'Invalid port - use 1-65535 or a range like 8000-8100.' 'WARN'; return }
  Start-Fw 'Create' "Create rule 'Otrava - $n': $($cAct.Text) $($cDir.Text) $($cPro.Text) port $po ?" $true @{Name=$n;Dir=$cDir.Text;Proto=$cPro.Text;Port=$po;Act=$cAct.Text} } | Out-Null

# ---------- Services ----------
$gS=New-Page 'Services' 'Services Management' 'List, search, start, stop and restart Windows services. Critical system services are protected.' 176
$Script:SelSvc=$null
$SvcBlock='RpcSs','DcomLaunch','LSM','SamSs','BFE','EventLog','PlugPlay','CoreMessagingRegistrar'
$SvcWarn='Dhcp','Dnscache','mpssvc','LanmanWorkstation','LanmanServer','WinDefend','CryptSvc','Schedule','Winmgmt','wuauserv','NlaSvc','nsi','Netman'
function Start-Svc($action){
  if(-not (Test-Admin)){ Write-Log 'Administrator rights are required to control services.' 'WARN'; return }
  $n=$Script:SelSvc; if(-not $n){ Write-Log 'Select a service first: press List All Services, then click a row.' 'WARN'; return }
  if(($action -in 'Stop','Restart') -and ($n -in $SvcBlock)){ Write-Log "Refused: '$n' is a critical system service and stopping it can crash Windows." 'WARN'; return }
  $extra=''; if(($action -in 'Stop','Restart') -and ($n -in $SvcWarn)){ $extra="`r`n`r`nWARNING: '$n' is an important system service. Stopping it may break networking or security features." }
  if([Windows.Forms.MessageBox]::Show("$action service '$n'?$extra",'Confirm',[Windows.Forms.MessageBoxButtons]::YesNo,[Windows.Forms.MessageBoxIcon]::Warning,$MB) -ne 'Yes'){ Write-Log "Cancelled: $action $n"; return }
  Write-Log "$action service $n" 'WARN'
  Start-GridTask $gS.Grid { param($a,$n) Invoke-Svc -Action $a -Name $n } @($action,$n) "Service-$action-$n" @('Invoke-Svc') }
$gS.Grid.Add_SelectionChanged({ try{ $n=$gS.Grid.CurrentRow.Cells['Name'].Value; $d=$gS.Grid.CurrentRow.Cells['DisplayName'].Value; if($n -and $d){ $Script:SelSvc=[string]$n; $lblSvc.Text="Selected service: $d ($n)" } }catch{} })
$lblSvc=New-Label 'Selected service: none' 24 138 9.5 'Accent' $true 600; $gS.Top.Controls.Add($lblSvc)
New-Btn $gS.Top 'List All Services' 24 94 130 'List all services' { Start-GridTask $gS.Grid { Invoke-Svc -Action 'List' } @() 'Services-List' @('Invoke-Svc') } | Out-Null
New-Btn $gS.Top 'Stopped Automatic' 160 94 140 'Show automatic services that are not running' { Start-GridTask $gS.Grid { Invoke-Svc -Action 'StoppedAuto' } @() 'Services-StoppedAutomatic' @('Invoke-Svc') } | Out-Null
New-Btn $gS.Top 'Start' 306 94 90 'Start the selected service' { Start-Svc 'Start' } | Out-Null
New-Btn $gS.Top 'Stop' 402 94 90 'Stop the selected service' { Start-Svc 'Stop' } | Out-Null
New-Btn $gS.Top 'Restart' 498 94 90 'Restart the selected service' { Start-Svc 'Restart' } | Out-Null
New-Btn $gS.Top 'Export Report' 594 94 120 'Save the current table as HTML, CSV and TXT' { Export-Grid $gS.Grid } | Out-Null
$gS.Top.Controls.Add((New-Label 'Search' 730 102 9 'Muted' $false 50)); $sS=New-Text $gS.Top 782 100 200; $sS.Add_TextChanged({ Set-GridFilter $gS.Grid $sS.Text })

# ---------- Computer Maintenance ----------
$gM=New-Page 'Maint' 'Computer Maintenance' 'Disk, process, update and system checks plus safe clean-up. Cleaning only removes files older than 24 hours and always asks first.' 184
$MaintMeta=@{ CleanUserTemp=@('Delete files older than 24 hours from your user temp folder?',$false); CleanWinTemp=@('Delete files older than 24 hours from the Windows temp folder?',$true); Recycle=@('Permanently empty the Recycle Bin?',$false)
  SFC=@('Run System File Checker? This can take 10-30 minutes.',$true); DISM=@('Run the DISM health check?',$true); Basic=@('Run basic maintenance: flush DNS, delete user temp files older than 24 hours, check disk space?',$false) }
function Start-Maint($action){
  $m=$MaintMeta[$action]
  if($m -and $m[1] -and -not (Test-Admin)){ Write-Log 'Administrator rights are required for this task.' 'WARN'; return }
  if($m -and $m[0] -and [Windows.Forms.MessageBox]::Show($m[0],'Confirm',[Windows.Forms.MessageBoxButtons]::YesNo,[Windows.Forms.MessageBoxIcon]::Question) -ne 'Yes'){ Write-Log "Cancelled: $action"; return }
  Start-GridTask $gM.Grid { param($a) Invoke-Maint -Action $a } @($action) "Maint-$action" @('Invoke-Maint') }
$mh={ Start-Maint $this.Tag }
$mi=@(@('Disk Space','DiskSpace',24,94,100,'Free and used space on fixed disks'),@('Disk Health','DiskHealth',130,94,100,'Physical disk health status'),@('Top CPU','TopCPU',236,94,100,'Processes using the most CPU time'),@('Top Memory','TopMem',342,94,100,'Processes using the most memory'),
  @('Startup Apps','Startup',448,94,100,'Programs that start with Windows'),@('Updates Installed','Updates',554,94,120,'Installed Windows updates'),@('Check Updates','CheckUpdates',680,94,110,'Search for pending Windows updates'),@('Installed Apps','Apps',796,94,110,'Installed applications'),
  @('System Info','SysInfo',24,134,100,'Hardware and operating system summary'),@('Clean User Temp','CleanUserTemp',130,134,110,'Remove user temp files older than 24 hours'),@('Clean Windows Temp','CleanWinTemp',246,134,130,'Remove Windows temp files older than 24 hours (Administrator)'),@('Empty Recycle Bin','Recycle',382,134,120,'Empty the Recycle Bin'),
  @('SFC Scan','SFC',508,134,90,'System File Checker (Administrator, slow)'),@('DISM Check','DISM',604,134,100,'DISM image health check (Administrator)'),@('Run Basic Maintenance','Basic',710,134,160,'Flush DNS, clean user temp, check disk space'))
foreach($m in $mi){ $b=New-Btn $gM.Top $m[0] $m[2] $m[3] $m[4] $m[5] $mh; $b.Tag=$m[1] }
New-Btn $gM.Top 'Export Results' 876 134 110 'Save the current table as HTML, CSV and TXT' { Export-Grid $gM.Grid } | Out-Null

# ---------- Security Audit ----------
$gA=New-Page 'Audit' 'Network Security Audit' 'Read-only, defensive review of this computer: firewall, antivirus, remote access, SMB, accounts, ports, processes, drivers and event logs. Findings are rated Critical to Informational.' 140
New-Btn $gA.Top 'Run Full Audit' 24 94 140 'Run all checks (a few seconds to a minute). Administrator gives the most complete results.' { Start-GridTask $gA.Grid { Invoke-Audit } @() 'Security-Audit' @('Invoke-Audit') } | Out-Null
New-Btn $gA.Top 'Export Report' 170 94 120 'Save the audit as HTML, CSV and TXT' { Export-Grid $gA.Grid } | Out-Null
$gA.Top.Controls.Add((New-Label 'Search' 320 102 9 'Muted' $false 50)); $sA=New-Text $gA.Top 372 100 220; $tip.SetToolTip($sA,'Type a severity (e.g. High) or any word to filter'); $sA.Add_TextChanged({ Set-GridFilter $gA.Grid $sA.Text })
$gA.Grid.Add_CellFormatting({ param($s,$e)
  if($e.ColumnIndex -ge 0 -and $e.RowIndex -ge 0 -and $s.Columns[$e.ColumnIndex].Name -eq 'Severity'){
    $k=switch([string]$e.Value){ 'Critical'{'Bad'} 'High'{'Bad'} 'Medium'{'Warn'} 'Low'{'Accent'} default{'Muted'} }
    $e.CellStyle.ForeColor=C $Theme[$k] } })

# ---------- Network Discovery ----------
$gX=New-Page 'Discovery' 'Network Discovery' 'Find responding devices in a private network range you are authorised to scan. Scans are rate-limited; only the range you enter is scanned.' 188
$dy=76; foreach($l in @(@('NETWORK RANGE (CIDR)',24),@('TIMEOUT (ms)',214),@('THREADS',304),@('SPEED',384),@('TCP PORTS TO CHECK (optional)',494))){ $gX.Top.Controls.Add((New-Label $l[0] $l[1] $dy 8 'Muted' $false 200)) }
$tCidr=New-Text $gX.Top 24 96 170 '192.168.1.0/24'
function New-Num($x,$min,$max,$val,$w){ $n=New-Object Windows.Forms.NumericUpDown; $n.Minimum=$min; $n.Maximum=$max; $n.Value=$val; $n.Location=New-Object Drawing.Point($x,96); $n.Width=$w; $n.BackColor=C $Theme.Card; $n.ForeColor=C $Theme.Text; $gX.Top.Controls.Add($n); $n }
$nTo=New-Num 214 200 5000 800 70; $nTh=New-Num 304 1 64 32 60
$cSp=New-Object Windows.Forms.ComboBox; $cSp.DropDownStyle='DropDownList'; $cSp.Items.AddRange(@('Gentle','Normal','Fast')); $cSp.SelectedIndex=1; $cSp.Location=New-Object Drawing.Point(384,96); $cSp.Width=100; $cSp.FlatStyle='Flat'; $cSp.BackColor=C $Theme.Card; $cSp.ForeColor=C $Theme.Text; $gX.Top.Controls.Add($cSp)
$tPorts=New-Text $gX.Top 494 96 230 '22,80,443,445,3389'
New-Btn $gX.Top 'Start Scan' 24 140 120 'Scan the range above after confirmation' {
  $c=$tCidr.Text.Trim()
  if($c -notmatch '^(\d{1,3}\.){3}\d{1,3}/\d{1,2}$' -or -not (Test-IPv4 ($c -split '/')[0])){ Write-Log 'Invalid range - use CIDR such as 192.168.1.0/24.' 'WARN'; return }
  $ip=($c -split '/')[0]; $pf=[int]($c -split '/')[1]; $o=$ip -split '\.'
  if($pf -lt 20 -or $pf -gt 30){ Write-Log 'Prefix must be between /20 and /30 (max 4094 addresses).' 'WARN'; return }
  if(-not ($o[0] -eq '10' -or ($o[0] -eq '172' -and [int]$o[1] -ge 16 -and [int]$o[1] -le 31) -or ($o[0] -eq '192' -and $o[1] -eq '168') -or ($o[0] -eq '169' -and $o[1] -eq '254'))){ Write-Log 'Refused: only private ranges (10.x, 172.16-31.x, 192.168.x, 169.254.x) can be scanned.' 'WARN'; return }
  $ports=@(); if($tPorts.Text.Trim()){ foreach($x in ($tPorts.Text -split '[,; ]+' | Where-Object { $_ })){ $v=0; if(-not [int]::TryParse($x,[ref]$v) -or $v -lt 1 -or $v -gt 65535){ Write-Log "Invalid port: $x" 'WARN'; return }; $ports+=$v } }
  if($ports.Count -gt 20){ Write-Log 'Check at most 20 ports.' 'WARN'; return }
  $n=[math]::Pow(2,32-$pf)-2
  if([Windows.Forms.MessageBox]::Show("You are about to scan $c ($n addresses).`r`n`r`nOnly scan networks you own or are authorised to test. Continue?",'Authorised scan only',[Windows.Forms.MessageBoxButtons]::YesNo,[Windows.Forms.MessageBoxIcon]::Warning,$MB) -ne 'Yes'){ Write-Log 'Scan cancelled.'; return }
  $delay=@{Gentle=100;Normal=20;Fast=0}[[string]$cSp.SelectedItem]
  Write-Log "Discovery scan of $c started by user" 'WARN'
  Start-GridTask $gX.Grid { param($c,$t,$th,$d,$p) Invoke-Discovery -Cidr $c -TimeoutMs $t -Threads $th -DelayMs $d -Ports $p } @($c,[int]$nTo.Value,[int]$nTh.Value,$delay,[int[]]$ports) "Discovery-$($c -replace '/','_')" @('Invoke-Discovery') } | Out-Null
New-Btn $gX.Top 'Export Devices' 150 140 120 'Save discovered devices as HTML, CSV and TXT' { Export-Grid $gX.Grid } | Out-Null
$gX.Top.Controls.Add((New-Label 'Search' 300 148 9 'Muted' $false 50)); $sX=New-Text $gX.Top 352 144 220; $sX.Add_TextChanged({ Set-GridFilter $gX.Grid $sX.Text })

# ---------- Remote Administration ----------
$gRm=New-Page 'Remote' 'Remote Administration' 'Manage authorised computers over PowerShell Remoting (WinRM). Uses your current Windows account unless you tick alternate credentials; nothing is stored.' 218
$gRm.Top.Controls.Add((New-Label 'COMPUTER NAME OR IP' 24 76 8 'Muted' $false 200)); $gRm.Top.Controls.Add((New-Label 'SERVICE NAME (for Restart Service)' 520 76 8 'Muted' $false 250))
$tRc=New-Text $gRm.Top 24 96 220; $tRs=New-Text $gRm.Top 520 96 180 'Spooler'
$chkCred=New-Object Windows.Forms.CheckBox; $chkCred.Text='Use alternate credentials'; $chkCred.Location=New-Object Drawing.Point(262,98); $chkCred.Width=230; $chkCred.ForeColor=C $Theme.Text; $gRm.Top.Controls.Add($chkCred)
$RemoteMeta=@{ Restart='Restart {c} now? Anyone using it will lose unsaved work.'; Shutdown='Shut down {c}? It will have to be powered on manually afterwards.'; RestartService="Restart service '{s}' on {c}?" }
function Start-Remote($action){
  $c=$tRc.Text.Trim(); if(-not (Test-Target $c)){ Write-Log 'Enter a valid computer name or IP address.' 'WARN'; return }
  $svc=$tRs.Text.Trim(); if($action -eq 'RestartService' -and $svc -notmatch '^[\w.-]{1,80}$'){ Write-Log 'Enter the service name (for example Spooler).' 'WARN'; return }
  $msg=$RemoteMeta[$action]
  if($msg -and [Windows.Forms.MessageBox]::Show($msg.Replace('{c}',$c).Replace('{s}',$svc),'Confirm remote action',[Windows.Forms.MessageBoxButtons]::YesNo,[Windows.Forms.MessageBoxIcon]::Warning,$MB) -ne 'Yes'){ Write-Log "Cancelled: $action on $c"; return }
  $cred=$null; if($chkCred.Checked){ $cred=Get-Credential -Message "Credentials for $c"; if(-not $cred){ Write-Log 'Cancelled - no credentials entered.' 'WARN'; return } }
  $lvl=if($msg){'WARN'}else{'INFO'}; Write-Log "Remote $action on $c" $lvl
  Start-GridTask $gRm.Grid { param($c,$a,$n,$cr) Invoke-Remote -Computer $c -Action $a -Name $n -Cred $cr } @($c,$action,$svc,$cred) "Remote-$action-$c" @('Invoke-Remote') }
$rh={ Start-Remote $this.Tag }
$ri=@(@('Test Connection','Test',24,134,110,'Ping, WinRM port and WinRM service checks'),@('System Info','SysInfo',140,134,100,'Remote OS, model, RAM, uptime'),@('IP Config','IPConfig',246,134,100,'Remote IPv4 addresses'),@('Processes','Processes',352,134,100,'Top remote processes by memory'),
  @('Services','Services',458,134,100,'Remote services'),@('Disks','Disks',564,134,100,'Remote disk space'),@('Event Logs','Events',670,134,100,'Critical/error System events, last 24 h'),@('Generate Report','Report',776,134,120,'Health summary of the remote computer'),
  @('Restart Service','RestartService',24,172,120,'Restart the named service remotely'),@('Restart PC','Restart',150,172,100,'Restart the remote computer'),@('Shut Down PC','Shutdown',256,172,110,'Shut down the remote computer'))
foreach($m in $ri){ $b=New-Btn $gRm.Top $m[0] $m[2] $m[3] $m[4] $m[5] $rh; $b.Tag=$m[1] }
New-Btn $gRm.Top 'Export' 372 172 90 'Save the current table as HTML, CSV and TXT' { Export-Grid $gRm.Grid } | Out-Null

# ---------- Wi-Fi ----------
$gW=New-Page 'WiFi' 'Wi-Fi Management' 'Scan networks, see the current connection and signal, connect to a saved profile, disconnect, diagnose and create a Wi-Fi report. Saved passwords are never shown.' 176
$Script:SelWifi=$null
$gW.Grid.Add_SelectionChanged({ try{ $v=$null; foreach($col in 'SSID','ProfileName'){ if($gW.Grid.Columns.Contains($col)){ $v=$gW.Grid.CurrentRow.Cells[$col].Value } }; if($v){ $Script:SelWifi=[string]$v; $lblW.Text="Selected: $v" } }catch{} })
$lblW=New-Label 'Selected: none' 24 138 9.5 'Accent' $true 500; $gW.Top.Controls.Add($lblW)
function Start-Wifi($action){
  if($action -in 'Connect') { if(-not $Script:SelWifi){ Write-Log 'Select a network or saved profile in the table first.' 'WARN'; return }
    if([Windows.Forms.MessageBox]::Show("Connect to '$($Script:SelWifi)'? This needs a saved profile and may interrupt your current connection.",'Confirm',[Windows.Forms.MessageBoxButtons]::YesNo,[Windows.Forms.MessageBoxIcon]::Question) -ne 'Yes'){ return } }
  if($action -eq 'Disconnect' -and [Windows.Forms.MessageBox]::Show('Disconnect from Wi-Fi?','Confirm',[Windows.Forms.MessageBoxButtons]::YesNo,[Windows.Forms.MessageBoxIcon]::Question) -ne 'Yes'){ return }
  Start-GridTask $gW.Grid { param($a,$s) Invoke-Wifi -Action $a -Ssid $s } @($action,[string]$Script:SelWifi) "WiFi-$action" @('Invoke-Wifi','Get-NetworkData') }
$wh={ Start-Wifi $this.Tag }
$wi=@(@('Scan Networks','Networks',24,94,120,'List wireless networks in range with signal strength'),@('Current Connection','Current',150,94,140,'Connected network, signal, speed and adapter details'),@('Saved Profiles','Profiles',296,94,110,'Names of saved Wi-Fi profiles (no passwords)'),
  @('Connect','Connect',412,94,90,'Connect to the selected saved profile'),@('Disconnect','Disconnect',508,94,100,'Disconnect from Wi-Fi'),@('Diagnose','Diagnose',614,94,100,'Check service, adapter, signal and gateway'),@('Create Wi-Fi Report','Report',720,94,150,'Generate the Windows WLAN report (Administrator)'))
foreach($m in $wi){ $b=New-Btn $gW.Top $m[0] $m[2] $m[3] $m[4] $m[5] $wh; $b.Tag=$m[1] }
New-Btn $gW.Top 'Open Wi-Fi Report' 876 94 130 'Open the last generated WLAN report' { $f="$env:ProgramData\Microsoft\Windows\WlanReport\wlan-report-latest.html"; if(Test-Path $f){ Start-Process $f } else { Write-Log 'No Wi-Fi report yet - press Create Wi-Fi Report (Administrator).' 'WARN' } } | Out-Null
New-Btn $gW.Top 'Windows Wi-Fi Settings' 540 134 170 'Open the Windows network list to join a NEW network or enter a password' { Start-Process 'ms-availablenetworks:' } | Out-Null
New-Btn $gW.Top 'Export' 716 134 90 'Save the current table as HTML, CSV and TXT' { Export-Grid $gW.Grid } | Out-Null

# ---------- Performance Monitor ----------
Add-Type -AssemblyName System.Windows.Forms.DataVisualization -ErrorAction SilentlyContinue
$gP=New-Page 'Perf' 'Performance Monitor' 'Live CPU, RAM, disk, network throughput, latency, packet loss and connections. Press Start Monitoring; the newest sample is at the top of the table.' 140
$dtP=New-Object Data.DataTable; foreach($c in 'Time','CPU %','RAM %','Disk %','Net KB/s','Latency ms','Loss %','Connections'){ [void]$dtP.Columns.Add($c) }; $gP.Grid.DataSource=$dtP
$ch=$null; try{ $ch=New-Object Windows.Forms.DataVisualization.Charting.Chart; $ch.Dock='Top'; $ch.Height=200; $ch.BackColor=C $Theme.Bg
$ca=$ch.ChartAreas.Add('a'); $ca.BackColor=C $Theme.Bg; $ca.AxisY.Minimum=0; $ca.AxisY.Maximum=100; $ca.AxisX.LabelStyle.Enabled=$false
foreach($ax in $ca.AxisX,$ca.AxisY){ $ax.LineColor=C $Theme.Border; $ax.MajorGrid.LineColor=C $Theme.Border; $ax.LabelStyle.ForeColor=C $Theme.Muted }
$lg=$ch.Legends.Add('l'); $lg.BackColor=C $Theme.Bg; $lg.ForeColor=C $Theme.Muted; $lg.Docking='Top'
foreach($n in @(@('CPU %','Accent'),@('RAM %','Ok'),@('Disk %','Warn'))){ $s=$ch.Series.Add($n[0]); $s.ChartType='Line'; $s.BorderWidth=2; $s.Color=C $Theme[$n[1]] }
$gP.Grid.Parent.Controls.Add($ch) }catch{ $ch=$null }
$lblP=New-Label 'Monitoring stopped' 24 138 9.5 'Muted' $false 700; $gP.Top.Controls.Add($lblP)
$gP.Top.Controls.Add((New-Label 'INTERVAL (s)' 390 76 8 'Muted' $false 100)); $gP.Top.Controls.Add((New-Label 'LATENCY TARGET' 480 76 8 'Muted' $false 140))
$nPi=New-Object Windows.Forms.NumericUpDown; $nPi.Minimum=1; $nPi.Maximum=60; $nPi.Value=2; $nPi.Location=New-Object Drawing.Point(390,96); $nPi.Width=60; $nPi.BackColor=C $Theme.Card; $nPi.ForeColor=C $Theme.Text; $gP.Top.Controls.Add($nPi)
$tPt=New-Text $gP.Top 480 96 140 '1.1.1.1'
$Script:Pinger=New-Object Net.NetworkInformation.Ping; $perfTimer=New-Object Windows.Forms.Timer
function Add-PerfSample {
  try{
    $cpu=[math]::Round($Script:PC.Cpu.NextValue()); $dsk=[math]::Min(100,[math]::Round($Script:PC.Disk.NextValue())); $ram=[math]::Round(100-100*$Script:PC.Mem.NextValue()/$Script:TotalMB)
    $net=0; foreach($x in $Script:PC.Net){ $net+=$x.NextValue() }; $net=[math]::Round($net/1KB,1)
    $ms=''; $Script:PSent++; try{ $r=$Script:Pinger.Send($tPt.Text.Trim(),700); if($r.Status -eq 'Success'){ $ms=$r.RoundtripTime } else { $Script:PLost++ } }catch{ $Script:PLost++ }
    $loss=[math]::Round(100*$Script:PLost/$Script:PSent); $conn=[Net.NetworkInformation.IPGlobalProperties]::GetIPGlobalProperties().GetActiveTcpConnections().Count
    $r=$dtP.NewRow(); $r['Time']=(Get-Date -Format 'HH:mm:ss'); $r['CPU %']=$cpu; $r['RAM %']=$ram; $r['Disk %']=$dsk; $r['Net KB/s']=$net; $r['Latency ms']=$ms; $r['Loss %']=$loss; $r['Connections']=$conn
    $dtP.Rows.InsertAt($r,0); while($dtP.Rows.Count -gt 300){ $dtP.Rows.RemoveAt($dtP.Rows.Count-1) }
    if($ch){ foreach($p in @(@('CPU %',$cpu),@('RAM %',$ram),@('Disk %',$dsk))){ $pts=$ch.Series[$p[0]].Points; [void]$pts.AddY($p[1]); if($pts.Count -gt 60){ $pts.RemoveAt(0) } } }
    $up=(Get-Date)-$Script:Boot; $lblP.Text="CPU $cpu%  RAM $ram%  Disk $dsk%  Net $net KB/s  Latency $ms ms  Loss $loss%  |  Uptime $($up.Days)d $($up.Hours)h $($up.Minutes)m"
  }catch{ $perfTimer.Stop(); Write-Log "Monitoring stopped: $($_.Exception.Message)" 'ERROR' } }
$perfTimer.Add_Tick({ Add-PerfSample })
function Save-PerfRows { $gP.Grid.Tag=@{Label='Performance-Monitor';Rows=@($dtP.Rows | ForEach-Object { $o=[ordered]@{}; foreach($c in $dtP.Columns){ $o[$c.ColumnName]=$_[$c.ColumnName] }; [pscustomobject]$o })} }
New-Btn $gP.Top 'Start Monitoring' 24 94 140 'Begin live sampling' {
  if($perfTimer.Enabled){ return }
  try{ $Script:PC=@{ Cpu=New-Object Diagnostics.PerformanceCounter('Processor','% Processor Time','_Total'); Mem=New-Object Diagnostics.PerformanceCounter('Memory','Available MBytes'); Disk=New-Object Diagnostics.PerformanceCounter('PhysicalDisk','% Disk Time','_Total'); Net=@() }
    foreach($i in (New-Object Diagnostics.PerformanceCounterCategory('Network Interface')).GetInstanceNames()){ if($i -notmatch 'isatap|Loopback|Teredo|Pseudo'){ $Script:PC.Net+=New-Object Diagnostics.PerformanceCounter('Network Interface','Bytes Total/sec',$i) } }
    [void]$Script:PC.Cpu.NextValue(); [void]$Script:PC.Disk.NextValue(); foreach($x in $Script:PC.Net){ [void]$x.NextValue() }
    $Script:TotalMB=(Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory/1MB; $Script:Boot=(Get-CimInstance Win32_OperatingSystem).LastBootUpTime; $Script:PSent=0; $Script:PLost=0
    $perfTimer.Interval=[int]$nPi.Value*1000; $perfTimer.Start(); Write-Log 'Performance monitoring started.' 'OK'
  }catch{ Write-Log "Cannot read performance counters: $($_.Exception.Message)" 'ERROR' } } | Out-Null
New-Btn $gP.Top 'Stop Monitoring' 170 94 140 'Stop live sampling' { $perfTimer.Stop(); Save-PerfRows; $lblP.Text='Monitoring stopped'; Write-Log 'Performance monitoring stopped.' } | Out-Null
New-Btn $gP.Top 'Export Samples' 24 132 140 'Save the collected samples as HTML, CSV and TXT' { Save-PerfRows; Export-Grid $gP.Grid } | Out-Null

# ---------- Automated Maintenance ----------
$gT=New-Page 'Sched' 'Automated Maintenance' 'Schedule routines with Windows Task Scheduler. Each run writes an HTML / CSV / TXT report to the Reports folder. Tasks run as you, only while you are logged on; no password is stored.' 224
$Script:SelTask=$null
$gT.Grid.Add_SelectionChanged({ try{ $v=$gT.Grid.CurrentRow.Cells['TaskName'].Value; if($v){ $Script:SelTask=[string]$v; $lblT.Text="Selected task: $v" } }catch{} })
$lblT=New-Label 'Selected task: none' 24 138 9.5 'Accent' $true 500; $gT.Top.Controls.Add($lblT)
foreach($l in @(@('ROUTINE',24),@('FREQUENCY',264),@('TIME (HH:mm)',374))){ $gT.Top.Controls.Add((New-Label $l[0] $l[1] 76 8 'Muted' $false 200)) }
function New-TCombo($x,$w,$items){ $c=New-Object Windows.Forms.ComboBox; $c.DropDownStyle='DropDownList'; $c.Items.AddRange($items); $c.SelectedIndex=0; $c.Location=New-Object Drawing.Point($x,96); $c.Width=$w; $c.FlatStyle='Flat'; $c.BackColor=C $Theme.Card; $c.ForeColor=C $Theme.Text; $gT.Top.Controls.Add($c); $c }
$cRt=New-TCombo 24 230 @('DailyHealth','WeeklyMaintenance','SecurityAudit'); $cFq=New-TCombo 264 100 @('Daily','Weekly (Mon)'); $tTm=New-Text $gT.Top 374 96 70 '03:00'
$tip.SetToolTip($cRt,'DailyHealth: connectivity, disk, services, firewall, DNS flush.  WeeklyMaintenance: basic clean-up, updates check, high-risk audit findings.  SecurityAudit: full audit.')
function Start-Sched($action,$confirm=$null){
  if($action -in 'Enable','Disable','Remove','RunNow' -and -not $Script:SelTask){ Write-Log 'Select a task first: press Refresh List, then click a row.' 'WARN'; return }
  if($confirm -and [Windows.Forms.MessageBox]::Show($confirm,'Confirm',[Windows.Forms.MessageBoxButtons]::YesNo,[Windows.Forms.MessageBoxIcon]::Question) -ne 'Yes'){ return }
  Write-Log "Scheduler: $action $($Script:SelTask)" 'INFO'
  Start-GridTask $gT.Grid { param($a,$r,$f,$t,$root,$task) Invoke-Schedule -Action $a -Routine $r -Frequency $f -Time $t -Root $root -Task $task } @($action,$cRt.Text,$(if($cFq.Text -like 'Weekly*'){'Weekly'}else{'Daily'}),$tTm.Text.Trim(),$App.Root,[string]$Script:SelTask) "Schedule-$action" @('Invoke-Schedule') }
New-Btn $gT.Top 'Schedule Routine' 24 134 140 'Create or replace the scheduled task for the chosen routine' {
  if($tTm.Text.Trim() -notmatch '^([01]\d|2[0-3]):[0-5]\d$'){ Write-Log 'Time must look like 03:00 (24-hour).' 'WARN'; return }
  Start-Sched 'Register' "Schedule $($cRt.Text) $($cFq.Text) at $($tTm.Text)?" } | Out-Null
New-Btn $gT.Top 'Refresh List' 170 134 110 'List the scheduled Otrava tasks' { Start-Sched 'List' } | Out-Null
New-Btn $gT.Top 'Enable' 286 134 90 'Enable the selected task' { Start-Sched 'Enable' } | Out-Null
New-Btn $gT.Top 'Disable' 382 134 90 'Disable the selected task' { Start-Sched 'Disable' } | Out-Null
New-Btn $gT.Top 'Remove' 478 134 90 'Delete the selected task' { Start-Sched 'Remove' 'Delete the selected scheduled task?' } | Out-Null
New-Btn $gT.Top 'Run Task Now' 574 134 110 'Start the selected scheduled task immediately' { Start-Sched 'RunNow' } | Out-Null
New-Btn $gT.Top 'Run Routine Now' 24 176 150 'Run the chosen routine once, now, in a hidden window' {
  if([Windows.Forms.MessageBox]::Show("Run $($cRt.Text) now? A report will appear in the Reports folder.",'Confirm',[Windows.Forms.MessageBoxButtons]::YesNo,[Windows.Forms.MessageBoxIcon]::Question) -ne 'Yes'){ return }
  Start-Process powershell.exe -WindowStyle Hidden -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$($App.Root)\Run-Scheduled.ps1`" -Routine $($cRt.Text)"; Write-Log "Routine $($cRt.Text) started - see Reports." 'OK' } | Out-Null

# ---------- DHCP ----------
$gH=New-Page 'DHCP' 'DHCP Management' 'Client side: lease details, diagnosis and events. Server side (needs RSAT DHCP Server tools and rights): scopes, leases, free addresses, reservations and options. Server changes are backed up first.' 300
$hasDhcp=[bool](Get-Module -ListAvailable DhcpServer)
foreach($l in @(@('DHCP SERVER',24),@('SCOPE ID',200),@('RESERVATION IP',330),@('MAC ADDRESS',460),@('NAME',620))){ $gH.Top.Controls.Add((New-Label $l[0] $l[1] 76 8 'Muted' $false 140)) }
$tHs=New-Text $gH.Top 24 94 160 $env:COMPUTERNAME; $tHc=New-Text $gH.Top 200 94 120; $tHi=New-Text $gH.Top 330 94 120; $tHm=New-Text $gH.Top 460 94 150; $tHn=New-Text $gH.Top 620 94 130
foreach($l in @(@('ROUTER (option 3)',24),@('DNS SERVERS (option 6, comma separated)',200))){ $gH.Top.Controls.Add((New-Label $l[0] $l[1] 128 8 'Muted' $false 300)) }
$tHr=New-Text $gH.Top 24 146 160; $tHd=New-Text $gH.Top 200 146 250
function Start-Dhcp($action){
  $srv=$tHs.Text.Trim(); $sc=$tHc.Text.Trim(); $ip=$tHi.Text.Trim(); $mac=$tHm.Text.Trim(); $rt=$tHr.Text.Trim(); $dn=$tHd.Text.Trim()
  $server = $action -notin 'Config','Events','Diagnose'
  if($server){
    if(-not (Test-Target $srv)){ Write-Log 'Enter a valid DHCP server name or IP.' 'WARN'; return }
    if($action -in 'Leases','Free','Reservations','AddReservation','Options','SetOptions' -and -not (Test-IPv4 $sc)){ Write-Log 'Enter a valid Scope ID (for example 192.168.1.0).' 'WARN'; return }
    if($action -in 'AddReservation','RemoveReservation' -and -not (Test-IPv4 $ip)){ Write-Log 'Enter a valid reservation IP address.' 'WARN'; return }
    if($action -eq 'AddReservation'){ if($mac -notmatch '^([0-9A-Fa-f]{2}[-:]?){5}[0-9A-Fa-f]{2}$'){ Write-Log 'Enter a valid MAC address (AA-BB-CC-DD-EE-FF).' 'WARN'; return }; $mac=(($mac -replace '[-:]','') -split '(?<=\G.{2})' | Where-Object { $_ }) -join '-' }
    if($action -eq 'SetOptions'){ if(-not $rt -and -not $dn){ Write-Log 'Enter a router and/or DNS servers to set.' 'WARN'; return }
      if($rt -and -not (Test-IPv4 $rt)){ Write-Log 'Invalid router address.' 'WARN'; return }
      foreach($x in ($dn -split '\s*,\s*' | Where-Object { $_ })){ if(-not (Test-IPv4 $x)){ Write-Log "Invalid DNS server: $x" 'WARN'; return } } }
    if($action -in 'AddReservation','RemoveReservation','SetOptions'){
      if(-not (Test-Admin)){ Write-Log 'Administrator rights are required to change the DHCP server.' 'WARN'; return }
      if([Windows.Forms.MessageBox]::Show("$action on DHCP server $srv ?`r`n`r`nThe server configuration is exported to the Backups folder first; nothing changes if that fails.",'Confirm DHCP change',[Windows.Forms.MessageBoxButtons]::YesNo,[Windows.Forms.MessageBoxIcon]::Warning,$MB) -ne 'Yes'){ Write-Log "Cancelled: $action"; return } } }
  Start-GridTask $gH.Grid { param($a,$s,$sc,$ip,$mac,$n,$r,$d,$bk) Invoke-Dhcp -Action $a -Server $s -Scope $sc -Ip $ip -Mac $mac -Name $n -Router $r -Dns $d -BackupDir $bk } @($action,$srv,$sc,$ip,$mac,$tHn.Text.Trim(),$rt,$dn,$App.Backups) "DHCP-$action" @('Invoke-Dhcp') }
$hh={ Start-Dhcp $this.Tag }
$hi=@(@('DHCP Config','Config',24,190,110,'Lease and DHCP server details for each adapter',$false),@('DHCP Events','Events',140,190,110,'DHCP client events from the last 7 days',$false),@('Diagnose DHCP','Diagnose',256,190,120,'Detect APIPA addresses and lease problems',$false),
  @('Scopes','Scopes',24,232,90,'List DHCP scopes on the server',$true),@('Scope Stats','ScopeStats',120,232,100,'Free / in-use addresses per scope',$true),@('Statistics','Stats',226,232,90,'Server-wide statistics',$true),@('Leases','Leases',322,232,90,'Leases in the Scope ID above',$true),@('Free IPs','Free',418,232,90,'Next 20 free addresses in the scope',$true),
  @('Reservations','Reservations',24,266,110,'Reservations in the scope',$true),@('Add Reservation','AddReservation',140,266,130,'Reserve the IP above for the MAC above',$true),@('Remove Reservation','RemoveReservation',276,266,140,'Delete the reservation for the IP above',$true),@('Scope Options','Options',422,266,110,'Show scope options',$true),@('Set Options','SetOptions',538,266,100,'Set router and/or DNS options',$true))
foreach($m in $hi){ $b=New-Btn $gH.Top $m[0] $m[2] $m[3] $m[4] $(if($m[6] -and -not $hasDhcp){'Requires RSAT: DHCP Server Tools (not installed)'}else{$m[5]}) $hh; $b.Tag=$m[1]; if($m[6] -and -not $hasDhcp){ $b.Enabled=$false } }
New-Btn $gH.Top 'Export' 644 266 90 'Save the current table as HTML, CSV and TXT' { Export-Grid $gH.Grid } | Out-Null

function Add-StatusColors($g){ $g.Add_CellFormatting({ param($s,$e)
  if($e.ColumnIndex -ge 0 -and $e.RowIndex -ge 0 -and $s.Columns[$e.ColumnIndex].Name -eq 'Status'){
    $k=switch -Regex ([string]$e.Value){ '^(PASS|Reachable|Resolved|Open|Done|HEALTHY|Green|Applied|OK|Measured|Up to date|Saved|Scheduled|Started)' {'Ok'} '^(FAIL|Failed|Unreachable|Red|PROBLEM|Error|Invalid|Rolled)' {'Bad'} '^(WARN|Amber|Closed|Unknown|Skipped|Warning|FIXING|RESTART|NO LOCAL)' {'Warn'} default {'Text'} }
    $e.CellStyle.ForeColor=C $Theme[$k] } }) }
Add-StatusColors $gD.Grid; Add-StatusColors $gRm.Grid; Add-StatusColors $gH.Grid

# ---------- Fix-It Toolbox ----------
$gFx=New-Page 'Fix' 'Fix-It Toolbox' 'One-click repairs for common network faults. Each fix asks first and needs Administrator; a network configuration backup is saved to Backups before resets.' 184
$FixMeta=@{ Smart=@('Diagnose the connection and apply the matching fix (flush DNS and/or renew the IP lease). The network may drop briefly. A backup is saved first.',$true); FlushDns=@('Clear the DNS cache?',$true); FlushArp=@('Clear the ARP cache?',$true)
  RenewIp=@('Release and renew the IP address of all adapters? The connection drops briefly.',$true); Winsock=@('Reset Winsock? A restart is required afterwards.',$true); IpReset=@('Reset the TCP/IP stack? Static IP settings may be lost and a restart is required. A backup is saved first.',$true)
  RestartSvc=@('Restart the network services NlaSvc, netprofm and Dhcp? The network may drop briefly.',$true); ResetWifi=@('Restart the Wi-Fi service and wireless adapters? Wi-Fi disconnects briefly.',$true); Backup=@($null,$false) }
function Start-Fix($action){
  $m=$FixMeta[$action]
  if($m[1] -and -not (Test-Admin)){ Write-Log 'Administrator rights are required for this fix. Use Settings > Relaunch as Administrator.' 'WARN'; return }
  if($m[0] -and [Windows.Forms.MessageBox]::Show($m[0],'Confirm fix',[Windows.Forms.MessageBoxButtons]::YesNo,[Windows.Forms.MessageBoxIcon]::Warning,$MB) -ne 'Yes'){ Write-Log "Cancelled: $action"; return }
  Write-Log "Fix-It: $action" 'WARN'
  Start-GridTask $gFx.Grid { param($a,$bk) Invoke-Fix -Action $a -BackupDir $bk } @($action,$App.Backups) "Fix-$action" @('Invoke-Fix','Invoke-Diag') }
$fh={ Start-Fix $this.Tag }
$fi=@(@('Fix My Internet','Smart',24,94,150,'Diagnose the connection, then apply the matching fix automatically'),@('Flush DNS','FlushDns',180,94,100,'Clear the DNS cache'),@('Clear ARP','FlushArp',286,94,100,'Clear the ARP cache'),@('Renew IP','RenewIp',392,94,100,'Release and renew the IP lease'),@('Restart Net Services','RestartSvc',498,94,160,'Restart NlaSvc, netprofm and Dhcp'),
  @('Reset Winsock','Winsock',24,132,120,'Reset the Winsock catalog (restart needed)'),@('Reset TCP/IP','IpReset',150,132,120,'Reset the TCP/IP stack (restart needed)'),@('Reset Wi-Fi','ResetWifi',276,132,110,'Restart the Wi-Fi service and adapters'),@('Backup Config','Backup',392,132,120,'Save the current network configuration to Backups'))
foreach($m in $fi){ $b=New-Btn $gFx.Top $m[0] $m[2] $m[3] $m[4] $m[5] $fh; $b.Tag=$m[1] }
New-Btn $gFx.Top 'Export' 518 132 90 'Save the results as HTML, CSV and TXT' { Export-Grid $gFx.Grid } | Out-Null
Add-StatusColors $gFx.Grid

# ---------- Self-Test & Support ----------
$gSt=New-Page 'SelfTest' 'Self-Test & Support' 'Checks that every part of the toolkit can work on this PC and packs logs and system details into one zip for support (otrava.it@gmail.com). No passwords or credentials are collected.' 140
$Script:LastSelfTest=$null
New-Btn $gSt.Top 'Run Self-Test' 24 94 130 'Check modules, folders, privileges and Windows features' {
  $r=@(Get-SelfTestRows); $Script:LastSelfTest=$r; $gSt.Grid.DataSource=(ConvertTo-DataTable $r); $gSt.Grid.Tag=@{Rows=$r;Label='Self-Test'}
  Write-Log "Self-test finished: $(@($r | Where-Object Status -eq 'FAIL').Count) failed, $(@($r | Where-Object Status -eq 'WARN').Count) warning(s)." 'OK' } | Out-Null
New-Btn $gSt.Top 'Create Support Bundle' 160 94 170 'Zip the logs, self-test and system details (no passwords) for support' {
  $r=$Script:LastSelfTest; if(-not $r){ $r=@(Get-SelfTestRows) }
  try{ $z=New-SupportBundle $r; Write-Log "Support bundle created: $z" 'OK'; Start-Process explorer.exe "/select,`"$z`"" }catch{ Write-Log "Could not create the bundle: $($_.Exception.Message)" 'ERROR' } } | Out-Null
New-Btn $gSt.Top 'E-mail Support' 336 94 130 'Open a new e-mail to support - attach the zip created above' { Start-Process "mailto:$($App.Email)?subject=Otrava%20IT%20Toolkit%20support&body=Please%20describe%20the%20problem%20and%20attach%20the%20support%20zip." } | Out-Null
Add-StatusColors $gSt.Grid

# ---------- Fleet Health ----------
$gFl=New-Page 'Fleet' 'Fleet Health' 'Check many computers at once over WinRM and see Green / Amber / Red per machine (disk, RAM, firewall, stopped services, uptime). Uses your Windows account unless you tick alternate credentials.' 196
$gFl.Top.Controls.Add((New-Label 'COMPUTERS (one per line, up to 100)' 24 76 8 'Muted' $false 300))
$tFl=New-Object Windows.Forms.TextBox; $tFl.Multiline=$true; $tFl.ScrollBars='Vertical'; $tFl.Location=New-Object Drawing.Point(24,96); $tFl.Size=New-Object Drawing.Size(300,84); $tFl.BackColor=C $Theme.Card; $tFl.ForeColor=C $Theme.Text; $tFl.BorderStyle='FixedSingle'; $gFl.Top.Controls.Add($tFl)
$chkFc=New-Object Windows.Forms.CheckBox; $chkFc.Text='Use alternate credentials'; $chkFc.Location=New-Object Drawing.Point(350,142); $chkFc.Width=230; $chkFc.ForeColor=C $Theme.Text; $gFl.Top.Controls.Add($chkFc)
New-Btn $gFl.Top 'Import List...' 350 96 120 'Load computer names from a .txt or .csv file' {
  $d=New-Object Windows.Forms.OpenFileDialog; $d.Filter='Text or CSV (*.txt;*.csv)|*.txt;*.csv'
  if($d.ShowDialog() -eq 'OK'){ $n=foreach($l in (Get-Content $d.FileName)){ $x=($l -split ',')[0].Trim('" '); if($x -and $x -notin 'Computer','ComputerName','Name','Hostname'){ $x } }; $tFl.Text=($n -join "`r`n"); Write-Log "Imported $(@($n).Count) computer(s)." 'OK' } } | Out-Null
New-Btn $gFl.Top 'Check Fleet' 476 96 120 'Check every listed computer' {
  $list=@($tFl.Text -split '[\r\n,;]+' | ForEach-Object { $_.Trim() } | Where-Object { $_ } | Select-Object -Unique)
  if(-not $list){ Write-Log 'Enter or import at least one computer name.' 'WARN'; return }
  if($list.Count -gt 100){ Write-Log 'Maximum is 100 computers per check.' 'WARN'; return }
  foreach($x in $list){ if(-not (Test-Target $x)){ Write-Log "Invalid computer name: $x" 'WARN'; return } }
  $cred=$null; if($chkFc.Checked){ $cred=Get-Credential -Message 'Credentials for the fleet check'; if(-not $cred){ Write-Log 'Cancelled - no credentials entered.' 'WARN'; return } }
  Start-GridTask $gFl.Grid { param($l,$c) Invoke-Fleet -Computers $l -Cred $c } @($list,$cred) 'Fleet-Health' @('Invoke-Fleet') } | Out-Null
New-Btn $gFl.Top 'Export' 602 96 90 'Save the results as HTML, CSV and TXT' { Export-Grid $gFl.Grid } | Out-Null
Add-StatusColors $gFl.Grid

# ---------- Config Snapshot ----------
$gSn=New-Page 'Snapshot' 'Config Snapshot & Compare' 'Save a baseline of IP/DNS, firewall rules, services, listening ports, shares and administrators - then compare later to see exactly what changed. Read-only.' 140
New-Btn $gSn.Top 'Take Snapshot' 24 94 140 'Save the current configuration as a JSON baseline in Backups\snapshots' { Start-GridTask $gSn.Grid { param($d) Invoke-Snapshot -Action 'Take' -Dir $d } @($App.Backups) 'Snapshot-Take' @('Invoke-Snapshot','Get-ConfigSnapshot') } | Out-Null
New-Btn $gSn.Top 'Compare With Saved...' 170 94 170 'Compare the live configuration with a saved snapshot' {
  $dir=Join-Path $App.Backups 'snapshots'; if(-not (Test-Path $dir)){ [void](New-Item $dir -ItemType Directory -Force) }
  $d=New-Object Windows.Forms.OpenFileDialog; $d.InitialDirectory=$dir; $d.Filter='Snapshot (*.json)|*.json'
  if($d.ShowDialog() -eq 'OK'){ Start-GridTask $gSn.Grid { param($a,$p,$dd) Invoke-Snapshot -Action $a -Path $p -Dir $dd } @('Compare',$d.FileName,$App.Backups) 'Snapshot-Compare' @('Invoke-Snapshot','Get-ConfigSnapshot') } } | Out-Null
New-Btn $gSn.Top 'Open Snapshot Folder' 346 94 160 'Open the folder holding saved snapshots' { $dir=Join-Path $App.Backups 'snapshots'; if(-not (Test-Path $dir)){ [void](New-Item $dir -ItemType Directory -Force) }; Start-Process $dir } | Out-Null
New-Btn $gSn.Top 'Export' 512 94 90 'Save the results as HTML, CSV and TXT' { Export-Grid $gSn.Grid } | Out-Null
$gSn.Top.Controls.Add((New-Label 'Search' 620 102 9 'Muted' $false 50)); $sSn=New-Text $gSn.Top 672 100 200; $sSn.Add_TextChanged({ Set-GridFilter $gSn.Grid $sSn.Text })

# ---------- Client Report ----------
$gCl=New-Page 'Client' 'Client Report' 'Create a branded IT health-check report (HTML, optional PDF) for a customer: overall status, recommended actions, system, network, disks and security findings. Read-only.' 196
foreach($l in @(@('YOUR COMPANY',24),@('CUSTOMER',264),@('TECHNICIAN',504))){ $gCl.Top.Controls.Add((New-Label $l[0] $l[1] 76 8 'Muted' $false 200)) }
$tCo=New-Text $gCl.Top 24 96 230 $(if($User.Company){$User.Company}else{'Otrava IT'}); $tCu=New-Text $gCl.Top 264 96 230; $tTe=New-Text $gCl.Top 504 96 200 $(if($User.Technician){$User.Technician}else{$env:USERNAME})
$chkPdf=New-Object Windows.Forms.CheckBox; $chkPdf.Text='Also create a PDF (uses Microsoft Edge)'; $chkPdf.Location=New-Object Drawing.Point(24,130); $chkPdf.Width=320; $chkPdf.Checked=$true; $chkPdf.ForeColor=C $Theme.Text; $gCl.Top.Controls.Add($chkPdf)
$Script:LastReport=$null
New-Btn $gCl.Top 'Generate Client Report' 24 156 190 'Collect data and build the report (30-90 seconds)' {
  $cu=$tCu.Text.Trim(); if(-not $cu){ Write-Log 'Enter the customer name first.' 'WARN'; return }
  Save-UserSettings @{Company=$tCo.Text.Trim();Technician=$tTe.Text.Trim()}; Write-Log 'Collecting data for the client report (30-90 seconds)...'
  Invoke-Async -Work { [pscustomobject]@{ Dash=(Get-DashboardData); Diag=@(Invoke-Diag -Action 'Diagnose'); Disk=@(Invoke-Maint -Action 'DiskSpace'); Svc=@(Invoke-Svc -Action 'StoppedAuto'); Audit=@(Invoke-Audit) } } `
    -Functions @('Get-DashboardData','Invoke-Diag','Invoke-Maint','Invoke-Svc','Invoke-Audit') -Context @{Co=$tCo.Text.Trim();Cu=$cu;Te=$tTe.Text.Trim();Pdf=[bool]$chkPdf.Checked} -Done {
    param($r,$ctx)
    $d=$r | Select-Object -First 1; if(-not $d){ Write-Log 'The report data could not be collected - see the log above.' 'ERROR'; return }
    try{ $files=@(New-ClientReport $d $ctx.Co $ctx.Cu $ctx.Te $ctx.Pdf); $Script:LastReport=$files[0]
      $rows=@($files | ForEach-Object { [pscustomobject]@{Type=[IO.Path]::GetExtension($_).TrimStart('.').ToUpper();File=$_} }); $gCl.Grid.DataSource=(ConvertTo-DataTable $rows); $gCl.Grid.Tag=@{Rows=$rows;Label='Client-Report'}
      Write-Log "Client report created: $($files -join ', ')" 'OK'; Start-Process $files[-1] }catch{ Write-Log "Report failed: $($_.Exception.Message)" 'ERROR' } } } | Out-Null
New-Btn $gCl.Top 'Open Last Report' 220 156 150 'Open the most recent client report' { if($Script:LastReport -and (Test-Path $Script:LastReport)){ Start-Process $Script:LastReport } else { Write-Log 'No report generated in this session yet.' 'WARN' } } | Out-Null
New-Btn $gCl.Top 'Open Reports Folder' 376 156 160 'Open the Reports folder' { Start-Process $App.Reports } | Out-Null

# ---------- Reports & Logs ----------
$gR=New-Page 'Reports' 'Reports & Logs' 'Open exported reports, browse the activity history or clear application logs.'
function Update-ReportList {
  $rows=@(Get-ChildItem $App.Reports -File -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | ForEach-Object { [pscustomobject]@{Name=$_.Name;Modified=$_.LastWriteTime.ToString('yyyy-MM-dd HH:mm');SizeKB=[math]::Round($_.Length/1KB,1);Path=$_.FullName} })
  $gR.Grid.DataSource=(ConvertTo-DataTable $rows) }
New-Btn $gR.Top 'Refresh List' 24 94 110 'Reload the list of saved reports' { Update-ReportList } | Out-Null
New-Btn $gR.Top 'Open Selected' 140 94 120 'Open the selected report with its default program' { try{ Start-Process $gR.Grid.CurrentRow.Cells['Path'].Value }catch{ Write-Log 'Select a report in the list first.' 'WARN' } } | Out-Null
New-Btn $gR.Top 'Open Folder' 266 94 110 'Open the Reports folder in Explorer' { Start-Process $App.Reports } | Out-Null
New-Btn $gR.Top 'Activity History' 382 94 130 'Show the most recent log file as a table' {
  $f=Get-ChildItem $App.Logs -Filter *.log -ErrorAction SilentlyContinue | Sort-Object LastWriteTime | Select-Object -Last 1
  if(-not $f){ Write-Log 'No activity log yet.' 'WARN'; return }
  $rows=foreach($l in (Get-Content $f.FullName -Tail 500)){ if($l -match '^(\S+ \S+) \[(\w+)\] \[(.*?)\] (.*)$'){ [pscustomobject]@{Time=$matches[1];Level=$matches[2];User=$matches[3];Message=$matches[4]} } }
  $gR.Grid.DataSource=(ConvertTo-DataTable @($rows)) } | Out-Null
New-Btn $gR.Top 'Clear Logs' 518 94 110 'Delete all application log files (asks for confirmation)' {
  if([Windows.Forms.MessageBox]::Show('Delete all application log files? This cannot be undone.','Confirm',[Windows.Forms.MessageBoxButtons]::YesNo,[Windows.Forms.MessageBoxIcon]::Warning) -eq 'Yes'){
    Get-ChildItem $App.Logs -Filter *.log | Remove-Item -Force -ErrorAction SilentlyContinue; $Script:LogBox.Clear(); Write-Log 'Application logs cleared by user.' 'WARN' } } | Out-Null

# ---------- Settings & About ----------
$sp=New-Object Windows.Forms.Panel; $sp.Dock='Fill'; $sp.Visible=$false; $Script:Content.Controls.Add($sp); $Script:Pages['Settings']=$sp
$sp.Controls.Add((New-Label 'Settings & About' 24 14 17 'Text' $true)); $sp.Controls.Add((New-Label 'Administrator status, refresh interval and application information.' 24 50 9.5 'Muted'))
$isAdmin=Test-Admin
$sp.Controls.Add((New-Label ('Privileges: ' + $(if($isAdmin){'Running as Administrator'}else{'Standard user - some functions need elevation'})) 24 96 10 $(if($isAdmin){'Ok'}else{'Warn'}) $true))
New-Btn $sp 'Relaunch as Administrator' 24 128 200 'Restart the toolkit with administrator rights (UAC prompt)' {
  if([Windows.Forms.MessageBox]::Show("Administrator rights are needed to change network, firewall and service settings.`r`nRestart the toolkit elevated?",'Elevation',[Windows.Forms.MessageBoxButtons]::YesNo,[Windows.Forms.MessageBoxIcon]::Question) -eq 'Yes'){
    try{ if($PSCommandPath){ Start-Process powershell.exe -Verb RunAs -ArgumentList "-NoProfile -ExecutionPolicy Bypass -STA -File `"$PSCommandPath`"" }else{ Start-Process ([Diagnostics.Process]::GetCurrentProcess().MainModule.FileName) -Verb RunAs }; $Form.Close() }catch{ Write-Log 'Elevation was cancelled or failed.' 'WARN' } } } | Out-Null
$sp.Controls.Add((New-Label 'Dashboard refresh interval (seconds)' 24 180 9.5 'Muted' $false 260))
$num=New-Object Windows.Forms.NumericUpDown; $num.Minimum=10; $num.Maximum=600; $num.Value=30; $num.Location=New-Object Drawing.Point(290,178); $num.Width=70; $num.BackColor=C $Theme.Card; $num.ForeColor=C $Theme.Text; $sp.Controls.Add($num)
$dashTimer=New-Object Windows.Forms.Timer; $dashTimer.Interval=30000; $dashTimer.Add_Tick({ if($Script:Pages['Dashboard'].Visible){ Update-Dashboard } }); $dashTimer.Start()
if($User.RefreshSeconds){ $num.Value=[math]::Min(600,[math]::Max(10,[int]$User.RefreshSeconds)) }; $dashTimer.Interval=[int]$num.Value*1000
$num.Add_ValueChanged({ $dashTimer.Interval=[int]$num.Value*1000; Save-UserSettings @{RefreshSeconds=[int]$num.Value}; Write-Log "Refresh interval set to $($num.Value) s (saved)" })
$sp.Controls.Add((New-Label 'Reports folder' 24 218 9.5 'Muted' $false 260)); $tRep=New-Text $sp 290 216 400 $App.Reports; $tRep.ReadOnly=$true
New-Btn $sp 'Browse...' 700 212 100 'Choose where reports are saved' { $d=New-Object Windows.Forms.FolderBrowserDialog; $d.SelectedPath=$App.Reports; if($d.ShowDialog() -eq 'OK'){ try{ if(-not (Test-Path $d.SelectedPath)){ New-Item $d.SelectedPath -ItemType Directory -Force | Out-Null }; $App.Reports=$d.SelectedPath; $tRep.Text=$d.SelectedPath; Save-UserSettings @{ReportsPath=$d.SelectedPath}; Write-Log "Reports folder set to $($d.SelectedPath)" 'OK' }catch{ Write-Log $_.Exception.Message 'ERROR' } } } | Out-Null
$about = "$($App.Name)`r`n$($App.Subtitle)`r`nVersion: $($App.Version)`r`nSupport: $($App.Email)`r`n`r`nHELP`r`n- Dashboard: live status of this PC; click Refresh for an instant update.`r`n- Network Information: pick a topic, press Load, filter with Search, Export saves HTML/CSV/TXT.`r`n- Network Diagnostics: enter a target and press a test; 'Diagnose Network' runs the full check sequence.`r`n- Network Configuration: Load Adapters, click a row, then change IP / DNS / DHCP or the adapter state (needs Administrator).`r`n- Firewall / Services / Computer Maintenance: press a list button, click a row to select it, then use the action buttons (Administrator for changes; every change asks first).`r`n- Security Audit: Run Full Audit for a Critical-to-Informational findings list, then Export Report.`r`n- Network Discovery: enter a private CIDR range you are authorised to scan, set speed and ports, then Start Scan.`r`n- Remote Administration: enter a computer, press Test Connection first; WinRM must be enabled on the remote PC.`r`n- Wi-Fi: Scan Networks, select a saved profile, Connect. Use Windows Wi-Fi Settings to join a new secured network.`r`n- Performance Monitor: Start Monitoring for live chart and table; Export Samples saves them.`r`n- Automated Maintenance: pick a routine, frequency and time, then Schedule Routine.`r`n- DHCP Management: client diagnosis works everywhere; server buttons need RSAT DHCP Server tools.`r`n- Fix-It Toolbox: 'Fix My Internet' diagnoses then repairs; other buttons are single fixes (Administrator).`r`n- Config Snapshot: Take Snapshot, change things, then Compare With Saved to see differences.`r`n- Fleet Health: list computers, Check Fleet for Green/Amber/Red.`r`n- Client Report: company, customer and technician, then Generate (HTML + PDF).`r`n- Self-Test & Support: Run Self-Test, then Create Support Bundle and e-mail it.`r`n- Reports && Logs: open saved reports and review the activity history.`r`n`r`nFor authorized systems and networks only. Hover over any button for a description."
$sp.Controls.Add((New-Label $about 24 280 9.5 'Text' $false 820)); $sp.Controls[$sp.Controls.Count-1].Height=260

# ---------- Start ----------
$Form.Add_Shown({ Write-Log "$($App.Short) $($App.Version) started - admin: $isAdmin"; Show-Page 'Dashboard' })
$Form.Add_FormClosing({ $dashTimer.Stop(); $perfTimer.Stop(); Write-Log 'Application closed.' })
[void]$Form.ShowDialog()
}catch{ Show-StartupError $_ }
