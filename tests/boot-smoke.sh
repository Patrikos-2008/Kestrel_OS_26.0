#!/bin/bash
set -e
echo "Checking network interface..."
if ip link | grep -q -E "eth0|ens3|enp0s3|enx[0-9a-f:]+"; then
  echo "Network interface present"
  echo "phase2 PASS"
  exit 0
else
  echo "virtio_net missing"
  exit 1
fi
