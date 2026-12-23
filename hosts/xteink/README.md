# xteink/: CrossPoint Reader on an Xteink e-reader

Flash [CrossPoint Reader](https://github.com/crosspoint-reader/crosspoint-reader)
**[2.1.0](https://github.com/crosspoint-reader/crosspoint-reader/releases/tag/2.1.0)**
(published 2026-12-15) from neo-nix: full backup, flash, restore.

> **Never run on a real device yet.** See [Not tested](#not-tested).

## Risks

- **USB-locked units.** Some units from third-party stores (e.g. AliExpress) ship
  locked; units bought on xteink.com do not
  ([upstream README](https://github.com/crosspoint-reader/crosspoint-reader#readme)).
  Upstream warns that flashing other firmware on a locked unit can **permanently
  brick it** or leave it stuck with no recovery. These scripts **cannot detect the
  lock**: check where the unit comes from first. For a locked unit, stop and read
  about the [unlock tool](https://crosspointreader.com/#unlock-tool).
- **Bricking.** A wrong image or a cut cable can leave the device unbootable.
  The backup is the way back, as long as USB flashing still works.
- **Wrong model.** X4 Pro and X4 Classic use the same chip, so `--chip` cannot
  tell them apart. Never pass `x4pro` for a Classic.

## Which device do I have?

Read the box, the order or the label. The argument of every command is the model.

| Argument | Device | Chip | Release asset |
|----------|--------|------|---------------|
| `x3` | Xteink X3 (528x792 screen, tilt page turn) | ESP32-C3 | `x3-x4` |
| `x4` | Xteink X4 (480x800 screen) | ESP32-C3 | `x3-x4` |
| `x4pro` | Xteink X4 Pro | ESP32-S3 | `x4pro` |

X3 and X4 share the procedure and the firmware. X4 Pro differs by chip and
asset, and its stock partition layout was not checked: `flash` refuses if
`ota_0` / `otadata` are not where it expects them.

**X4 Classic is refused** (`x4c`). The release has an `x4c` asset, but upstream
documents neither a `0x10000` USB flash for it nor its recovery: the
[debug tool](https://crosspointreader.com/debug) restore and repair do not list
it.

## Prerequisites

- USB-C **data** cable, device charged.
- Device access: `system/xteink.nix` adds a udev rule for `303a:1001` (seat user
  access, ignored by ModemManager). Apply once, then replug:

  ```bash
  sudo nixos-rebuild switch --flake .#neo-nix
  ```

- The port is `/dev/ttyACM0` by default (`sudo dmesg | tail` after plugging in).
  Override with `XTEINK_PORT=/dev/ttyACM1`.
- If the port does not appear, wake or reboot the device (press Reset, then hold
  Power for a few seconds) and try another cable or port.

## Procedure

From `hosts/xteink/`, replace `x4` with your model:

```bash
nix run .#info   -- x4   # 1. read-only: chip, MAC, secure boot, encryption, 16 MB
nix run .#backup -- x4   # 2. mandatory: full flash dump, verified against the device
nix run .#flash  -- x4   # 3. asks you to type "flash <mac>"
```

Then press Reset and hold Power for a few seconds.

**Backups** go to `~/.local/share/xteink/backups/` (`XTEINK_BACKUP_DIR` to
change it) as `xteink-<mac>-<date>.bin` plus `.sha256`. The full dump takes a
while (upstream quotes about 25 minutes for their browser tool). Copy it to a
second disk. It can contain your Wi-Fi credentials: keep it private.

A backup holds whatever the device ran at that moment. **Only one taken before
the first flash is stock firmware**; later ones, including the newest (the one
`flash` checks), are not.

`flash` refuses to write unless all of this holds:

- a backup named after this device's MAC exists, is exactly 16777216 bytes and
  matches its `.sha256` (the newest one is used);
- secure boot and flash encryption are reported disabled, flash is 16 MB;
- the partition table, both in that backup and as read from the device just now,
  has `ota_0` at `0x10000` (large enough) and `otadata` at `0xe000`;
- you type the confirmation phrase in a terminal.

It writes the image at `0x10000` (the
[upstream command](https://github.com/crosspoint-reader/crosspoint-reader#readme))
and also blanks `otadata`. Without that, a device currently booting its second
slot would keep starting the old firmware; with blank `otadata`, ESP-IDF boots
`ota_0`
([OTA docs](https://docs.espressif.com/projects/esp-idf/en/latest/esp32c3/api-reference/system/ota.html)).
Bootloader, partition table, NVS and file system are not written.

The firmware is fetched by Nix with the sha256 published for the asset, so a
different file fails the build.

| Asset (`crosspoint-2.1.0-….bin`) | sha256 |
|---|---|
| `x3-x4` | `84a98c7ec30b6577f15c9fa8dd83304b46952bff47e941ff794d428dc3021cb0` |
| `x4pro` | `e815cb538285c64ec8c532bcb5b91fd327cfb2f83ae3174f2802fe005199b771` |

## Did it work?

1. After the reboot, the CrossPoint interface appears instead of the stock one.
2. Settings → System shows the version (2.1.0).
3. Still the stock firmware, or a boot loop: restore the backup.

## Restore stock firmware

```bash
nix run .#restore -- x4 ~/.local/share/xteink/backups/xteink-<mac>-<date>.bin
```

Writes all 16 MB, after checking size, sha256 and MAC, and asking for
`restore <mac>`. Use the backup taken **before** the first flash. Without one,
the [web flasher](https://crosspointreader.com/#flash-tools) (Chrome/Edge) can
install the official stock firmware.

## Later updates

No USB needed
([user guide](https://github.com/crosspoint-reader/crosspoint-reader/blob/develop/USER_GUIDE.md)):

- **OTA:** Settings → System → Check for updates, over Wi-Fi.
- **SD card:** copy the release asset to the card as `firmware.bin`.

To bump the pin used here, change `version` and the two sha256 in `flake.nix`
(`digest` field of the
[latest release API](https://api.github.com/repos/crosspoint-reader/crosspoint-reader/releases/latest)).

## Check

```bash
bash test_xteink.sh   # write guards, with a fake esptool
```

## Not tested

- Nothing was run against a device: no read, backup, flash or restore.
- The esptool output lines the guards match (`MAC:`, `Secure Boot: Disabled`,
  `Flash Encryption: Disabled`, `Detected flash size: 16MB`) were read in the
  source of the esptool 5.7.0 pinned by `flake.lock`, **not confirmed by a
  run**. A mismatch makes the scripts refuse, not write.
- Release digests come from the GitHub API read over the web.
- Stock partition layouts, especially X4 Pro.
- The udev rule, and automatic reset into download mode over USB. No manual
  download-mode button sequence was found for these devices.

## Sources

- [CrossPoint README](https://github.com/crosspoint-reader/crosspoint-reader#readme),
  [partitions.csv](https://github.com/crosspoint-reader/crosspoint-reader/blob/develop/partitions.csv),
  [debug tool](https://crosspointreader.com/debug)
- [Web flasher source](https://github.com/crosspoint-reader/xteink-flasher)
  (USB id `303a:1001`, X3 / X4 layouts)
- [esptool documentation](https://docs.espressif.com/projects/esptool/en/latest/esp32c3/)
