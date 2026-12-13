# Install the tools and download everything Phase 1 needs, so the F50 can be plugged in offline.
. "$PSScriptRoot\lib.ps1"

Say 'adb and scrcpy (winget)'
if (-not (Get-Command adb -ErrorAction SilentlyContinue)) { winget install --id Google.PlatformTools -e --accept-source-agreements --accept-package-agreements }
if (-not (Get-Command scrcpy -ErrorAction SilentlyContinue)) { winget install --id Genymobile.scrcpy -e --accept-source-agreements --accept-package-agreements }

Say "Release v1 (spd_dump.exe, drivers, B09 ROM, patched trustos, Magisk boot) into $Release"
New-Item -ItemType Directory -Force $Release | Out-Null
$zip = Join-Path $Release $ZipName
if (-not (Test-Path $zip)) {
  $ProgressPreference = 'SilentlyContinue'   # Invoke-WebRequest is slow with the progress bar on 5.1
  Invoke-WebRequest -UseBasicParsing $ZipUrl -OutFile $zip
}
Test-Sha $zip $ZipSha
if (-not (Test-Path (Join-Path $Release 'zte-f50-b09\super.bin'))) { Expand-Archive -Force $zip -DestinationPath $Release }
Test-Sha (Join-Path $Release 'bin\f50b09_t.bin') $TosPatchedSha
Test-Sha (Join-Path $Release 'bin\magiskf50b09.img') $MagiskBootSha

Say "Magisk app v$MagiskVer into $MagiskDir"
New-Item -ItemType Directory -Force $MagiskDir | Out-Null
$apk = Join-Path $MagiskDir "Magisk-v$MagiskVer.apk"
if (-not (Test-Path $apk)) {
  Invoke-WebRequest -UseBasicParsing "https://github.com/topjohnwu/Magisk/releases/download/v$MagiskVer/Magisk-v$MagiskVer.apk" -OutFile $apk
}

$drv = Join-Path $Release 'drivers\Win10\DriverSetup.exe'
Say 'SPD/Unisoc USB drivers (needed once, before the first download-mode connection)'
if ((Read-Host 'Run the toolkit''s driver installer now (administrator)? [y/N]') -eq 'y') {
  Start-Process -Verb RunAs -Wait $drv
}
Say 'Setup done. Open a new terminal if adb or scrcpy were just installed (PATH).'
