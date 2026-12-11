# Push the built watch face to a Garmin watch that mounts as an MTP device (no drive letter).
#
#   powershell -ExecutionPolicy Bypass -File tools\push_to_watch.ps1
#   powershell -ExecutionPolicy Bypass -File tools\push_to_watch.ps1 -Check
#
# The Venu Sq 2 usually appears under "This PC" as a device with an "Internal Storage" volume,
# not as a lettered drive, so this path is the one that matters on Windows.

param([switch]$Check, [string]$Prg = 'release\WoodlandXmas.prg', [string]$Name = '')

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$prg = Join-Path $root $Prg
$leaf = if ($Name) { $Name } else { Split-Path $prg -Leaf }

if (-not (Test-Path $prg)) { Write-Output "missing build: $prg"; exit 3 }

$shell = New-Object -ComObject Shell.Application
$pc = $shell.NameSpace(17)

$device = $pc.Items() | Where-Object {
    $_.Name -match 'Garmin|Venu|Forerunner|Fenix|epix' -or
    ($_.IsFolder -and ($_.GetFolder).Title -match 'Garmin|Venu')
} | Select-Object -First 1

if (-not $device) {
    Write-Output "no Garmin device under This PC (MTP not mounted)"
    exit 2
}

Write-Output ("device: " + $device.Name)
if ($Check) { exit 0 }

$dev = $device.GetFolder
$storage = $dev.Items() | Where-Object { $_.Name -match 'Internal Storage|Internal' } | Select-Object -First 1
if (-not $storage) {
    Write-Output "device has no 'Internal Storage' volume visible"
    exit 4
}

$garmin = $storage.GetFolder.Items() | Where-Object { $_.Name -eq 'GARMIN' } | Select-Object -First 1
if (-not $garmin) { Write-Output "no GARMIN folder on the device"; exit 5 }

$apps = $garmin.GetFolder.Items() | Where-Object { $_.Name -eq 'APPS' } | Select-Object -First 1
if (-not $apps) {
    $garmin.GetFolder.NewFolder('APPS')
    $apps = $garmin.GetFolder.Items() | Where-Object { $_.Name -eq 'APPS' } | Select-Object -First 1
}

$target = $apps.GetFolder
# WPD's CopyHere names the destination after the SOURCE file, so a rename has to happen before the
# copy: stage a copy under the wanted leaf name in a temp dir and push that.
$staged = $prg
if ($leaf -ne (Split-Path $prg -Leaf)) {
    $staged = Join-Path $env:TEMP $leaf
    Copy-Item $prg $staged -Force
}
$target.CopyHere($staged, 0x14)   # 0x10 = yes to all, 0x04 = no progress dialog

# the device's file list lags the copy by a second or two, so poll rather than sleep once and fail
$installed = $null
for ($i = 0; $i -lt 12; $i++) {
    Start-Sleep -Seconds 1
    $installed = $target.Items() | Where-Object { $_.Name -eq $leaf } | Select-Object -First 1
    if ($installed) { break }
}

if ($installed) {
    # .Size is always 0 on WPD items; the real length is the extended property
    $size = $installed.ExtendedProperty('System.Size')
    $local = (Get-Item $prg).Length
    Write-Output ("installed: " + $installed.Name + "  " + $size + " bytes (local " + $local + ")")
    if ($size -ne $local) { Write-Output "SIZE MISMATCH - copy incomplete"; exit 7 }
    exit 0
}
Write-Output "copy did not appear on the device"
exit 6
