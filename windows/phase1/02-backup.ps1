# Read-only backup in download mode: every slot-a and unslotted partition (no userdata, cache,
# blackbox), then the slot-b copies. Two replugs. Writes nothing to the device.
# Usage: 02-backup.ps1 [-SkipSlotB]
param([switch]$SkipSlotB)
. "$PSScriptRoot\lib.ps1"

$SlotB = 'trustos_b sml_b uboot_b logo_b nr_fixnv1_b nr_fixnv2_b nr_modem_b nr_deltanv_b nr_phy_b pm_sys_b ch_sys_b teecfg_b hypervsior_b boot_b vendor_boot_b init_boot_b dtb_b dtbo_b vbmeta_b vbmeta_system_b vbmeta_vendor_b vbmeta_system_ext_b vbmeta_product_b vbmeta_odm_b avbmeta_rs_b common_rs1_b common_rs2_b ise_b' -split ' '

$out = Join-Path $BackupRoot ('win_' + (Get-Date -Format 'yyyy-MM-dd_HH-mm-ss'))
New-Item -ItemType Directory -Force $out | Out-Null
Say "Backup to $out"
Invoke-Spd @('path', $out, 'r', 'all_lite', 'reset') -Cwd $out
Get-ChildItem $out -Filter 'partition_*.xml' | Select-Object -First 1 | Rename-Item -NewName 'partition_list.xml' -ErrorAction SilentlyContinue

if (-not $SkipSlotB) {
  Say 'Waiting 30 s for the F50 to finish rebooting before the slot-b pass'
  Start-Sleep 30
  $outB = Join-Path $out 'slot_b'
  New-Item -ItemType Directory -Force $outB | Out-Null
  $a = @('path', $outB); foreach ($p in $SlotB) { $a += @('r', $p) }; $a += 'reset'
  Invoke-Spd $a -Cwd $outB
  Get-ChildItem $outB -Filter 'partition_*.xml' | Select-Object -First 1 | Rename-Item -NewName 'partition_list.xml' -ErrorAction SilentlyContinue
  Write-Sums $outB
}
Write-Sums $out

Say 'NV and per-device partitions (must hold data; calinv can be all zeros):'
$sha = [Security.Cryptography.SHA256]::Create()
foreach ($p in 'prodnv','nr_fixnv1_a','nr_fixnv2_a','nr_runtimenv1','nr_runtimenv2','nr_deltanv_a','miscdata','ztepersist','ztecfg','persist','calinv') {
  $f = Join-Path $out "$p.bin"
  if (-not (Test-Path $f)) { '  {0,-15} MISSING' -f $p; continue }
  $len = (Get-Item $f).Length
  $zero = [BitConverter]::ToString($sha.ComputeHash((New-Object byte[] $len)))
  $real = [BitConverter]::ToString($sha.ComputeHash([IO.File]::ReadAllBytes($f)))
  $state = if ($real -eq $zero) { 'ALL ZEROS' } else { 'has data' }
  '  {0,-15} {1,10} bytes  {2}' -f $p, $len, $state
}
Say "Copy $out somewhere safe outside any repository. It contains the IMEI."
