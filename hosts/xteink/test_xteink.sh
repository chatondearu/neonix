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
  *get-security-info*) printf 'Secure Boot: %s\nFlash Encryption: Disabled\n' "\${FAKE_SB:-Disabled}" ;;
  *flash-id*) echo "Detected flash size: 16MB" ;;
esac
EOF
chmod +x "$tmp/bin/esptool"
head -c 1024 /dev/zero >"$tmp/fw.bin"

export PATH=$tmp/bin:$PATH XTEINK_BACKUP_DIR=$tmp/backups
export FW_X3X4=$tmp/fw.bin FW_X4PRO=$tmp/fw.bin FW_X4C=$tmp/fw.bin FW_VERSION=test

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

entry() { # entry <index> <32-byte entry prefix as printf escapes>
  printf '%b' "$2" | dd of="$backup" bs=1 seek=$((0x8000 + $1 * 32)) conv=notrunc status=none
}

refuses "no backup for device" flash x4
truncate -s 1M "$backup" && seal
refuses "is not 16777216 bytes" flash x4
truncate -s 16M "$backup" && seal
refuses "no ota_0 partition" flash x4
# otadata at 0xe000 size 0x2000, ota_0 at 0x10000 size 0x640000
entry 0 '\xaa\x50\x01\x00\x00\xe0\x00\x00\x00\x20\x00\x00'
entry 1 '\xaa\x50\x00\x10\x00\x00\x01\x00\x00\x00\x64\x00'
refuses "does not match its sha256" flash x4
seal
refuses "interactive terminal" flash x4
FAKE_SB=Enabled refuses "secure boot" flash x4
other=$tmp/backups/xteink-000000000000-20260101-000000.bin
cp "$backup" "$other" && cp "$backup.sha256" "$other.sha256"
refuses "not from device" restore x4 "$other"
refuses "usage" flash kindle
if grep -q write-flash "$tmp/calls"; then
  echo "FAIL: wrote without confirmation" && exit 1
fi

# With a terminal and the exact phrase, it writes the app and blanks otadata.
if command -v script >/dev/null; then
  echo "flash aabbccddeeff" | script -qec "bash '$script_under_test' flash x4" /dev/null >/dev/null
  grep -q "write-flash 0x10000 $tmp/fw.bin 0xe000 " "$tmp/calls" || { echo "FAIL: no write" && exit 1; }
else
  echo "skip: no 'script' command, confirmed path not tested"
fi

echo "OK"
