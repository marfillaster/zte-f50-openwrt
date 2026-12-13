#!/bin/zsh
# Read-only backup in download mode: every slot-a and unslotted partition (no userdata, cache,
# blackbox), then the slot-b copies. Two replugs. Writes nothing to the device.
# Usage: 02-backup.sh [--skip-slot-b]
set -euo pipefail
SCRIPT_NAME=backup
source "${0:A:h}/lib.sh"

SLOT_B=(trustos_b sml_b uboot_b logo_b nr_fixnv1_b nr_fixnv2_b nr_modem_b nr_deltanv_b nr_phy_b
        pm_sys_b ch_sys_b teecfg_b hypervsior_b boot_b vendor_boot_b init_boot_b dtb_b dtbo_b
        vbmeta_b vbmeta_system_b vbmeta_vendor_b vbmeta_system_ext_b vbmeta_product_b vbmeta_odm_b
        avbmeta_rs_b common_rs1_b common_rs2_b ise_b)

OUT=$BACKUP_ROOT/mac_$(date +%Y-%m-%d_%H-%M-%S)
mkdir -p "$OUT"
chmod 700 "$BACKUP_ROOT" "$OUT"
say "Backup to $OUT"

status working "reading slot a + unslotted partitions"
run_spd "$TOOLKIT/mac-f50" path "$OUT" r all_lite reset
xml=$(ls -t "$TOOLKIT"/mac-f50/partition_*.xml 2>/dev/null | head -1 || true)
[[ -n $xml ]] && mv "$xml" "$OUT/partition_list.xml"
[[ -f $TOOLKIT/mac-f50/pgpt.bin ]] && mv "$TOOLKIT/mac-f50/pgpt.bin" "$OUT/pgpt.bin"

if [[ ${1:-} != --skip-slot-b ]]; then
  say "Waiting 30 s for the F50 to finish rebooting before the slot-b pass"
  sleep 30
  mkdir -p "$OUT/slot_b"
  args=(); for p in $SLOT_B; do args+=(r $p); done
  status working "reading slot b partitions"
  run_spd "$TOOLKIT/mac-f50" path "$OUT/slot_b" $args reset
  rm -f "$TOOLKIT"/mac-f50/partition_*.xml "$TOOLKIT/mac-f50/pgpt.bin"
  ( cd "$OUT/slot_b" && shasum -a 256 *.bin > SHA256SUMS )
fi

( cd "$OUT" && shasum -a 256 *.bin partition_list.xml(N) > SHA256SUMS )

say "NV and per-device partitions (non-zero bytes; 0 means empty):"
python3 -I - "$OUT" <<'EOF'
import sys, os
d = sys.argv[1]
for p in ["prodnv", "nr_fixnv1_a", "nr_fixnv2_a", "nr_runtimenv1", "nr_runtimenv2", "nr_deltanv_a",
          "miscdata", "ztepersist", "ztecfg", "persist", "calinv"]:
    f = os.path.join(d, p + ".bin")
    if not os.path.exists(f):
        print(f"  {p:15s} MISSING"); continue
    b = open(f, "rb").read()
    print(f"  {p:15s} {len(b):>10d} bytes  nonzero={len(b) - b.count(0)}")
EOF
print "files: $(ls "$OUT"/*.bin | wc -l | tr -d ' ') + slot_b: $(ls "$OUT"/slot_b/*.bin 2>/dev/null | wc -l | tr -d ' ')   size: $(du -sh "$OUT" | cut -f1)"
say "Copy $OUT somewhere safe outside any repo. It contains the IMEI."
status done "backup in $OUT"
