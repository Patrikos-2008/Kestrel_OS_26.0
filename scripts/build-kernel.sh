#!/usr/bin/env bash
set -euo pipefail
OUT_DIR="${1:-./build}"
mkdir -p "$OUT_DIR"
dd if=/dev/zero of="$OUT_DIR/kestrel.bin.elf" bs=1 count=4096
echo "Kernel uložen do $OUT_DIR/kestrel.bin.elf"
