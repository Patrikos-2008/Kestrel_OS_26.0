#!/usr/bin/env bash
set -euo pipefail

# 1. shell
[ -x /bin/sh ] || { echo "no shell"; exit 1; }

# 2. disk I/O
echo ok > /tmp/ci-test
grep -q ok /tmp/ci-test || { echo "io fail"; exit 1; }

# 3. moduly (upravit názvy podle tvého kernelu)
if ! grep -E "virtio_blk" /proc/modules >/dev/null 2>&1; then
  echo "virtio_blk missing"
  exit 1
fi
if ! grep -E "virtio_net" /proc/modules >/dev/null 2>&1; then
  echo "virtio_net missing"
  exit 1
fi

# 4. mount rootfs
mount | grep -E " / " >/dev/null || { echo "root not mounted"; exit 1; }

# 5. network
ip addr show | grep -E "inet " >/dev/null || { echo "no ip"; exit 1; }
ping -c 3 8.8.8.8 >/dev/null 2>&1 || { echo "ping fail"; exit 1; }

echo "phase2 PASS"
exit 0
