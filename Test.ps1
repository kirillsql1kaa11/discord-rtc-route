$ErrorActionPreference = 'Stop'
$src = Get-Content "$PSScriptRoot\Install.ps1" -Raw
. ([scriptblock]::Create($src.Substring($src.IndexOf('$monitor ='),$src.IndexOf('$exe =')-$src.IndexOf('$monitor ='))))
$results = @()
function Get-NetAdapter { [pscustomobject]@{Status='Up';Name='Ethernet';ifIndex=77} }
function Get-NetRoute { param($InterfaceIndex,$DestinationPrefix,$NextHop)
    if ($DestinationPrefix -eq '0.0.0.0/0') { [pscustomobject]@{ifIndex=$InterfaceIndex;NextHop='192.0.2.1'} }
}
function New-NetRoute { param($DestinationPrefix,$InterfaceIndex,$NextHop,$PolicyStore,$RouteMetric)
    $script:results += "$InterfaceIndex $DestinationPrefix"
}
function Get-Process { $true }
function Get-Item { [pscustomobject]@{LastWriteTime=(Get-Date)} }
function Get-Content {
    foreach ($address in '104.29.155.210:19318','104.29.147.26:19336','104.29.147.26:19336','104.29.147.27:12345','192.0.2.4:19336','35.217.51.25:50005','35.217.41.35:50100','35.217.51.36:19336','35.217.42.31:50005','35.218.42.31:50005','35.217.256.21:50003','104.29.155.56:50005','35.217.51.33:50101','104.29.136.12:19333','104.29.256.1:19333','104.28.136.12:19333') {
        "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss.fff')] [123] (udp_socket.cpp:116): TryConnect: $address with ssrc: 1"
    }
}
& ([scriptblock]::Create($body.Replace('while ($true)','foreach ($iteration in 1)').Replace('Start-Sleep -Seconds 1','throw')))
if (($results -join ',') -ne '77 162.159.129.235/32,77 162.159.128.235/32,77 162.159.138.234/32,77 162.159.130.235/32,77 162.159.137.234/32,77 104.29.155.210/32,77 104.29.147.26/32,77 35.217.51.25/32,77 35.217.41.35/32,77 35.217.42.31/32,77 104.29.136.12/32') { throw "Unexpected routes $results" }
$results = @()
$fixedTime = Get-Date
function Get-Item { [pscustomobject]@{LastWriteTime=$fixedTime} }
function Get-NetAdapter { [pscustomobject]@{Status='Up';Name='Ethernet';ifIndex=(76+$iteration)} }
$retry = $body.Replace('while ($true)','foreach ($iteration in 1,2)').Replace('Start-Sleep -Seconds 1','throw').Replace('$now = Get-Date','$now = $fixedTime.AddSeconds(6 * $iteration)')
& ([scriptblock]::Create($retry))
if ($results -notcontains '78 104.29.136.12/32') { throw 'Route not restored after adapter change' }
'PASS'
