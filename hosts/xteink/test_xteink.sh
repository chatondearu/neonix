#!/usr/bin/env bash
# Self-check of the write guards, with a fake esptool. No device involved.
# Usage: bash hosts/xteink/test_xteink.sh [path/to/xteink.sh]
set -euo pipefail

script_under_test=${1:-$(dirname "$0")/xteink.sh}
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/bin" "$tmp/backups"

cat >"$tmp/bin/esptool" <<EOF
#!$(command -v bash)
echo "\$*" >>"$tmp/calls"
case "\$*" in
  *read-mac*) echo "MAC:                aa:bb:cc:dd:ee:ff" ;;
  *get-security-info*) printf 'Secure Boot: %s\nFlash Encryption: %s\n' "\${FAKE_SB:-Disabled}" "\${FAKE_ENC:-Disabled}" ;;
  *flash-id*) echo "Detected flash size: \${FAKE_SIZE:-16MB}" ;;
  *"read-flash 0x8000 0xc00 "*) cp "$tmp/table.bin" "\${@: -1}" ;;
  *write-flash*) echo "env:\${ESPTOOL_FM:-}\${ESPTOOL_FF:-}\${ESPTOOL_FS:-}" >>"$tmp/calls" ;;
esac
EOF
chmod +x "$tmp/bin/esptool"
head -c 1024 /dev/zero >"$tmp/fw.bin"

export PATH=$tmp/bin:$PATH XTEINK_BACKUP_DIR=$tmp/backups
export FW_X3X4=$tmp/fw.bin FW_X4PRO=$tmp/fw.bin FW_VERSION=test

backup=$tmp/backups/xteink-aabbccddeeff-20260101-000000.bin

# refuses <expected message> [args...]
refuses() {
  local want=$1 out
  shift
  if out=$(bash "$script_under_test" "$@" </dev/null 2>&1); then
    echo "FAIL: '$*' succeeded" && exit 1
  fi
  grep -qF "$want" <<<"$out" || { echo "FAIL: wanted '$want', got: $out" && exit 1; }
}

seal() { sha256sum <"$backup" >"$backup.sha256"; }

le32() {
  local v=$1
  printf '\\x%02x\\x%02x\\x%02x\\x%02x' $((v & 255)) $((v >> 8 & 255)) $((v >> 16 & 255)) $((v >> 24 & 255))
}

# table <file> <offset in file> <otadata offset> <ota_0 offset> <ota_0 size>
table() {
  printf '%b' "\xaa\x50\x01\x00$(le32 "$3")$(le32 $((0x2000)))" |
    dd of="$1" bs=1 seek="$2" conv=notrunc status=none
  printf '%b' "\xaa\x50\x00\x10$(le32 "$4")$(le32 "$5")" |
    dd of="$1" bs=1 seek=$(($2 + 32)) conv=notrunc status=none
}

live() { table "$tmp/table.bin" 0 "$@"; }
good=($((0xe000)) $((0x10000)) $((0x640000)))
truncate -s 3K "$tmp/table.bin"
live "${good[@]}"

refuses "no backup for device" flash x4
truncate -s 1M "$backup" && seal
refuses "is not 16777216 bytes" flash x4
truncate -s 16M "$backup" && seal
refuses "no ota_0 partition in $backup" flash x4
table "$backup" $((0x8000)) "${good[@]}"
refuses "does not match its sha256" flash x4
seal
refuses "interactive terminal" flash x4

# The table read from the device is checked too, one defect at a time.
live $((0xe000)) $((0x20000)) $((0x640000))
refuses "ota_0 is not at 0x10000 or too small in the device" flash x4
live $((0xe000)) $((0x10000)) 256
refuses "ota_0 is not at 0x10000 or too small in the device" flash x4
live $((0xf000)) $((0x10000)) $((0x640000))
refuses "otadata is not at 0xe000 in the device" flash x4
live "${good[@]}"

FAKE_SB=Enabled refuses "secure boot" flash x4
FAKE_ENC=Enabled refuses "flash encryption" flash x4
FAKE_SIZE=4MB refuses "expected a 16MB flash" flash x4
other=$tmp/backups/xteink-000000000000-20260101-000000.bin
cp "$backup" "$other" && cp "$backup.sha256" "$other.sha256"
refuses "not from device" restore x4 "$other"
refuses "upstream documents no USB flash" flash x4c
refuses "usage" flash kindle

# With a terminal: a wrong phrase writes nothing, the exact one writes.
tty_flash() {
  echo "$1" | script -qec "bash '$script_under_test' flash x4" /dev/null
}
if command -v script >/dev/null; then
  if out=$(tty_flash "flash nope"); then
    echo "FAIL: wrong phrase accepted" && exit 1
  fi
  grep -q "not confirmed" <<<"$out" || { echo "FAIL: got: $out" && exit 1; }
fi
if grep -q write-flash "$tmp/calls"; then
  echo "FAIL: wrote without confirmation" && exit 1
fi
if command -v script >/dev/null; then
  ESPTOOL_FM=dio ESPTOOL_FF=80m ESPTOOL_FS=4MB tty_flash "flash aabbccddeeff" >/dev/null
  grep -q "write-flash 0x10000 $tmp/fw.bin 0xe000 " "$tmp/calls" || { echo "FAIL: no write" && exit 1; }
  grep -qx "env:" "$tmp/calls" || { echo "FAIL: ESPTOOL_F* leaked into the write" && exit 1; }
else
  echo "skip: no 'script' command, confirmation phrase not tested"
fi

echo "OK"
