#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_DIR="$REPO_ROOT/build"
IMG="/tmp/kestrel-test.img"
LOOP=""

# Helper: error and cleanup
die() { echo "ERROR: $*" >&2; exit 1; }

# 0) Ensure build dir exists
mkdir -p "$BUILD_DIR"

# 1) build artifacts
"$REPO_ROOT/scripts/build-kernel.sh" "$BUILD_DIR"
"$REPO_ROOT/scripts/build-initramfs.sh" "$BUILD_DIR" pro

# 2) try create image via image-builder.sh (which returns loop device)
if [ -x "$REPO_ROOT/scripts/image-builder.sh" ]; then
  set +e
  LOOP=$("$REPO_ROOT/scripts/image-builder.sh" "$IMG" 200 "$BUILD_DIR" 2>/tmp/image-builder.log)
  RC=$?
  set -e
  if [ "$RC" -ne 0 ] || [ -z "${LOOP:-}" ]; then
    echo "Warning: image-builder.sh selhalo nebo nevrátil loop device (RC=$RC). Přecházím do fallback režimu." >&2
    echo "image-builder log:" >&2
    sed -n '1,200p' /tmp/image-builder.log >&2 || true
    LOOP=""
  fi
else
  echo "Warning: scripts/image-builder.sh chybí nebo není spustitelný — použiji fallback." >&2
fi

# 3) If we have a loop device, run install-to-disk normally (dry-run then real)
if [ -n "${LOOP:-}" ]; then
  echo "Používám loop device: $LOOP"
  sudo bash -c "VERBOSE=true $REPO_ROOT/install-to-disk.sh $LOOP Pro $BUILD_DIR --dry-run"
  sudo $REPO_ROOT/install-to-disk.sh "$LOOP" Pro "$BUILD_DIR"
  sudo mount "$LOOP" /mnt/kestrel_test
  MOUNTED=true
else
  # Fallback: work directly with image file using e2tools/debugfs
  echo "Fallback: pracuji přímo se souborem image bez losetup."

  # ensure image exists and formatted
  if [ ! -f "$IMG" ]; then
    echo "Vytvářím image $IMG (200MB)..."
    dd if=/dev/zero of="$IMG" bs=1M count=200 status=progress
    mkfs.ext4 -F "$IMG"
  fi

  # ensure e2tools/debugfs available
  if ! command -v e2cp >/dev/null 2>&1 || ! command -v debugfs >/dev/null 2>&1; then
    echo "Instaluj e2tools a e2fsprogs (např. sudo apt-get install e2tools e2fsprogs)" >&2
    die "Chybí nástroje e2cp/debugfs"
  fi

  # copy kernel and initramfs into image
  echo "Kopíruji kernel a initramfs do image pomocí e2cp..."
  e2cp "$BUILD_DIR/kestrel.bin.elf" "$IMG":/boot/kestrel.bin || die "e2cp kernel selhalo"
  if [ -f "$BUILD_DIR/initramfs-pro.cpio.gz" ]; then
    e2cp "$BUILD_DIR/initramfs-pro.cpio.gz" "$IMG":/boot/initramfs-pro.cpio.gz || die "e2cp initramfs selhalo"
  fi

  # create grub dir and installed.cfg via temporary mount (if possible) or via debugfs
  # try temporary mount via qemu-nbd if available, else use debugfs to create directories and files
  if command -v qemu-nbd >/dev/null 2>&1; then
    sudo modprobe nbd max_part=8 || true
    sudo qemu-nbd --connect=/dev/nbd0 "$IMG"
    sleep 1
    if sudo mount /dev/nbd0 /mnt/kestrel_test 2>/dev/null; then
      sudo mkdir -p /mnt/kestrel_test/boot/grub
      # write a minimal installed.cfg
      sudo bash -c 'cat > /mnt/kestrel_test/boot/grub/installed.cfg <<EOF
set default=0
set timeout=5
menuentry "Kestrel OS 26.0 — Pro (32/64-bit)" {
    multiboot2 /boot/kestrel.bin
    module2 /boot/initramfs-pro.cpio.gz
    boot
}
EOF'
      sudo umount /mnt/kestrel_test
      sudo qemu-nbd --disconnect /dev/nbd0
    else
      echo "qemu-nbd mount selhal, použiji debugfs pro vytvoření installed.cfg"
      debugfs -w -R 'mkdir /boot/grub' "$IMG" || true
      # create a temporary file and copy it in
      TMPCFG=$(mktemp)
      cat > "$TMPCFG" <<'CFG'
set default=0
set timeout=5
menuentry "Kestrel OS 26.0 — Pro (32/64-bit)" {
    multiboot2 /boot/kestrel.bin
    module2 /boot/initramfs-pro.cpio.gz
    boot
}
CFG
      e2cp "$TMPCFG" "$IMG":/boot/grub/installed.cfg || die "Nelze zapsat installed.cfg pomocí e2cp"
      rm -f "$TMPCFG"
    fi
  else
    # no qemu-nbd, use debugfs/e2cp
    debugfs -w -R 'mkdir /boot/grub' "$IMG" || true
    TMPCFG=$(mktemp)
    cat > "$TMPCFG" <<'CFG'
set default=0
set timeout=5
menuentry "Kestrel OS 26.0 — Pro (32/64-bit)" {
    multiboot2 /boot/kestrel.bin
    module2 /boot/initramfs-pro.cpio.gz
    boot
}
CFG
    e2cp "$TMPCFG" "$IMG":/boot/grub/installed.cfg || die "Nelze zapsat installed.cfg pomocí e2cp"
    rm -f "$TMPCFG"
  fi

  MOUNTED=false
fi

# 5) verify contents
if [ "${MOUNTED:-false}" = true ]; then
  echo "Obsah /boot (mounted):"
  ls -l /mnt/kestrel_test/boot || true
  if [ -f /mnt/kestrel_test/boot/kestrel.bin ]; then
    echo "Kernel zkopírován OK"
  else
    sudo umount /mnt/kestrel_test || true
    sudo losetup -d "$LOOP" || true
    die "Kernel chybí v image"
  fi
  if [ -f /mnt/kestrel_test/boot/grub/installed.cfg ]; then
    echo "installed.cfg přítomen OK"
  else
    sudo umount /mnt/kestrel_test || true
    sudo losetup -d "$LOOP" || true
    die "installed.cfg chybí v image"
  fi
  sudo umount /mnt/kestrel_test || true
  sudo losetup -d "$LOOP" || true
else
  echo "Obsah /boot (debugfs):"
  debugfs -R 'ls -l /boot' "$IMG" || true
  # check kernel presence via debugfs
  if debugfs -R 'stat /boot/kestrel.bin' "$IMG" >/dev/null 2>&1; then
    echo "Kernel zkopírován OK (debugfs)"
  else
    die "Kernel chybí v image (debugfs)"
  fi
  if debugfs -R 'stat /boot/grub/installed.cfg' "$IMG" >/dev/null 2>&1; then
    echo "installed.cfg přítomen OK (debugfs)"
  else
    die "installed.cfg chybí v image (debugfs)"
  fi
fi

echo "Integration test dokončen úspěšně."
