# Install an OpenWrt package on the F50 when the device has no working mobile data: the PC downloads the
# feed's signed index and the package, pushes both over adb, and apk verifies the package against the index.
# Dependencies that are not installed yet are not fetched; name them too.
# Usage: apk-offline.ps1 PACKAGE... [-Feed packages|base|luci|routing|telephony]
param([Parameter(Mandatory, ValueFromRemainingArguments)][string[]]$Packages, [string]$Feed = 'packages')
. "$PSScriptRoot\lib.ps1"
Assert-OpenWrt

$u = "https://downloads.openwrt.org/releases/$OwrtRelease/packages/$OwrtArch/$Feed"
$w = Join-Path ([IO.Path]::GetTempPath()) ("apk-offline-" + [guid]::NewGuid())
New-Item -ItemType Directory $w | Out-Null
try {
  $ProgressPreference = 'SilentlyContinue'
  Say "index: $u/packages.adb"
  Invoke-WebRequest -UseBasicParsing "$u/packages.adb" -OutFile (Join-Path $w 'packages.adb')
  $listing = (Invoke-WebRequest -UseBasicParsing "$u/").Content
  foreach ($p in $Packages) {
    $m = [regex]::Matches($listing, '"(' + [regex]::Escape($p) + '-[0-9][^"/]*\.apk)"') | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique | Select-Object -First 1
    if (-not $m) { Die "$p not found in the $Feed feed" }
    Say "package: $m"
    Invoke-WebRequest -UseBasicParsing "$u/$m" -OutFile (Join-Path $w $m)
  }
  Invoke-Dev 'rm -rf /tmp/apk-offline && mkdir -p /tmp/apk-offline'
  Get-ChildItem $w | ForEach-Object { & adb push $_.FullName /tmp/apk-offline/ | Out-Null }
  Invoke-Dev ("apk add --repositories-file /dev/null --repository /tmp/apk-offline/packages.adb " + ($Packages -join ' '))
  Invoke-Dev 'rm -rf /tmp/apk-offline'
  Say "installed: $($Packages -join ' ')"
} finally { Remove-Item -Recurse -Force $w }
