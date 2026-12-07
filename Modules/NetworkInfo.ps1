$Script:NetKinds = @('Adapters','IP Addresses','DHCP Status','DNS Servers','Routing Table','ARP Table','Active Connections','Listening Ports','Network Profiles','Wi-Fi Connection','Saved Wi-Fi Profiles','Public IP','Host and DNS Suffix')

function Get-NetworkData { param([string]$Kind)
  switch($Kind){
    'Adapters'            { Get-NetAdapter | Select-Object Name,InterfaceDescription,Status,MacAddress,LinkSpeed }
    'IP Addresses'        { Get-NetIPAddress | Select-Object InterfaceAlias,AddressFamily,IPAddress,PrefixLength,PrefixOrigin }
    'DHCP Status'         { Get-NetIPInterface | Select-Object InterfaceAlias,AddressFamily,Dhcp,ConnectionState,NlMtu }
    'DNS Servers'         { Get-DnsClientServerAddress | Where-Object { $_.ServerAddresses } | Select-Object InterfaceAlias,AddressFamily,@{n='DNSServers';e={$_.ServerAddresses -join ', '}} }
    'Routing Table'       { Get-NetRoute | Select-Object DestinationPrefix,NextHop,RouteMetric,InterfaceAlias,AddressFamily }
    'ARP Table'           { Get-NetNeighbor -AddressFamily IPv4 | Select-Object IPAddress,LinkLayerAddress,State,InterfaceAlias }
    'Active Connections'  { Get-NetTCPConnection -State Established | Select-Object LocalAddress,LocalPort,RemoteAddress,RemotePort,State,@{n='Process';e={(Get-Process -Id $_.OwningProcess -ErrorAction SilentlyContinue).ProcessName}} }
    'Listening Ports'     {
      Get-NetTCPConnection -State Listen | Select-Object @{n='Protocol';e={'TCP'}},LocalAddress,LocalPort,@{n='Process';e={(Get-Process -Id $_.OwningProcess -ErrorAction SilentlyContinue).ProcessName}}
      Get-NetUDPEndpoint | Select-Object @{n='Protocol';e={'UDP'}},LocalAddress,LocalPort,@{n='Process';e={(Get-Process -Id $_.OwningProcess -ErrorAction SilentlyContinue).ProcessName}} }
    'Network Profiles'    { Get-NetConnectionProfile | Select-Object Name,InterfaceAlias,NetworkCategory,IPv4Connectivity,IPv6Connectivity }
    'Wi-Fi Connection'    {
      $o = netsh wlan show interfaces
      $rows = foreach($l in $o){ if($l -match '^\s+(.+?)\s+:\s(.*)$'){ [pscustomobject]@{Property=$matches[1];Value=$matches[2]} } }
      if($rows){ $rows } else { [pscustomobject]@{Property='Wi-Fi';Value='No wireless interface found or WLAN service not running'} } }
    'Saved Wi-Fi Profiles'{
      $o = netsh wlan show profiles   # names only - passwords are never retrieved
      foreach($l in $o){ if($l -match '^\s+(?:All User|User) Profile\s+:\s(.+)$'){ [pscustomobject]@{ProfileName=$matches[1]} } } }
    'Public IP'           { try{ [pscustomobject]@{PublicIP=(Invoke-RestMethod 'https://api.ipify.org' -TimeoutSec 6);Source='api.ipify.org'} }catch{ [pscustomobject]@{PublicIP='Unavailable';Source='No internet access or request blocked'} } }
    'Host and DNS Suffix' { [pscustomobject]@{Hostname=$env:COMPUTERNAME;DomainOrWorkgroup=(Get-CimInstance Win32_ComputerSystem).Domain;DnsSuffixSearchList=((Get-DnsClientGlobalSetting).SuffixSearchList -join ', ')} }
  }
}
