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
    foreach ($address in '104.29.155.210:19318','104.29.147.26:19336','104.29.147.26:19336','104.29.147.27:12345','192.0.2.4:19336') {
        "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss.fff')] [123] (udp_socket.cpp:116): TryConnect: $address with ssrc: 1"
    }
}
& ([scriptblock]::Create($body.Replace('while ($true)','foreach ($iteration in 1)').Replace('Start-Sleep -Seconds 1','throw')))
if (($results -join ',') -ne '77 104.29.155.210/32,77 104.29.147.26/32') { throw "Unexpected routes $results" }
'PASS'
