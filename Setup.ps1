# Run locally from a reviewed checkout, in the intended Windows account.
[CmdletBinding()]
param(
 [Parameter(Mandatory)][ValidateSet('Host','Join')][string]$Role,
 [Parameter(Mandatory)][ValidatePattern('^([0-9a-fA-F]{16}|trusted-lan)$')][string]$Network,
 [Parameter(Mandatory)][string]$Game,
 [ipaddress]$HostIP='10.77.44.1',
 [ipaddress]$GuestIP='10.77.44.2',
 [switch]$NetworkOnly
)
$ErrorActionPreference='Stop'
$Game=(Resolve-Path -LiteralPath $Game).Path
$py=Join-Path $Game 'python\pythonw.exe'
$version=Get-Content -LiteralPath (Join-Path $Game 'system256\tc4-link\version.txt') -Raw
if ($version.Trim() -ne '0.2.18' -or !(Test-Path -LiteralPath $py)) { throw 'Expected TC4 Recomp 0.2.18' }
$localIP=$GuestIP.IPAddressToString
if ($Role -eq 'Host') { $localIP=$HostIP.IPAddressToString }
foreach ($ip in $HostIP,$GuestIP) {
 if ($ip.IPAddressToString -notmatch '^(10\.|192\.168\.|172\.(1[6-9]|2[0-9]|3[01])\.)') {throw 'Use private IPv4 addresses'}
}
if ($HostIP.Equals($GuestIP)) { throw 'Duplicate addresses' }
if ($NetworkOnly) {
 $identity=[Security.Principal.WindowsIdentity]::GetCurrent()
 if (!([Security.Principal.WindowsPrincipal]$identity).IsInRole('Administrators')) { throw 'Run network setup as administrator' }
 if ($Network -ne 'trusted-lan') {
 $cli=Join-Path ([Environment]::GetFolderPath('ProgramFiles')) 'ZeroTier\One\zerotier-cli.bat'
 if (!(Test-Path -LiteralPath $cli)) { $cli=Join-Path ([Environment]::GetFolderPath('ProgramFilesX86')) 'ZeroTier\One\zerotier-cli.bat' }
 if (!(Test-Path -LiteralPath $cli)) { throw 'Install ZeroTier One first' }
 & $cli info
 & $cli join $Network
 if ($LASTEXITCODE) {throw 'ZeroTier join failed'}
 Start-Sleep 3
 $nets=(& $cli -j listnetworks | Out-String | ConvertFrom-Json)
 $net=$nets | Where-Object { $_.nwid -eq $Network -or $_.id -eq $Network }
 if (!$net -or $net.type -ne 'PRIVATE' -or $net.status -ne 'OK' -or
     !(($net.assignedAddresses | ForEach-Object { ($_ -split '/')[0] }) -contains $localIP)) {
    throw "Check authorization, PRIVATE network and assigned IP $localIP in Central. Then repeat -NetworkOnly."
 }
 }
 if ($Role -eq 'Host') {
   $nic=Get-NetIPAddress -IPAddress $localIP -AddressFamily IPv4 | ForEach-Object { Get-NetAdapter -InterfaceIndex $_.InterfaceIndex }
   if ($Network -ne 'trusted-lan' -and $nic.InterfaceDescription -notlike '*ZeroTier*') { throw 'Check ZeroTier adapter name and network ID' }
   $rule="TC4-Multiplayer-$Network-$localIP-$GuestIP"
   if (!(Get-NetFirewallRule -Name $rule -ErrorAction SilentlyContinue)) {
     New-NetFirewallRule -Name $rule -DisplayName $rule -Direction Inbound -Action Allow -Protocol TCP -LocalPort 8020,8021 -LocalAddress $localIP -RemoteAddress $GuestIP.IPAddressToString -Program $py -Profile Any | Out-Null
   }
 }
 return
}
$nic=Get-NetIPAddress -IPAddress $localIP -AddressFamily IPv4 | ForEach-Object { Get-NetAdapter -InterfaceIndex $_.InterfaceIndex }
if ($Network -ne 'trusted-lan' -and $nic.InterfaceDescription -notlike '*ZeroTier*') {throw 'Check ZeroTier network ID and local IP'}
$folder=Join-Path $Game 'Multiplayer'
$shortcut=Join-Path ([Environment]::GetFolderPath('DesktopDirectory')) "Time Crisis 4 - $Role.lnk"
$config=Join-Path $folder 'config.json'
$scriptFile=Join-Path $folder 'multiplayer.py'
if ((Test-Path $shortcut) -or (Test-Path $config) -or (Test-Path $scriptFile)) { throw 'Existing shortcut or configuration. Back it up before replacing.' }
New-Item -ItemType Directory -Force -Path $folder | Out-Null
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'multiplayer.py') -Destination $scriptFile
@{role=$Role.ToLowerInvariant();network=$Network;adapter=([guid]$nic.InterfaceGuid).ToString();host=$HostIP.IPAddressToString;guest=$GuestIP.IPAddressToString} |
 ConvertTo-Json | Set-Content -LiteralPath $config -Encoding UTF8
$link=(New-Object -ComObject WScript.Shell).CreateShortcut($shortcut)
$link.TargetPath=$py
$link.Arguments='-E -s -B "'+$scriptFile+'"'
$link.WorkingDirectory=$Game
$link.IconLocation=(Join-Path $Game 'TC4.ico')+',0'
$link.Save()
Write-Output $shortcut

