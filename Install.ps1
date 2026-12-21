#Requires -RunAsAdministrator
$ErrorActionPreference = 'Stop'
$name = 'DiscordVoiceRoute'
$user = [Security.Principal.WindowsIdentity]::GetCurrent().Name
$monitor = {
    $log = Join-Path $env:APPDATA 'discord\logs\discord-webrtc_0'
    $controlRefresh = [datetime]::MinValue
    $refresh = [datetime]::MinValue
    $seen = @{}
    $recent = @{}
    while ($true) {
        Start-Sleep -Milliseconds 500
        try {
            $now = Get-Date
            if ($now -ge $refresh) {
                $nic = @(Get-NetAdapter -Physical | Where-Object { $_.Status -eq 'Up' -and $_.Name -eq 'Ethernet' })
                $gw = $null
                if ($nic.Count -eq 1) {
                    $gw = Get-NetRoute -InterfaceIndex $nic[0].ifIndex -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Sort-Object RouteMetric | Select-Object -First 1
                }
                $refresh = $now.AddSeconds(5)
                $seen = @{}
            }
            if (!$gw) { continue }
            if (!(Get-Process Discord -ErrorAction SilentlyContinue)) { $recent = @{}; $stamp = $null; continue }
            if ($now -ge $controlRefresh) {
                $controlRefresh = $now.AddSeconds(5)
                foreach ($key in @($recent.Keys)) {
                    if ($recent[$key] -lt $now.AddHours(-2)) { $recent.Remove($key) }
                }
                foreach ($server in (@('162.159.129.235','162.159.128.235','162.159.138.234','162.159.130.235','162.159.137.234') + @($recent.Keys))) {
                    $target = $server + '/32'
                    if (!(Get-NetRoute -DestinationPrefix $target -InterfaceIndex $gw.ifIndex -NextHop $gw.NextHop -ErrorAction SilentlyContinue)) {
                        New-NetRoute -PolicyStore ActiveStore -DestinationPrefix $target -InterfaceIndex $gw.ifIndex -NextHop $gw.NextHop -RouteMetric 15 -ErrorAction Stop | Out-Null
                    }
                }
            }
            $file = Get-Item -LiteralPath $log -ErrorAction SilentlyContinue
            if (!$file -or $file.LastWriteTime -lt $now.AddMinutes(-5) -or $stamp -eq $file.LastWriteTime) { continue }
            $stamp = $file.LastWriteTime
            $lines = Get-Content -LiteralPath $log -Tail 800 -ErrorAction Stop
            foreach ($line in $lines) {
                if ($line -notmatch '^\[([0-9-]{10} [0-9:]{8})\.\d+\] \[\d+\] \(udp_socket\.cpp:\d+\): TryConnect: ((?:104\.29|35\.217)\.(?:[1-9]?[0-9]|1[0-9]{2}|2[0-4][0-9]|25[0-5])\.(?:[1-9]?[0-9]|1[0-9]{2}|2[0-4][0-9]|25[0-5])):(\d{5}) with ssrc:') { continue }
                $ip = $Matches[2]
                $port = [int]$Matches[3]
                if ($seen[$ip]) { continue }
                if ($ip.StartsWith('35.217.')) {
                    if ($port -lt 50000 -or $port -gt 50100) { continue }
                } elseif ($port -lt 19294 -or $port -gt 19344) { continue }
                $time = [datetime]::ParseExact($Matches[1],'yyyy-MM-dd HH:mm:ss',$null)
                if ([math]::Abs(($now - $time).TotalSeconds) -gt 300) { continue }
                $recent[$ip] = $time
                $prefix = $ip + '/32'
                if (!(Get-NetRoute -DestinationPrefix $prefix -InterfaceIndex $gw.ifIndex -NextHop $gw.NextHop -ErrorAction SilentlyContinue)) {
                    New-NetRoute -PolicyStore ActiveStore -DestinationPrefix $prefix -InterfaceIndex $gw.ifIndex -NextHop $gw.NextHop -RouteMetric 15 -ErrorAction Stop | Out-Null
                }
                $seen[$ip] = $true
            }
        } catch { $stamp = $null; Start-Sleep -Seconds 1 }
    }
}
$body = ($monitor.ToString().Trim() -replace '\r?\n\s*','; ' -replace '\{; ','{ ' -replace '; \}',' }')
[void][scriptblock]::Create($body)
$exe = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
$action = New-ScheduledTaskAction -Execute $exe -Argument ('-NoProfile -NonInteractive -WindowStyle Hidden -Command "' + $body + '"')
$trigger = New-ScheduledTaskTrigger -AtLogOn -User $user
$principal = New-ScheduledTaskPrincipal -UserId $user -LogonType Interactive -RunLevel Highest
$options = New-ScheduledTaskSettingsSet -ExecutionTimeLimit ([timespan]::Zero) -MultipleInstances IgnoreNew -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -RestartCount 5 -RestartInterval (New-TimeSpan -Minutes 1)
$old = Get-ScheduledTask -TaskName $name -ErrorAction SilentlyContinue
if ($old -and $old.Actions.Arguments -notlike '*discord-webrtc_0*') { throw 'Task name already in use' }
Register-ScheduledTask -TaskName $name -Action $action -Trigger $trigger -Settings $options -Principal $principal -Description 'Discord voice and stream UDP host routes via physical Ethernet' -Force | Out-Null
Stop-ScheduledTask -TaskName $name
Start-ScheduledTask -TaskName $name
