#!/usr/bin/env bash
# Extend a logical volume and grow its filesystem in one step.
# Usage: sudo ./extend-lv.sh /dev/v_group/second +1G
set -euo pipefail

if [[ $# -ne 2 ]]; then
  echo "Usage: $0 <lv-path> <size, e.g. +1G or 20G>" >&2
  exit 1
fi

LV="$1"
SIZE="$2"

[[ -b "$LV" ]] || { echo "Not a block device: $LV" >&2; exit 1; }

lvextend -L "$SIZE" --resizefs "$LV"
lsblk -f "$LV"
df -h
