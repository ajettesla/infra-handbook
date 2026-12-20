#!/usr/bin/env bash
# Move data off a physical volume and remove it from its volume group.
# Usage: sudo ./remove-pv-from-vg.sh <vg-name> <pv-device>
set -euo pipefail

if [[ $# -ne 2 ]]; then
  echo "Usage: $0 <vg-name> <pv-device>" >&2
  exit 1
fi

VG="$1"; PV="$2"

pvmove -v "$PV"
vgreduce "$VG" "$PV"
pvremove "$PV"
pvs; vgs; lvs
