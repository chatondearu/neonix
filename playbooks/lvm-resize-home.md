# Playbook — grow `/home` on neo-nix (offline LVM resize)

For the maintainer, **by hand**, from a NixOS live USB. Do the steps in order. Each step ends on a checkable **Done** line. If a **Done** line does not hold, stop and go to [If a step fails](#if-a-step-fails).

- **Status**: not run yet
- **ADR**: [[../foam/decisions/ADR-004-luks-lvm-hibernate|ADR-004]] (amendment 2026-12-31)
- **Time**: mostly the backup and its verification (about 250G read twice)

## What changes

LVM `vg0` inside LUKS `cryptroot` on the 1T NVMe. All filesystems are ext4.

| LV | Now | Used | After |
| -- | --- | ---- | ----- |
| `swap` | 48G | — | 48G (unchanged) |
| `root` | 128G | 3.2G | **64G** |
| `nix` | 400G | 242G | **350G** |
| `home` | 353.5G | 248G | **all the rest, about 467.5G (+114G)** |

The used figures are a snapshot. Step 0 measures them again.

The partition table, the LUKS container, the ESP, `swap`, `/games` and `/hdd` are not touched.

## Hard rules

- Identify disks by **model + serial** (and the LUKS UUID), **never** by `nvme0n1` / `nvme1n1`. The index can change between boots.

| Disk | Model / serial | In this procedure |
| ---- | -------------- | ----------------- |
| System | WD_BLACK SN850X 1000GB `255193400899` | resized |
| Backup target | ST2000DM008-2FR102 `ZFL5Q771` (`/hdd`, label `hdd-dev`) | receives files only |
| Games | FOX SPIRIT PM18 960GB `01262221B0121` | leave alone |
| Spare | SanDisk SSD PLUS 480GB `1948B0800288` | leave alone |

- Never `mkfs`, `mkswap`, `luksFormat`, `pvcreate`, `lvremove`, `sgdisk` or `wipefs`. Nothing here needs them.
- Never `swapon` `vg0/swap` in the live system.
- Sizes given to `lvreduce` are **absolute** (`-L 64G`). A leading minus (`-L -64G`) means "remove 64G" and is wrong here.
- Never add `-f`, `-y` or `--nofsck` to `lvreduce` / `lvextend`. Read every prompt.
- `G` means GiB for LVM and `resize2fs`.
- Use mains power that will not be interrupted. Do not power off during a resize.

---

# Before the maintenance window (installed system)

## 0. Preflight

```bash
sudo vgs --units g -o vg_name,vg_size,vg_free vg0
sudo lvs --units g -o lv_name,lv_size vg0
df -h / /nix /home /hdd
```

Abort and recompute the targets if any of these is false:

| Check | Expect |
| ----- | ------ |
| LVs | `swap` 48, `root` 128, `nix` 400, `home` about 353.5 |
| `vg_free` | 0 (a small remainder is fine, `home` will take it) |
| `/` used | well under 40G |
| `/nix` used | under 270G (350G must keep at least 80G free) |
| `/hdd` available | more than the `/home` used figure plus 20G (also holds the small `/` backup) |

If `/nix` is too full, clean old generations first. If `/hdd` is too small, use another ext4 disk with enough room as the backup target and adapt steps 4 and 5.

**Done:** all five checks hold.

## 1. Live USB

Write a current NixOS **minimal** ISO (same release as the host or newer, so `e2fsck` knows every ext4 feature in use) to a USB stick. Keep this playbook readable on another device: the live system does not have the repo.

**Done:** the stick is written and the playbook is open on a phone, another computer or paper.

## 2. Full power off — no hibernated image

> **WARNING — data loss.** If the machine is hibernated, or suspended, and the filesystems are resized underneath it, resuming the old memory image **corrupts them**. If the last shutdown was a hibernate, boot the installed system, let it resume, then power off properly.

Close your work, then:

```bash
systemctl poweroff
```

Do not use suspend, hibernate or "reboot into the USB" from a sleep state.

**Done:** the machine is fully off.

## 3. Boot the live USB

Secure Boot is enabled on this host (`system/boot.nix`, Limine) and the NixOS ISO is not signed.

1. Power on, enter the firmware setup, **disable** Secure Boot. Do **not** clear or reset the keys and do not enter "setup mode".
2. Pick the USB stick in the firmware boot menu (UEFI entry).
3. At the shell:

```bash
sudo -i
command -v cryptsetup vgchange lvreduce lvextend vgcfgbackup e2fsck resize2fs rsync blkid lsblk
```

If `rsync` is missing: `nix-shell -p rsync` (needs network).

**Keyboard before the LUKS passphrase (step 4).** The installed system uses `us` with variant `alt-intl` (`system/locale.nix`), the live USB plain `us`. Under `alt-intl`, keys such as `'`, `"`, `` ` ``, `~` and `^` are dead keys, and accents are composed. If the passphrase has any of these, the keystrokes can differ: type the **characters** of the passphrase, not the habitual key sequence (for example no extra Space after a quote). A rejected passphrase changes nothing; try again.

**Done:** root shell; every command above prints a path.

---

# In the live system

## 4. Identify disks, open LUKS, activate the VG

```bash
lsblk -d -o NAME,SIZE,MODEL,SERIAL
lsblk -s -o NAME,TYPE,SIZE,MODEL,SERIAL /dev/disk/by-uuid/050154d3-4c03-437f-9bcf-1835591af470
```

The second command shows the LUKS partition and its parent disk. The disk **must** be the WD_BLACK SN850X, serial `255193400899`. Anything else: stop.

```bash
cryptsetup open /dev/disk/by-uuid/050154d3-4c03-437f-9bcf-1835591af470 cryptroot
vgchange -ay vg0
lvs --units g -o lv_name,lv_size,lv_path vg0
blkid -p /dev/vg0/swap
```

> **WARNING — hibernate image.** `blkid` must report `TYPE="swap"`. If it reports `TYPE="swsuspend"`, a hibernated image is present: **do not mount or check anything**. Run `vgchange -an vg0`, `cryptsetup close cryptroot`, power off, boot the installed system so it resumes, power off fully, and start again at step 3.

**Done:** `lvs` lists `swap root nix home` with the sizes of step 0; swap is `TYPE="swap"`; `findmnt -S /dev/vg0/home` (and `root`, `nix`) prints nothing.

## 5. Check `/home` and `/`, and back them up

Check the filesystem first:

```bash
e2fsck -f /dev/vg0/home
```

Exit status (`echo $?`): `0` is clean. `1` means errors were fixed: run it again until `0`. `4` or more: stop.

Mount the source read-only and the backup disk. Confirm the backup disk serial is `ZFL5Q771` before writing:

```bash
lsblk -s -o NAME,TYPE,LABEL,MODEL,SERIAL /dev/disk/by-label/hdd-dev
mkdir -p /mnt/home /mnt/backup
mount -o ro /dev/vg0/home /mnt/home
mount /dev/disk/by-label/hdd-dev /mnt/backup
df -h /mnt/home /mnt/backup
ls -d /mnt/backup/neo-home-backup
```

`ls` must say the directory does not exist. If it exists, pick another name and use it everywhere below.

> **WARNING — unencrypted copy.** `/hdd` is not inside LUKS. The backup holds SSH keys (user and host), tokens, password hashes and browser data in clear. Delete it once the new layout has proven good (step 11).

```bash
mkdir -m 700 /mnt/backup/neo-home-backup
rsync -aHAXS --numeric-ids --info=progress2 /mnt/home/ /mnt/backup/neo-home-backup/home/
```

Verify by content (reads both sides again):

```bash
rsync -aHAXS --numeric-ids --checksum --dry-run --itemize-changes /mnt/home/ /mnt/backup/neo-home-backup/home/
echo $?
```

Back up `/` too, **before it is shrunk**: it holds host keys and service state that the flake cannot rebuild.

```bash
umount /mnt/home
e2fsck -f /dev/vg0/root
echo $?
```

Continue only on `0` (after `1`, run again).

```bash
mount -o ro /dev/vg0/root /mnt/home
rsync -aHAXS --numeric-ids --info=progress2 /mnt/home/ /mnt/backup/neo-home-backup/root/
rsync -aHAXS --numeric-ids --checksum --dry-run --itemize-changes /mnt/home/ /mnt/backup/neo-home-backup/root/
echo $?
```

Save the LVM metadata next to them. Step 6 onwards relies on this file for recovery:

```bash
vgcfgbackup -f /mnt/backup/neo-home-backup/vg0-before.vg vg0
ls -l /mnt/backup/neo-home-backup/vg0-before.vg
sync
umount /mnt/home
```

Keep `/mnt/backup` mounted.

**Done:** all four `rsync` runs exit `0`; both dry runs list **no** file; `vg0-before.vg` is non-empty; `/mnt/home` is unmounted.

## 6. Shrink `root` to 64G

```bash
e2fsck -f /dev/vg0/root
echo $?
```

Continue only on `0` (after `1`, run again).

> **WARNING — destructive.** This shrinks a filesystem and then cuts its volume. A wrong LV name or size, or an interruption, can destroy `/`. Check the line before pressing Enter.

```bash
lvreduce --resizefs -L 64G vg0/root
```

`--resizefs` shrinks the ext4 filesystem first and reduces the LV only if that succeeded. Never run `lvreduce` on these volumes without it.

Check:

```bash
e2fsck -f /dev/vg0/root
lvs --units g -o lv_name,lv_size vg0/root
mount -o ro /dev/vg0/root /mnt/home
df -h /mnt/home
ls /mnt/home
umount /mnt/home
```

**Done:** `e2fsck` exits `0`; `root` is 64.00g; it mounts, shows a ~63G filesystem and its usual directories (`etc`, `var`, …); unmounted again.

## 7. Shrink `nix` to 350G

```bash
e2fsck -f /dev/vg0/nix
echo $?
```

Continue only on `0` (after `1`, run again). `/nix` holds many files: this takes a while.

> **WARNING — destructive.** Same risk as step 6, on `/nix`. Without it the system does not boot.

```bash
lvreduce --resizefs -L 350G vg0/nix
```

Check:

```bash
e2fsck -f /dev/vg0/nix
lvs --units g -o lv_name,lv_size vg0/nix
mount -o ro /dev/vg0/nix /mnt/home
df -h /mnt/home
ls /mnt/home
umount /mnt/home
```

**Done:** `e2fsck` exits `0`; `nix` is 350.00g; it mounts, shows `store` and `var`; unmounted again.

## 8. Extend `home` with all free space

```bash
vgs --units g -o vg_name,vg_free vg0
e2fsck -f /dev/vg0/home
echo $?
```

`vg_free` should be about 114G (64 from `root`, 50 from `nix`).

> **WARNING — point of no easy return.** Once `home` takes the freed space, `vg0-before.vg` must **not** be restored any more: it would cut the grown `home` filesystem. Make sure steps 6 and 7 are **Done** first.

```bash
lvextend --resizefs -l +100%FREE vg0/home
```

Check:

```bash
e2fsck -f /dev/vg0/home
lvs --units g -o lv_name,lv_size vg0
vgs --units g -o vg_name,vg_free vg0
mount -o ro /dev/vg0/home /mnt/home
df -h /mnt/home
ls /mnt/home
umount /mnt/home
```

**Done:** `e2fsck` exits `0`; `swap` 48, `root` 64, `nix` 350, `home` about 467.5; `vg_free` is 0; `df` shows the **filesystem** grown too (about 460G, not 348G); `chaton` is listed.

## 9. Close and reboot

```bash
vgcfgbackup -f /mnt/backup/neo-home-backup/vg0-after.vg vg0
umount /mnt/backup
vgchange -an vg0
cryptsetup close cryptroot
poweroff
```

Remove the USB stick, power on, **re-enable Secure Boot** in the firmware, boot the NVMe.

**Done:** the LUKS prompt appears and the system reaches the desktop.

---

# After reboot (installed system)

## 10. Checks

```bash
findmnt /
findmnt /boot
findmnt /nix
findmnt /home
df -h / /nix /home
sudo lvs --units g -o lv_name,lv_size vg0
swapon --show
cat /proc/cmdline
systemctl --failed
journalctl -b -k --grep='EXT4-fs'
sudo sbctl status
```

| Check | Expect |
| ----- | ------ |
| `/`, `/nix`, `/home` | `vg0-root`, `vg0-nix`, `vg0-home`, mounted `rw` |
| Sizes | about 63G, 345G, 460G in `df` |
| swap | `vg0-swap` (48G) and zram |
| cmdline | still contains `resume=/dev/mapper/vg0-swap` |
| units and kernel log | no new failed unit, no ext4 error |
| Secure Boot | enabled |

Optional, slow: `sudo nix-store --verify --check-contents` rereads the whole store.

**Done:** every row holds; a file can be created and deleted in `/home/chaton`.

## 11. Close

- Note on `root`: nix builds use `/var/tmp` (`system/boot.nix`), which now has about 60G instead of 120G. If a large build fails with "No space left on device", that is the first place to look.
- After a few days of normal use, delete the unencrypted backup (below).
- Record the new sizes in `foam/architecture/nvme-system-migration.md` and set this playbook's status to done.

> **WARNING — irreversible.** This removes the only other copy of `/home` taken for this operation. Check the path before pressing Enter.

```bash
ls /hdd/neo-home-backup
sudo rm -rf /hdd/neo-home-backup
```

**Done:** backup deleted, documents updated.

---

## If a step fails

Do not improvise with `-f`. Copy the exact error message first.

**After a power cut or any reboot of the live USB**, the live system starts empty. Redo step 3 (`sudo -i`) and step 4, then recreate the mount points and mount the backup disk (check serial `ZFL5Q771` as in step 5) before resuming; steps 6 to 9 need both:

```bash
mkdir -p /mnt/home /mnt/backup
mount /dev/disk/by-label/hdd-dev /mnt/backup
```

| Where | What to do |
| ----- | ---------- |
| Step 3, USB does not boot | Secure Boot still enabled, or wrong boot entry. Nothing has changed |
| Step 4, wrong disk or LUKS will not open | Stop. Nothing has changed; power off and boot normally |
| Step 5, `e2fsck` exits 4+ on `home` | Do not resize. Power off, or repair and back up first. An error here can mean a failing disk (`journalctl -k`) |
| Step 5, `rsync` errors or the dry run lists files | Do not resize. Fix the cause and run both commands again |
| Steps 6–7, `e2fsck` exits 4+ before the shrink | Do not shrink that volume. A volume already shrunk and checked can stay as it is: continue to step 9 and reboot |
| Steps 6–7, `lvreduce` refuses or `resize2fs` fails | Check `lvs`. If the LV size did not change, run `e2fsck -f` on it. Clean: the old layout is intact, you may stop here |
| Steps 6–7, LV smaller than its filesystem (`e2fsck` says the superblock or physical size is wrong) | Answer **no** / abort. Restore the old mapping, **before** step 8 and before any other change (below) |
| Power cut during a shrink | Reboot the live USB, redo step 4, remount as above, run `e2fsck -f` on the volume. If the LV was not yet reduced and the filesystem repairs cleanly, resume the step. If it cannot be repaired, see below |
| Step 8, `lvextend` grew the LV but not the filesystem | `home` data is safe. Run `e2fsck -f /dev/vg0/home`, then `resize2fs /dev/vg0/home` (no size: fills the LV) |
| Step 9+, the system does not boot | Boot the previous generation in Limine. If a filesystem is the problem, return to the live USB, redo step 4, `e2fsck -f` each of `root`, `nix`, `home` |

### Restore the old LV mapping

Only **before step 8**. It restores where each LV sits, not file contents. It also undoes the other shrink if step 6 was already done, which is safe: a filesystem smaller than its LV works (`resize2fs /dev/vg0/<lv>` after `e2fsck -f` fills it again).

> **WARNING — destructive** if anything was written into the freed space since the backup.

```bash
mkdir -p /mnt/backup
mount /dev/disk/by-label/hdd-dev /mnt/backup   # skip if already mounted
vgchange -an vg0
vgcfgrestore -f /mnt/backup/neo-home-backup/vg0-before.vg vg0
vgchange -ay vg0
e2fsck -f /dev/vg0/root
e2fsck -f /dev/vg0/nix
```

### A volume cannot be repaired

- `home`: the data is in `/mnt/backup/neo-home-backup/home/`. Do not recreate the filesystem before reading the backup once more. Then ask for help before any `mkfs`.
- `root` or `nix`: `home` is not affected. Both can be rebuilt from this flake with `nixos-install`; restore host keys and service state from `/mnt/backup/neo-home-backup/root/`. `nix` is not backed up. Ask for help before any `mkfs`.

---

## Why `hardware-configuration.nix` needs no change

The resize changes LV sizes only. Every mount reference stays valid:

| Reference | Where | Why it is unaffected |
| --------- | ----- | -------------------- |
| LUKS by UUID `050154d3-…` | `hardware-configuration.nix` | container not touched |
| `/` → `/dev/mapper/vg0-root` | `hardware-configuration.nix` | VG and LV names unchanged |
| `/nix` → `/dev/mapper/vg0-nix` | `hardware-configuration.nix` | same |
| `/home` → `/dev/mapper/vg0-home` | `hardware-configuration.nix` | same |
| `/boot` by UUID `FDAA-6D1C` | `hardware-configuration.nix` | ESP not touched |
| swap and resume → `/dev/mapper/vg0-swap` | `system/system.nix` | swap not touched |

No size is declared in any of these. No `nixos-rebuild` is needed.
