# Local fixtures only. No CLI calls, adapter changes or firewall access.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Network.ps1')
function Get-TC4Network {
    if (!$script:states.Count) {throw 'Unexpected poll'}
    $script:states.Dequeue()
}
function Start-Sleep {param($Seconds)}
function Get-NetIPAddress {param($IPAddress,$AddressFamily,$AddressState,$ErrorAction) [pscustomobject]@{InterfaceIndex=1}}
function Get-NetAdapter {param($InterfaceIndex) [pscustomobject]@{Status='Up'; InterfaceDescription='ZeroTier test'}}
$script:states=New-Object System.Collections.Queue
$states.Enqueue(@{status='ACCESS_DENIED'})
$states.Enqueue(@{status='OK';type='PRIVATE';assignedAddresses=@('10.77.44.99/24')})
$states.Enqueue(@{status='OK';type='PRIVATE';assignedAddresses=@('10.77.44.2/24')})
Wait-TC4Network fake 0000000000000000 '10.77.44.2' 1
if ($states.Count) {throw 'Premature success'}
$states.Enqueue(@{status='OK';type='PUBLIC'})
try {
    Wait-TC4Network fake 0000000000000000 '10.77.44.2' 1
    throw 'Public network accepted'
} catch {if ($_.Exception.Message -notlike 'Expected PRIVATE*') {throw}}
Write-Output 'PASS'
