#!/usr/bin/env bash
set -euo pipefail

OUT_DIR="${1:-./build}"
EDITION="${2:-pro}"

# absolutní cesta k OUT_DIR, aby TMP_OUT byl vždy platný i po pushd
OUT_DIR_ABS="$(mkdir -p "$OUT_DIR" && cd "$OUT_DIR" && pwd)"

TMPDIR="$(mktemp -d /tmp/kestrel_init_${EDITION}.XXXXXX)"
# vytvoří dočasný soubor přímo v OUT_DIR (absolutní cesta)
TMP_OUT="$(mktemp -p "$OUT_DIR_ABS" "initramfs-${EDITION}.cpio.gz.XXXXXX")"

# ensure required tools
command -v cpio >/dev/null 2>&1 || { echo "cpio not found"; exit 1; }
command -v gzip >/dev/null 2>&1 || { echo "gzip not found"; exit 1; }

cleanup() {
  rm -rf "$TMPDIR"
  # pokud TMP_OUT stále existuje a není finální soubor, smažeme ho
  if [ -n "${TMP_OUT:-}" ] && [ -f "$TMP_OUT" ]; then
    rm -f "$TMP_OUT"
  fi
}
trap cleanup EXIT

mkdir -p "$TMPDIR"/{bin,dev,etc,proc,sys}
cat > "$TMPDIR/init" <<'INIT'
#!/bin/sh
echo "Kestrel init (test) running"
exec /bin/sh
INIT
chmod +x "$TMPDIR/init"

pushd "$TMPDIR" >/dev/null
# zapisujeme do TMP_OUT (absolutní cesta), takže funguje i po pushd
find . | cpio -o -H newc | gzip > "$TMP_OUT"
popd >/dev/null

# atomicky přesuneme do finálního jména
mv -f "$TMP_OUT" "$OUT_DIR_ABS/initramfs-${EDITION}.cpio.gz"
# zabráníme cleanupu smazat finální soubor
TMP_OUT=""

echo "Initramfs vytvořen: $OUT_DIR_ABS/initramfs-${EDITION}.cpio.gz"
