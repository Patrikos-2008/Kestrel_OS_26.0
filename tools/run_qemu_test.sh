#!/usr/bin/env bash
ISO="$1"
TIMEOUT=20
QEMU_BIN=qemu-system-x86_64
PORT_LOG=/tmp/kestrel_serial.log
rm -f $PORT_LOG
$QEMU_BIN -cdrom "$ISO" -m 512 -serial file:$PORT_LOG -no-reboot -display none &
QEMU_PID=$!
SECS=0
echo "Waiting for KSTL:BOOT_OK..."
while [ $SECS -lt $TIMEOUT ]; do
  if grep -q "KSTL:BOOT_OK" $PORT_LOG 2>/dev/null; then
    echo "BOOT_OK found"
    break
  fi
  sleep 1
  SECS=$((SECS+1))
done
if [ $SECS -ge $TIMEOUT ]; then
  echo "TIMEOUT waiting for BOOT_OK"
  kill $QEMU_PID 2>/dev/null || true
  exit 1
fi
# check framebuffer ready token
if grep -q "KSTL:FB_READY" $PORT_LOG 2>/dev/null; then
  echo "FB_READY OK"
else
  echo "FB_READY missing"
  kill $QEMU_PID 2>/dev/null || true
  exit 1
fi
kill $QEMU_PID 2>/dev/null || true
exit 0
