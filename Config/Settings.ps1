$Script:App = @{
  Name     = 'OTRAVA IT NETWORK MAINTENANCE & MANAGEMENT TOOLKIT'
  Short    = 'Otrava IT Toolkit'
  Subtitle = 'Professional Computer, Network Diagnostics, Maintenance and Administration System'
  Version  = '1.6.0'
  Email    = 'otrava.it@gmail.com'
  Root     = $(if((Split-Path $PSScriptRoot -Leaf) -eq 'Config'){ Split-Path $PSScriptRoot -Parent }else{ $PSScriptRoot })
}
$App.Logs    = Join-Path $App.Root 'Logs'
$App.Reports = Join-Path $App.Root 'Reports'
$App.Backups = Join-Path $App.Root 'Backups'
# Saved user settings (refresh interval, reports folder)
$App.UserFile = Join-Path $PSScriptRoot 'user-settings.json'; $Script:User=@{}
if(Test-Path $App.UserFile){ try{ (Get-Content $App.UserFile -Raw | ConvertFrom-Json).PSObject.Properties | ForEach-Object { $User[$_.Name]=$_.Value } }catch{} }
if($User.ReportsPath){ try{ if(-not (Test-Path $User.ReportsPath)){ New-Item $User.ReportsPath -ItemType Directory -Force | Out-Null }; $App.Reports=$User.ReportsPath }catch{} }
foreach($d in $App.Logs,$App.Reports,$App.Backups){ if(-not (Test-Path $d)){ New-Item $d -ItemType Directory -Force | Out-Null } }
# Muted slate theme - no bright colours
$Script:Theme = @{ Bg='#16181D'; Side='#1B1E25'; Card='#23272F'; Border='#323843'; Text='#D3D8DF'; Muted='#8B94A3'; Accent='#6C8EA8'; Ok='#7FA591'; Warn='#B9A06B'; Bad='#B07178' }
