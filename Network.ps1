function Get-TC4Cli {
    foreach ($dir in 'ProgramFilesX86','ProgramFiles') {
        $base = [Environment]::GetFolderPath($dir)
        if (!$base) { continue }
        $file = Join-Path $base 'ZeroTier\One\zerotier-cli.bat'
        if (Test-Path -LiteralPath $file -PathType Leaf) { return $file }
    }
    throw 'ZeroTier One CLI not installed.'
}

function Get-TC4Network($Cli, $Id) {
    $raw = & $Cli -j listnetworks | Out-String
    if ($LASTEXITCODE -or !$raw.Trim().StartsWith('[')) { throw 'ZeroTier CLI unavailable. Check service and permissions.' }
    ($raw | ConvertFrom-Json) | Where-Object { $_.nwid -eq $Id -or $_.id -eq $Id }
}

function Wait-TC4Network($Cli, $Id, $Ip, $TimeoutMinutes) {
    $clock = [Diagnostics.Stopwatch]::StartNew()
    $previous = ''
    while ($clock.Elapsed.TotalMinutes -lt $TimeoutMinutes) {
        $net = Get-TC4Network $Cli $Id
        $status = [string]$net.status
        if ($status -eq 'OK') {
            if ($net.type -ne 'PRIVATE') { throw 'Expected PRIVATE network. Check Central.' }
            $ips = @($net.assignedAddresses | ForEach-Object { ($_ -split '/')[0] })
            if ($ips -contains $Ip) {
                $addr = Get-NetIPAddress -IPAddress $Ip -AddressFamily IPv4 -AddressState Preferred -ErrorAction SilentlyContinue
                $nic = $addr | ForEach-Object { Get-NetAdapter -InterfaceIndex $_.InterfaceIndex }
                if ($nic.Status -eq 'Up' -and $nic.InterfaceDescription -like '*ZeroTier*') {
                    Write-Host "ZeroTier OK, PRIVATE, $Ip"
                    return
                }
                $msg = "Ожидаю готовности адаптера Windows ($Ip)"
            } else {
                $msg = "Авторизация получена. Назначьте $Ip в Central. Сейчас: $($ips -join ', ')"
            }
        } elseif ($status -eq 'ACCESS_DENIED') {
            $msg = "Ожидаю Authorize в ZeroTier Central и назначения $Ip"
        } elseif ($status -in 'NOT_FOUND','PORT_ERROR','CLIENT_TOO_OLD') {
            throw "ZeroTier: $status"
        } else {
            $msg = "Ожидаю настройки ZeroTier ($status)"
        }
        if ($msg -ne $previous) { Write-Host $msg; $previous = $msg }
        Start-Sleep -Seconds 3
    }
    throw "Timeout after $TimeoutMinutes min. Check Central and run Setup.ps1 again. Network membership retained."
}
