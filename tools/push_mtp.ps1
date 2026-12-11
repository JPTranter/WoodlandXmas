# Copy a .prg onto a Garmin watch that enumerates as an MTP/WPD device rather than a drive.
#
# The Venu Sq 2 shows up in Explorer as "Venu Sq 2" with no drive letter, so a plain file copy cannot reach
# it and `push_to_watch.py --check` correctly reports "no watch mounted". This drives the same shell namespace
# Explorer uses.
#
#   powershell -NoProfile -File tools/push_mtp.ps1 -Prg release\WoodlandXmas.prg
#
# Exit 0 only when the file is listed in GARMIN\APPS afterwards.

param(
    [Parameter(Mandatory = $true)][string]$Prg,
    [string]$Device = "Venu*"
)

$ErrorActionPreference = "Stop"

if (-not (Test-Path $Prg)) { Write-Error "no such file: $Prg"; exit 1 }
$Prg = (Resolve-Path $Prg).Path
$file = Get-Item $Prg

$shell = New-Object -ComObject Shell.Application
$dev = $shell.NameSpace(17).Items() | Where-Object { $_.Name -like $Device }
if (-not $dev) {
    Write-Error "no MTP device matching '$Device' - is the watch connected and unlocked?"
    exit 1
}
Write-Host ("device : " + $dev.Name)

$store = ($dev.GetFolder.Items() | Where-Object { $_.Name -like "Internal*" })
if (-not $store) { Write-Error "no Internal Storage on the device"; exit 1 }

$garmin = ($store.GetFolder.Items() | Where-Object { $_.Name -eq "GARMIN" })
if (-not $garmin) { Write-Error "no GARMIN folder on Internal Storage"; exit 1 }

$apps = ($garmin.GetFolder.Items() | Where-Object { $_.Name -eq "APPS" })
if (-not $apps) { Write-Error "no GARMIN\APPS folder - the device does not accept apps this way"; exit 1 }

$appsFolder = $apps.GetFolder
Write-Host ("target : " + $dev.Name + "\Internal Storage\GARMIN\APPS")

$before = @($appsFolder.Items() | ForEach-Object { $_.Name })
Write-Host ("before : " + (($before -join ", ") -replace "^$", "(empty)"))

# CopyHere is asynchronous for MTP: it returns before the transfer finishes, so poll for the name.
$appsFolder.CopyHere($file.FullName, 0x14)   # 0x4 no progress UI, 0x10 yes to all

$name = $file.Name
$ok = $false
for ($i = 0; $i -lt 60; $i++) {
    Start-Sleep -Milliseconds 500
    $now = @($appsFolder.Items() | ForEach-Object { $_.Name })
    if ($now -contains $name) { $ok = $true; break }
}

$after = @($appsFolder.Items() | ForEach-Object { $_.Name })
Write-Host ("after  : " + (($after -join ", ") -replace "^$", "(empty)"))

if (-not $ok) { Write-Error "$name did not appear in GARMIN\APPS"; exit 1 }
Write-Host ("copied : $name (" + [math]::Round($file.Length / 1KB) + " KB)")
exit 0
