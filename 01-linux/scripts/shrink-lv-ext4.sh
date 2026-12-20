#!/usr/bin/env bash
# Safely shrink an ext4 filesystem on an LV (back up first!).
# Order: unmount -> fsck -> resize2fs -> lvreduce
# Usage: sudo ./shrink-lv-ext4.sh /dev/v_group/first 15G /mnt/data
set -euo pipefail

if [[ $# -ne 3 ]]; then
  echo "Usage: $0 <lv-path> <new-size, e.g. 15G> <mountpoint>" >&2
  exit 1
fi

LV="$1"; SIZE="$2"; MNT="$3"

umount "$MNT"
e2fsck -f "$LV"
resize2fs "$LV" "$SIZE"
lvreduce -L "$SIZE" "$LV"
mount "$MNT"
df -h "$MNT"
