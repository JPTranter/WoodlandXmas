param([string]$Leaf = '', [switch]$List)
# Remove a file from a connected Garmin watch (MTP/WPD). Used to clear a duplicate app id, which
# otherwise shows two identically named faces in the watch's app list.
$ErrorActionPreference = 'Stop'
$shell = New-Object -ComObject Shell.Application
$pc = $shell.NameSpace(17)
$device = $pc.Items() | Where-Object { $_.Name -match 'Garmin|Venu|Forerunner|Fenix|epix' } | Select-Object -First 1
if (-not $device) { Write-Output 'no device'; exit 2 }
$dev = $device.GetFolder
$storage = $dev.Items() | Where-Object { $_.Name -match 'Internal Storage|Internal' } | Select-Object -First 1
$garmin = $storage.GetFolder.Items() | Where-Object { $_.Name -eq 'GARMIN' } | Select-Object -First 1
$apps = $garmin.GetFolder.Items() | Where-Object { $_.Name -eq 'APPS' } | Select-Object -First 1
$folder = $apps.GetFolder
$prgs = $folder.Items() | Where-Object { $_.Name -like '*.prg' }
if ($List) {
    foreach ($p in $prgs) {
        Write-Output ("  " + $p.Name + "  " + $p.ExtendedProperty('System.Size') + " bytes")
    }
    exit 0
}
if (-not $Leaf) { Write-Output 'pass -Leaf <name.prg> or -List'; exit 3 }
$item = $prgs | Where-Object { $_.Name -eq $Leaf } | Select-Object -First 1
if (-not $item) { Write-Output "not on device: $Leaf"; exit 4 }
$item.InvokeVerb('Delete')
Start-Sleep -Seconds 3
$still = $folder.Items() | Where-Object { $_.Name -eq $Leaf } | Select-Object -First 1
if ($still) { Write-Output "delete did not take: $Leaf"; exit 5 }
Write-Output "deleted $Leaf"
