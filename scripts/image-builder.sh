#!/usr/bin/env bash
set -euo pipefail
IMG="${1:-/tmp/kestrel-test.img}"
SIZE_MB="${2:-200}"
OUT_DIR="${3:-./build}"
echo "Vytvářím image $IMG (${SIZE_MB}MB)..."
dd if=/dev/zero of="$IMG" bs=1M count="$SIZE_MB"
mkfs.ext4 -F "$IMG"
LOOP=$(sudo losetup --show -f "$IMG")
sudo mkdir -p /mnt/kestrel_test
sudo mount "$LOOP" /mnt/kestrel_test
sudo mkdir -p /mnt/kestrel_test/boot/grub
sudo umount /mnt/kestrel_test
echo "$LOOP"
