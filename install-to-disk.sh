#!/usr/bin/env bash
set -euo pipefail

# Usage:
#   ./install-to-disk.sh /dev/sdX1 Edition /path/to/build_dir
# Examples:
#   ./install-to-disk.sh /dev/sda1 Pro /tmp/build
#   ./install-to-disk.sh /dev/sdb1 Light /tmp/build
#
# Supported editions (case-insensitive): Pro, Home, Light, Premium, Education, Chinese, N
# BUILD_DIR must contain kestrel.bin.elf and optionally initramfs-<edition>.cpio.gz

TARGET_PART="$1"
EDITION_RAW="$2"
BUILD_DIR="${3:-.}"

# Normalize edition name (lowercase token and pretty title)
EDITION_LOWER="$(tr '[:upper:]' '[:lower:]' <<<"$EDITION_RAW")"
case "$EDITION_LOWER" in
  pro) EDITION_TITLE="Pro"; ED_TOKEN="pro" ;;
  home) EDITION_TITLE="Home"; ED_TOKEN="home" ;;
  light) EDITION_TITLE="Light (32-bit only)"; ED_TOKEN="light" ;;
  premium) EDITION_TITLE="Premium (64-bit only)"; ED_TOKEN="premium" ;;
  education) EDITION_TITLE="Education (32/64-bit)"; ED_TOKEN="education" ;;
  chinese) EDITION_TITLE="Chinese (32/64-bit)"; ED_TOKEN="chinese" ;;
  n) EDITION_TITLE="N (32/64-bit)"; ED_TOKEN="n" ;;
  *)
    # fallback
    EDITION_TITLE="$(tr '[:lower:]' '[:upper:]' <<<"${EDITION_LOWER:0:1}")${EDITION_LOWER:1}"
    ED_TOKEN="$(echo "$EDITION_TITLE" | tr '[:upper:]' '[:lower:]' | sed 's/[^a-z0-9]/-/g')"
    ;;
esac

MOUNT="/mnt/kestrel_target"
BOOTDIR="${MOUNT}/boot"
GRUBDIR="${BOOTDIR}/grub"
KERNEL_SRC="${BUILD_DIR}/kestrel.bin.elf"
KERNEL_DST="${BOOTDIR}/kestrel.bin"
INITRAMFS_SRC="${BUILD_DIR}/initramfs-${ED_TOKEN}.cpio.gz"
INITRAMFS_DST="${BOOTDIR}/initramfs-${ED_TOKEN}.cpio.gz"
INSTALLED_CFG="${GRUBDIR}/installed.cfg"
BACKUP_SUFFIX=".bak.$(date +%Y%m%d%H%M%S)"

# Helpers
err() { echo "ERROR: $*" >&2; }
info() { echo "INFO: $*"; }

# Basic checks
if [ "$(id -u)" -ne 0 ]; then
  err "Run as root."
  exit 2
fi

if [ ! -b "$TARGET_PART" ]; then
  err "Target partition $TARGET_PART not found or not a block device."
  exit 3
fi

if [ ! -f "$KERNEL_SRC" ]; then
  err "Kernel not found at $KERNEL_SRC"
  exit 4
fi

# Mount target
mkdir -p "$MOUNT"
mount "$TARGET_PART" "$MOUNT"

# Ensure directories
mkdir -p "$GRUBDIR"

# Copy kernel and verify
cp -f "$KERNEL_SRC" "$KERNEL_DST"
sync

LOCAL_SUM=$(sha256sum "$KERNEL_SRC" | awk '{print $1}')
DST_SUM=$(sha256sum "$KERNEL_DST" | awk '{print $1}')
if [ "$LOCAL_SUM" != "$DST_SUM" ]; then
  err "SHA mismatch after copy: $LOCAL_SUM != $DST_SUM"
  umount "$MOUNT"
  exit 5
fi

# Copy initramfs if present
if [ -f "$INITRAMFS_SRC" ]; then
  cp -f "$INITRAMFS_SRC" "$INITRAMFS_DST"
  info "Copied initramfs for edition '$EDITION_TITLE'."
else
  info "No initramfs for edition '$EDITION_TITLE' at $INITRAMFS_SRC (continuing without it)."
fi

# Backup existing installed.cfg
if [ -f "$INSTALLED_CFG" ]; then
  cp -a "$INSTALLED_CFG" "${INSTALLED_CFG}${BACKUP_SUFFIX}"
  info "Backed up existing installed.cfg to ${INSTALLED_CFG}${BACKUP_SUFFIX}"
fi

# --- Automatic root UUID detection ---
# Strategy:
# 1) Try to find a partition on the same physical disk with mountpoint '/'
# 2) If not found, choose the largest partition on the same disk that is not the boot partition
# 3) If still not found, use UUID of TARGET_PART
# 4) If no UUID available, leave ROOT_UUID empty (no linux root= line will be added)

ROOT_UUID=""
ROOT_PART=""

# get parent disk of TARGET_PART (works for /dev/sdXn and /dev/nvme0n1p1)
if parent_disk="$(lsblk -no pkname "$TARGET_PART" 2>/dev/null)"; then
  if [ -n "$parent_disk" ]; then
    DISK_DEV="/dev/${parent_disk}"
  else
    # fallback: try to strip partition number (nvme or sd)
    DISK_DEV="$(echo "$TARGET_PART" | sed -E 's/p?[0-9]+$//')"
  fi
else
  DISK_DEV="$(echo "$TARGET_PART" | sed -E 's/p?[0-9]+$//')"
fi

# 1) partition with mountpoint '/'
root_candidate="$(lsblk -nr -o NAME,MOUNTPOINT "$DISK_DEV" | awk '$2=="/" {print $1; exit}')"
if [ -n "$root_candidate" ]; then
  ROOT_PART="/dev/${root_candidate}"
fi

# 2) if not found, pick largest partition on disk excluding TARGET_PART
if [ -z "$ROOT_PART" ]; then
  # list partitions with size, exclude TARGET_PART
  root_candidate="$(lsblk -nr -o NAME,SIZE "$DISK_DEV" | awk -v tp="$(basename "$TARGET_PART")" '$1!=tp {print $1 " " $2}' | sort -k2 -h | tail -n1 | awk '{print $1}')"
  if [ -n "$root_candidate" ]; then
    ROOT_PART="/dev/${root_candidate}"
  fi
fi

# 3) fallback to TARGET_PART
if [ -z "$ROOT_PART" ]; then
  ROOT_PART="$TARGET_PART"
fi

# get UUID
if command -v blkid >/dev/null 2>&1; then
  ROOT_UUID="$(blkid -s UUID -o value "$ROOT_PART" 2>/dev/null || true)"
else
  # fallback to lsblk
  ROOT_UUID="$(lsblk -no UUID "$ROOT_PART" 2>/dev/null || true)"
fi

if [ -n "$ROOT_UUID" ]; then
  info "Detected root partition: $ROOT_PART (UUID=$ROOT_UUID)"
else
  info "Could not detect UUID for root partition ($ROOT_PART). No root= will be added."
fi
# --- end root detection ---

# Create installed.cfg header
cat > "$INSTALLED_CFG" <<EOF
set default=0
set timeout=5
EOF

# Helper to append linux line with root UUID if available
append_linux_root_line() {
  local extra_params="${1:-}"
  if [ -n "$ROOT_UUID" ]; then
    echo "    linux /boot/kestrel.bin root=UUID=${ROOT_UUID} rw ${extra_params}" >> "$INSTALLED_CFG"
  else
    if [ -n "$extra_params" ]; then
      echo "    linux /boot/kestrel.bin ${extra_params}" >> "$INSTALLED_CFG"
    fi
  fi
}

# Write edition-specific menuentry (titles include architecture note)
case "${EDITION_LOWER}" in
  pro)
    cat >> "$INSTALLED_CFG" <<'CFG'
menuentry "Kestrel OS 26.0 — Pro (32/64-bit)" {
    insmod gfxterm
    set gfxpayload=keep
    multiboot2 /boot/kestrel.bin
    module2 /boot/initramfs-pro.cpio.gz
CFG
    append_linux_root_line "kestrel.edition=pro"
    cat >> "$INSTALLED_CFG" <<'CFG'
    boot
}
CFG
    ;;
  home)
    cat >> "$INSTALLED_CFG" <<'CFG'
menuentry "Kestrel OS 26.0 — Home (32/64-bit)" {
    multiboot2 /boot/kestrel.bin
    module2 /boot/initramfs-home.cpio.gz
CFG
    append_linux_root_line ""
    cat >> "$INSTALLED_CFG" <<'CFG'
    boot
}
CFG
    ;;
  light)
    cat >> "$INSTALLED_CFG" <<'CFG'
menuentry "Kestrel OS 26.0 — Light (32-bit only)" {
    multiboot2 /boot/kestrel.bin
    module2 /boot/initramfs-light.cpio.gz
    # Light is optimized for older/32-bit hardware
CFG
    append_linux_root_line ""
    cat >> "$INSTALLED_CFG" <<'CFG'
    boot
}
CFG
    ;;
  premium)
    cat >> "$INSTALLED_CFG" <<'CFG'
menuentry "Kestrel OS 26.0 — Premium (64-bit only)" {
    insmod gfxterm
    set gfxpayload=keep
    multiboot2 /boot/kestrel.bin
    module2 /boot/initramfs-premium.cpio.gz
CFG
    append_linux_root_line "kestrel.edition=premium"
    cat >> "$INSTALLED_CFG" <<'CFG'
    boot
}
CFG
    ;;
  education)
    cat >> "$INSTALLED_CFG" <<'CFG'
menuentry "Kestrel OS 26.0 — Education (32/64-bit)" {
    multiboot2 /boot/kestrel.bin
    module2 /boot/initramfs-education.cpio.gz
CFG
    append_linux_root_line ""
    cat >> "$INSTALLED_CFG" <<'CFG'
    boot
}
CFG
    ;;
  chinese)
    cat >> "$INSTALLED_CFG" <<'CFG'
menuentry "Kestrel OS 26.0 — Chinese (32/64-bit)" {
    set lang=zh_CN
    multiboot2 /boot/kestrel.bin
    module2 /boot/initramfs-chinese.cpio.gz
CFG
    append_linux_root_line ""
    cat >> "$INSTALLED_CFG" <<'CFG'
    boot
}
CFG
    ;;
  n)
    cat >> "$INSTALLED_CFG" <<'CFG'
menuentry "Kestrel OS 26.0 — N (32/64-bit)" {
    multiboot2 /boot/kestrel.bin
    module2 /boot/initramfs-n.cpio.gz
CFG
    append_linux_root_line ""
    cat >> "$INSTALLED_CFG" <<'CFG'
    boot
}
CFG
    ;;
  *)
    # Generic fallback
    if [ -f "$INITRAMFS_DST" ]; then
      cat >> "$INSTALLED_CFG" <<CFG
menuentry "Kestrel OS 26.0 — ${EDITION_TITLE}" {
    multiboot2 /boot/kestrel.bin
    module2 /boot/initramfs-${ED_TOKEN}.cpio.gz
CFG
      append_linux_root_line ""
      cat >> "$INSTALLED_CFG" <<CFG
    boot
}
CFG
    else
      cat >> "$INSTALLED_CFG" <<CFG
menuentry "Kestrel OS 26.0 — ${EDITION_TITLE}" {
    multiboot2 /boot/kestrel.bin
CFG
      append_linux_root_line ""
      cat >> "$INSTALLED_CFG" <<CFG
    boot
}
CFG
    fi
    ;;
esac

# Finalize
sync
umount "$MOUNT"
info "Installation finished. installed.cfg written for edition '$EDITION_TITLE' on $TARGET_PART."
if [ -n "$ROOT_UUID" ]; then
  info "linux entries include root=UUID=${ROOT_UUID}"
else
  info "No root UUID available; linux entries do not include root= parameter."
fi
