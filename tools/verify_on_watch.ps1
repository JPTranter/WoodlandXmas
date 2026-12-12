# Read a file back off the watch over MTP and hash it, so "pushed" can be proven instead of assumed.
#
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/verify_on_watch.ps1 -Prg release\WoodlandXmas.prg
#
# Size alone is not proof: this repo has shipped two builds of the same length whose bytes differ, and the
# device copy replaces asynchronously, so a size read straight after CopyHere reports the OLD file. This reads
# the installed file back into a temp folder and compares SHA256 with the local artefact.

param(
    [Parameter(Mandatory = $true)][string]$Prg,
    [string]$Dest = 'Internal Storage\GARMIN\APPS',
    [string]$Device = 'Venu'
)

$ErrorActionPreference = 'Stop'
$leaf = Split-Path $Prg -Leaf
if (-not (Test-Path -LiteralPath $Prg)) { Write-Error "not found: $Prg"; exit 1 }
$local = (Get-FileHash -LiteralPath $Prg -Algorithm SHA256).Hash
Write-Output ("local:  {0}  {1} bytes  sha256 {2}" -f $leaf, (Get-Item $Prg).Length, $local.Substring(0, 16))

$sh = New-Object -ComObject Shell.Application
$dev = $sh.NameSpace(17).Items() | Where-Object { $_.Name -like "$Device*" } | Select-Object -First 1
if (-not $dev) { Write-Output "device '$Device' not found under This PC"; exit 2 }

$node = $dev.GetFolder
# the device root holds its volume, then GARMIN: "Internal Storage\GARMIN\APPS" unless the caller says otherwise
if (-not ($node.Items() | Where-Object { $_.Name -eq ($Dest.Split('\')[0]) })) {
    $vol = $node.Items() | Where-Object { $_.Name -match 'Internal' } | Select-Object -First 1
    if ($vol) { $node = $vol.GetFolder }
}
foreach ($part in $Dest.Split('\')) {
    $next = $node.Items() | Where-Object { $_.Name -eq $part } | Select-Object -First 1
    if (-not $next) { Write-Output "no $part on the device"; exit 3 }
    $node = $next.GetFolder
}

$item = $node.ParseName($leaf)
if (-not $item) { Write-Output "$leaf is not on the device"; exit 4 }

$vdir = Join-Path $env:TEMP 'ciq_verify_readout'
New-Item -ItemType Directory -Force -Path $vdir | Out-Null
$temp = Join-Path $vdir $leaf
Remove-Item -LiteralPath $temp -Force -ErrorAction SilentlyContinue
$sh.NameSpace($vdir).CopyHere($item, 16)
for ($i = 0; $i -lt 120; $i++) {
    if ((Test-Path -LiteralPath $temp) -and (Get-Item $temp).Length -gt 0) { break }
    Start-Sleep -Seconds 1
}
if (-not (Test-Path -LiteralPath $temp)) { Write-Output 'could not read the file back'; exit 5 }

$onWatch = (Get-FileHash -LiteralPath $temp -Algorithm SHA256).Hash
Write-Output ("watch: {0}  {1} bytes  sha256 {2}" -f $leaf, (Get-Item $temp).Length, $onWatch.Substring(0, 16))
if ($onWatch -eq $local) { Write-Output 'VERIFIED: the copy on the watch is identical'; exit 0 }
Write-Output 'MISMATCH: the watch holds different bytes'
exit 6
