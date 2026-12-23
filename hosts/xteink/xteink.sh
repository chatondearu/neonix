#!/usr/bin/env bash
# Backup / flash / restore an Xteink e-reader with esptool. See README.md.
# FW_X3X4, FW_X4PRO and FW_VERSION are injected by flake.nix.
set -euo pipefail

# Inherited flash mode/freq/size would rewrite the image header on write.
unset ESPTOOL_FM ESPTOOL_FF ESPTOOL_FS

FLASH_SIZE=$((0x1000000)) # 16 MB
PORT=${XTEINK_PORT:-/dev/ttyACM0}
BACKUP_DIR=${XTEINK_BACKUP_DIR:-$HOME/.local/share/xteink/backups}
chip=""
mac=""

die() {
  echo "xteink: $*" >&2
  exit 1
}

usage() {
  die "usage: xteink info|backup|flash|restore <x3|x4|x4pro> [backup.bin for restore]"
}

# Every call leaves the chip in the bootloader unless a later --after wins.
esp() {
  esptool --chip "$chip" --port "$PORT" --baud 921600 --after no-reset "$@"
}

# Sets $mac and refuses devices we do not know how to recover.
probe() {
  local out
  out=$(esp read-mac) || die "cannot talk to $PORT (cable, permissions, USB-locked unit, wrong model?)"
  mac=$(sed -n 's/^MAC: *//p' <<<"$out" | head -n1 | tr -d ': ')
  [[ $mac =~ ^[0-9a-f]{12}$ ]] || die "could not read the MAC address"
  out=$(esp get-security-info) || die "could not read the security state"
  grep -qx "Secure Boot: Disabled" <<<"$out" || die "secure boot is not reported as disabled, not touching this unit"
  grep -qx "Flash Encryption: Disabled" <<<"$out" || die "flash encryption is not reported as disabled, not touching this unit"
  out=$(esp flash-id) || die "could not read the flash id"
  grep -qx "Detected flash size: 16MB" <<<"$out" || die "expected a 16MB flash, refusing"
}

le32() {
  local b
  read -r -a b <<<"$(od -An -tx1 -j "$2" -N4 "$1")"
  echo $((16#${b[3]}${b[2]}${b[1]}${b[0]}))
}

# partition <file> <table offset in file> <type hex> <subtype hex> -> "offset size"
partition() {
  local i at head
  for ((i = 0; i < 95; i++)); do
    at=$(($2 + i * 32))
    head=$(od -An -tx1 -j "$at" -N4 "$1" | tr -d ' ')
    [[ $head == aa50* ]] || return 1
    if [[ $head == "aa50$3$4" ]]; then
      echo "$(le32 "$1" $((at + 4))) $(le32 "$1" $((at + 8)))"
      return 0
    fi
  done
  return 1
}

# check_layout <file> <table offset in file> <firmware> <what is checked>
check_layout() {
  local app ota
  app=$(partition "$1" "$2" 00 10) || die "no ota_0 partition in $4"
  ota=$(partition "$1" "$2" 01 00) || die "no otadata partition in $4"
  [[ ${app% *} -eq $((0x10000)) && ${app#* } -ge $(stat -Lc %s "$3") ]] ||
    die "ota_0 is not at 0x10000 or too small in $4, unknown layout"
  [[ ${ota% *} -eq $((0xe000)) && ${ota#* } -eq $((0x2000)) ]] ||
    die "otadata is not at 0xe000 in $4, unknown layout"
}

# Size and checksum of a backup file.
check_backup() {
  [[ -f $1 ]] || die "no such backup: $1"
  [[ $(stat -Lc %s "$1") -eq $FLASH_SIZE ]] || die "backup $1 is not $FLASH_SIZE bytes"
  [[ -f $1.sha256 ]] || die "missing $1.sha256"
  [[ $(sha256sum <"$1") == "$(cat "$1.sha256")" ]] || die "backup $1 does not match its sha256"
}

confirm() {
  local answer
  [[ -t 0 ]] || die "confirmation needs an interactive terminal"
  read -r -p "Type '$1' to continue: " answer
  [[ $answer == "$1" ]] || die "not confirmed, nothing written (press Reset on the device)"
}

do_backup() {
  local file
  probe
  umask 077
  mkdir -p "$BACKUP_DIR"
  file=$BACKUP_DIR/xteink-$mac-$(date +%Y%m%d-%H%M%S).bin
  echo "Reading 16 MB, this can take a while..."
  esp read-flash 0 "$FLASH_SIZE" "$file.part"
  [[ $(stat -c %s "$file.part") -eq $FLASH_SIZE ]] || die "short read, backup discarded"
  esptool --chip "$chip" --port "$PORT" --baud 921600 verify-flash 0 "$file.part" ||
    die "verification against the device failed, do not trust $file.part"
  sha256sum <"$file.part" >"$file.sha256"
  mv "$file.part" "$file"
  echo "Backup: $file"
  echo "Copy it (and the .sha256) to a second disk before flashing."
  echo "It holds whatever runs now: it is stock only if you never flashed this unit."
}

do_flash() {
  local fw=$1 backup="" f tmp
  probe
  for f in "$BACKUP_DIR/xteink-$mac-"*.bin; do # glob sorts by timestamp
    [[ -f $f ]] && backup=$f
  done
  [[ -n $backup ]] || die "no backup for device $mac in $BACKUP_DIR, run the backup app first"
  check_backup "$backup"

  tmp=$(mktemp -d)
  # shellcheck disable=SC2064
  trap "rm -rf '$tmp'" EXIT

  # Both the backup and the table on the device right now must match what we
  # are about to write: the layout may have changed since the backup.
  check_layout "$backup" $((0x8000)) "$fw" "$backup"
  esp read-flash 0x8000 0xc00 "$tmp/table.bin" || die "could not read the partition table"
  check_layout "$tmp/table.bin" 0 "$fw" "the device partition table"

  echo "Device $mac, CrossPoint $FW_VERSION, backup $backup"
  echo "Writes the app at 0x10000 and erases otadata (0xe000) so that it boots."
  echo "Only continue if this unit is not USB-locked (README, Risks)."
  confirm "flash $mac"

  head -c 8192 /dev/zero | tr '\0' '\377' >"$tmp/otadata-blank.bin"
  esptool --chip "$chip" --port "$PORT" --baud 921600 \
    write-flash 0x10000 "$fw" 0xe000 "$tmp/otadata-blank.bin"
  echo "Written. Press Reset, then hold Power for a few seconds."
}

do_restore() {
  local file=$1
  check_backup "$file"
  probe
  [[ ${file##*/} == "xteink-$mac-"* ]] || die "this backup is not from device $mac"
  echo "Overwrites the whole flash of device $mac with $file"
  echo "A backup taken after a flash is not stock firmware, the newest one included: check its date."
  confirm "restore $mac"
  esptool --chip "$chip" --port "$PORT" --baud 921600 write-flash 0 "$file"
  echo "Restored. Press Reset, then hold Power for a few seconds."
}

cmd=${1:-}
model=${2:-}
case $model in
  x3 | x4) chip=esp32c3 fw=$FW_X3X4 ;;
  x4pro) chip=esp32s3 fw=$FW_X4PRO ;;
  x4c) die "X4 Classic: upstream documents no USB flash or recovery, refusing" ;;
  *) usage ;;
esac

case $cmd in
  info)
    probe
    echo "OK: $chip, MAC $mac, 16MB flash, no secure boot, no flash encryption"
    ;;
  backup) do_backup ;;
  flash) do_flash "$fw" ;;
  restore) do_restore "${3:-}" ;;
  *) usage ;;
esac
