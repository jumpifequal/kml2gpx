param(
    [string]$Configuration = "Release",
    [string]$Platform = "x64"
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$exe = Join-Path $root "$Platform\$Configuration\kml2gpx.exe"
$msbuild = "C:\Program Files\Microsoft Visual Studio\18\Professional\MSBuild\Current\Bin\MSBuild.exe"

function Invoke-Cmd($Command, $WorkingDirectory) {
    Push-Location $WorkingDirectory
    try {
        cmd /c $Command
        if ($LASTEXITCODE -ne 0) {
            throw "Command failed with exit code ${LASTEXITCODE}: $Command"
        }
    }
    finally {
        Pop-Location
    }
}

function Invoke-CmdExpectFailure($Command, $WorkingDirectory) {
    Push-Location $WorkingDirectory
    try {
        cmd /c $Command
        if ($LASTEXITCODE -eq 0) {
            throw "Command unexpectedly succeeded: $Command"
        }
    }
    finally {
        Pop-Location
    }
}

function Assert-FileContains($Path, [string[]]$Patterns) {
    $text = Get-Content -LiteralPath $Path -Raw
    foreach ($pattern in $Patterns) {
        if ($text -notlike "*$pattern*") {
            throw "Expected '$Path' to contain '$pattern'"
        }
    }
}

Write-Host "[test] Building kml2gpx..."
Invoke-Cmd "set Path=& `"$msbuild`" Kml2Gpx.sln /p:Configuration=$Configuration /p:Platform=$Platform /m" $root

Write-Host "[test] Point -> waypoint with elevation and time..."
Invoke-Cmd "`"$exe`" samples\point.kml samples\point_test.gpx --do-not-fetch-elevation" $root
Assert-FileContains (Join-Path $root "samples\point_test.gpx") @(
    "<wpt lat=`"41.8902`" lon=`"12.4924`"",
    "<ele>21</ele>",
    "<time>2026-05-16T17:00:00Z</time>",
    "<name>Sample Point</name>"
)

Write-Host "[test] KMZ -> waypoint with elevation and time..."
$kmzZip = Join-Path $root "samples\point_test.zip"
$kmzPath = Join-Path $root "samples\point_test.kmz"
if (Test-Path -LiteralPath $kmzZip) { Remove-Item -LiteralPath $kmzZip -Force }
if (Test-Path -LiteralPath $kmzPath) { Remove-Item -LiteralPath $kmzPath -Force }
Compress-Archive -LiteralPath (Join-Path $root "samples\point.kml") -DestinationPath $kmzZip -Force
Move-Item -LiteralPath $kmzZip -Destination $kmzPath -Force
Invoke-Cmd "`"$exe`" samples\point_test.kmz samples\point_kmz_test.gpx --do-not-fetch-elevation" $root
Assert-FileContains (Join-Path $root "samples\point_kmz_test.gpx") @(
    "<wpt lat=`"41.8902`" lon=`"12.4924`"",
    "<ele>21</ele>",
    "<time>2026-05-16T17:00:00Z</time>",
    "<name>Sample Point</name>"
)

Write-Host "[test] LineString -> track segment with elevation..."
Invoke-Cmd "`"$exe`" samples\line.kml samples\line_test.gpx --do-not-fetch-elevation" $root
Assert-FileContains (Join-Path $root "samples\line_test.gpx") @(
    "<trk>",
    "<trkseg>",
    "<trkpt lat=`"41.8902`" lon=`"12.4924`"",
    "<ele>21</ele>"
)

Write-Host "[test] gx:Track -> timed track with derived speed..."
Invoke-Cmd "`"$exe`" samples\gx_track.kml samples\gx_track_test.gpx --do-not-fetch-elevation" $root
Assert-FileContains (Join-Path $root "samples\gx_track_test.gpx") @(
    "<trk>",
    "<time>2026-05-16T17:00:00Z</time>",
    "<time>2026-05-16T17:01:00Z</time>",
    "<extensions>",
    "<speed>"
)

Write-Host "[test] Malformed coordinate fails..."
Invoke-CmdExpectFailure "`"$exe`" samples\bad_coordinates.kml samples\bad_coordinates_test.gpx" $root

Write-Host "[test] --force warns before overwriting KML elevations..."
$forceOutput = ""
Push-Location $root
try {
    $forceOutput = cmd /c "`"$exe`" samples\point.kml samples\point_force_test.gpx --force 2>&1" | Out-String
}
finally {
    Pop-Location
}
if ($forceOutput -notlike "*Force enabled: overwriting KML elevations when fetched elevation is available*") {
    throw "Expected --force output to mention overwriting KML elevations. Output was: $forceOutput"
}

$realSample = Join-Path $root "samples\Pianavia-S.Marta (anello).kml"
if (Test-Path -LiteralPath $realSample) {
    Write-Host "[test] Real sample conversion..."
    Invoke-Cmd "`"$exe`" `"samples\Pianavia-S.Marta (anello).kml`" `"samples\Pianavia-S.Marta (anello).gpx`" --do-not-fetch-elevation" $root
    Assert-FileContains (Join-Path $root "samples\Pianavia-S.Marta (anello).gpx") @("<gpx", "<trk")
}
else {
    Write-Host "[test] Real sample not present; skipping Pianavia-S.Marta (anello).kml"
}

Write-Host "[test] All checks passed."
