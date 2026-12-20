# Building (and checking) the master image

This is how the delivered system was built, so you can repeat it or build your own. Windows PowerShell and Python
were used on the PC; the unit itself runs antiX. Paths in the scripts are examples: edit them first.

## 1. Back up the original card

`tools/image/backup-card-windows.ps1` reads the whole CF card into a file and checks it against a SHA-256 taken
during the read. The original system holds data you should not keep or publish: store the file privately, delete it
when you no longer need it, and never put it in a repository.

## 2. Install antiX on the card

The unit has no boot menu and a locked BIOS Setup, so booting an installer on the unit itself is awkward. A simple way:

1. Put the card into a USB CF reader on a PC.
2. Create a VirtualBox VM (BIOS firmware, 1 GB RAM, **IDE controller**, the antiX ISO in the virtual DVD) and attach the
   card as a **raw disk** (`tools/image/install-to-card-with-virtualbox.ps1`, run as administrator).
3. Install antiX with: whole disk, one **ext4** partition, **no swap**, GRUB into the **MBR** of the disk.
4. Shut the VM down properly; the card now boots in the unit.

## 3. Configure the system (on the unit, over SSH)

Order matters mainly for the first script, because the unit reboots itself every 150 s until the I/O board is handled:

| Script | What it does |
|---|---|
| `scripts/setup-ioboard.sh` | installs `ioboard-init` (watchdog off, USB ports on) as an early boot service and from `/etc/rc.local` |
| `scripts/setup-screen.sh`, `scripts/add-toolbar-button.sh`, `scripts/add-menu-entries.sh` | 800×600 desktop, launcher button and menu entries |
| `scripts/switch-touch-to-evdev.sh` | touch driver, see [TOUCH.md](TOUCH.md) (restarts X) |
| `scripts/install-calibration-tool.sh`, `scripts/install-boxdemo.sh` | the two touch programs, their sudo rule and launchers |
| `scripts/setup-zram-tmpfs.sh` | zram swap, RAM-based `/tmp` and `/var/log`, directory skeleton for `/var/log` |

`unit-files/etc/init.d/firstboot-ids` creates SSH host keys and a machine-id at the first boot of every copy.

## 4. Prepare for delivery: `scripts/finalize-golden.sh`

Run it **last**, as one root process, with its log in RAM (`/var/log`). It sets the temporary password, **stops the services
that rewrite their files**, deletes every personal item, switches SSH autostart off, and **only then** zeroes the free space
and powers the unit off through the I/O board.

> **Order matters.** Our first run zeroed the free space *before* deleting the personal files, so their remnants landed
> in already "free" blocks and ended up in the image (a Wi-Fi passphrase, an SSH key, the old password hash). Always:
> stop writers → delete → sync → zero-fill → power off.

## 5. Read the card into an image

`tools/image/read-card-image-windows.ps1` reads only the first N bytes (up to the end of partition 1, taken from the
partition table), computes a SHA-256 on the fly and compares it with the file. Imaging only the partition keeps the
image 285 MB smaller than the card; the remaining tail is zeroed again when the image is written.

## 6. Scan the image for leftovers (do not skip this)

- `tools/image/scan-image.py IMAGE` looks for patterns you give it (vendor strings, your SSH key, Wi-Fi names and
  MAC addresses, private-key headers) and reports how much of the image is zeros. Edit the pattern list for your data.
- `tools/image/zerofree-image.py COPY.img` reads the ext4 block bitmaps and overwrites every **free** block of an image
  copy with zeros (used blocks are never touched). It refuses to run when the filesystem needs journal recovery.
- Remnants can also sit in the **ext4 journal** (stale metadata, e.g. old directory entries) and in files that are still in use
  (a remembered Wi-Fi name in a settings file, `/etc/shadow-`, which holds the previous password hash).
  Fix those at the source in the next build (see the finalize script) or, for one image, by a small same-length patch.
- `tools/image/verify-image-files.ps1` unpacks the filesystem with 7-Zip and checks that the required files exist, the
  forbidden ones do not, and key files are identical to the sources.

## 7. Write the image to the other cards

`tools/image/write-card-windows.ps1` does, in this order: refuse anything that is not the expected USB card reader
(wrong size, system disk, **another filesystem UUID than the one you confirmed**), clear the partition table, write
the image, zero the rest of the card, read it back and compare the SHA-256 of the whole image. Reading back is slow on
these cards (about 9 MB/s, ~30 minutes); a faster variant (`tools/image/write-card-quick-windows.ps1`) hashes every non-empty 1 MiB chunk while writing and then
reads back only those chunks plus the zeroed tail (~10 minutes, same detection of corrupted blocks; it caught a
deliberately flipped byte in a test).

## 8. First boot checklist

- boots to the desktop with auto-login; **does not reboot after 2.5 minutes** (watchdog handled);
- new SSH host keys and machine-id exist; SSH is off;
- touch hits the targets (run **Calibrate Touch** if not); mouse in the I/O board's USB port works;
- Wi-Fi can be added from the network window; time synchronizes.
