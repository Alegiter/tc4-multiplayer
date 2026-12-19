[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][string]$Game,
    [switch]$LeaveNetwork
)
$ErrorActionPreference='Stop'
$Game=(Resolve-Path -LiteralPath $Game).Path
$folder=Join-Path $Game 'Multiplayer'
$config=Join-Path $folder 'config.json'
$scriptFile=Join-Path $folder 'multiplayer.py'
$py=Join-Path $Game 'python\pythonw.exe'
if (!(Test-Path -LiteralPath $config -PathType Leaf)) { throw 'No Multiplayer/config.json. Nothing removed.' }
if ((Get-Item -LiteralPath $folder).Attributes -band [IO.FileAttributes]::ReparsePoint) {throw 'Refusing linked Multiplayer directory'}
$c=Get-Content -LiteralPath $config -Raw | ConvertFrom-Json
$id=[string]$c.network
if ($id -notmatch '^([0-9a-f]{16}|trusted-lan)\z' -or $c.role -notin 'host','join' -or !$c.adapter) {throw 'Unexpected config'}
foreach ($value in $c.host,$c.guest) {
    if ([string]$value -notmatch '^\d{1,3}(\.\d{1,3}){3}\z' -or ([ipaddress]$value).IPAddressToString -ne $value) {throw 'Invalid IP'}
}
$role=if ($c.role -eq 'host') {'Host'} else {'Join'}
$shortcut=Join-Path ([Environment]::GetFolderPath('DesktopDirectory')) "Time Crisis 4 - $role.lnk"
$files=@()
if (Test-Path -LiteralPath $shortcut) {
    $link=(New-Object -ComObject WScript.Shell).CreateShortcut($shortcut)
    if ($link.TargetPath -eq $py -and $link.Arguments -eq ('-E -s -B "'+$scriptFile+'"')) {
        $files+=$shortcut
    } else {Write-Warning 'Shortcut target differs, keeping it.'}
}
if (Test-Path -LiteralPath $scriptFile) {
    if ((Get-FileHash -LiteralPath $scriptFile).Hash -ne (Get-FileHash -LiteralPath (Join-Path $PSScriptRoot 'multiplayer.py')).Hash) {
        throw 'Launcher differs from this release. Back it up and use the matching checkout.'
    }
    $files+=$scriptFile
}
$files+=$config
if ($role -eq 'Host') {
    $name="TC4-Multiplayer-$id-$($c.host)-$($c.guest)"
    $rule=Get-NetFirewallRule -Name $name -ErrorAction SilentlyContinue
    if ($rule) {
        if (($rule | Get-NetFirewallApplicationFilter).Program -ne $py) {throw 'Unexpected firewall program'}
        if ($PSCmdlet.ShouldProcess($name,'Remove TC4 firewall rule')) {
            $rule | Remove-NetFirewallRule -Confirm:$false
        }
    }
}
if ($LeaveNetwork -and $id -ne 'trusted-lan') {
    if ($PSCmdlet.ShouldProcess($id,'Leave only this ZeroTier network')) {
        . (Join-Path $PSScriptRoot 'Network.ps1')
        $cli=Get-TC4Cli
        if (Get-TC4Network $cli $id) {
            & $cli leave $id
            if ($LASTEXITCODE) {throw 'ZeroTier leave failed'}
            Start-Sleep 1
            if (Get-TC4Network $cli $id) {throw 'Network still listed. Retry after checking ZeroTier.'}
        }
    }
}
foreach ($file in $files) {
    if ($PSCmdlet.ShouldProcess($file,'Remove TC4 multiplayer file')) {
        Remove-Item -LiteralPath $file -Confirm:$false
    }
}
if (!(Get-ChildItem -LiteralPath $folder -Force | Select-Object -First 1) -and $PSCmdlet.ShouldProcess($folder,'Remove empty folder')) {
    [IO.Directory]::Delete($folder,$false)
}
