# Push dev builds of Just Following Orders to itch.io with butler.
#
# Usage (PowerShell, from the folder holding the builds):
#   .\publish_itch.ps1 -Target "<itch-user>/<game-slug>" -Version "0.1.0-dev.3" [-BuildDir "F:\Dev\jfo - challenge"]
#
# BuildDir may hold either the zips (JFO-web.zip, JFO-windows.zip, JFO-linux.zip),
# split zip parts (*.zip.part00, *.zip.part01 ...), or already-extracted folders
# (JFO-web\, JFO-windows\, JFO-linux\). Each present build goes to its channel:
#   web -> html5   windows -> windows   linux -> linux
# butler only uploads the difference from the previous push on a channel.
param(
    [Parameter(Mandatory = $true)][string]$Target,
    [Parameter(Mandatory = $true)][string]$Version,
    [string]$BuildDir = (Get-Location).Path,
    [switch]$DryRun
)
$ErrorActionPreference = "Stop"
if (-not (Get-Command butler -ErrorAction SilentlyContinue)) {
    $candidate = Join-Path $env:USERPROFILE "butler\butler.exe"
    if (Test-Path $candidate) { Set-Alias butler $candidate } else { throw "butler not found on PATH or in $candidate" }
}

$channels = @{ "web" = "html5"; "windows" = "windows"; "linux" = "linux" }
foreach ($name in $channels.Keys) {
    $zip = Join-Path $BuildDir "JFO-$name.zip"
    $parts = Get-ChildItem -Path $BuildDir -Filter "JFO-$name.zip.part*" -ErrorAction SilentlyContinue | Sort-Object Name
    if (-not (Test-Path $zip) -and $parts) {
        # Rejoin split parts in order.
        $out = [System.IO.File]::Create($zip)
        foreach ($p in $parts) { $in = [System.IO.File]::OpenRead($p.FullName); $in.CopyTo($out); $in.Close() }
        $out.Close()
        Write-Host "Rejoined $($parts.Count) parts into $zip"
    }
    $src = Join-Path $BuildDir "JFO-$name"
    if (-not (Test-Path $src)) { $src = $zip }
    if (-not (Test-Path $src)) { Write-Host "skip $name (no build found)"; continue }
    $dest = "$Target`:$($channels[$name])"
    Write-Host "butler push $src $dest --userversion $Version"
    if (-not $DryRun) { butler push $src $dest --userversion $Version }
}
if (-not $DryRun) { butler status $Target }
