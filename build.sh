#!/usr/bin/env bash
set -e

echo "Čistím staré soubory..."
rm -rf iso_root
rm -f "Kestrel OS 26.0.iso"

make clean
make


echo "Spouštím QEMU..."
qemu-system-x86_64 -cdrom "Kestrel OS 26.0.iso"
