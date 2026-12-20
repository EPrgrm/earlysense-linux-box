# Read me first

This unit used to be an EarlySense 2.0 bedside monitor control unit. It has been re-purposed
as a small general-purpose Linux computer with an 800x600 touch screen. **It is not a medical
device and must not be used as one.** All original software and data were removed from its
storage card.

All guides, firmware and examples are in the folder **Start Here** on the desktop (double-tap it).

## Quick start

- Operating system: **antiX Linux 23.2** (Debian 12 based, no systemd, light desktop).
- User: `user`, **temporary password: `changeme`**. **Please change it** on first use:
  open a terminal and run `passwd`.
- **Automatic login is ON**: the desktop starts without asking for a password. The password is
  still needed for `sudo`. To turn automatic login off, edit `/etc/slimski.local.conf` (as root)
  and put a `#` in front of the two lines `autologin_enabled true` and `default_user user`.
- Terminal: `Ctrl+Alt+T` (or the menu button, bottom left).
- Wi-Fi: use the Wireless Services window, or in a terminal `sudo connmanctl`
  (`scan wifi`, `services`, `agent on`, `connect wifi_...`, type the passphrase).
- **SSH (remote login) is installed but switched OFF**, so nobody on your network can log in
  with the factory password. To use it: first change the password (`passwd`), then run
  `sudo enable-ssh` (it refuses while the password is still `changeme`). `sudo disable-ssh`
  turns it off again. Do not forward port 22 on your router.
- Power button: it is wired through the I/O board and switches the unit on and off.

## Programs included

- **Box Demo** (`/usr/local/bin/boxdemo`, source in `unit-files/usr/local/bin/boxdemo`): touch-friendly hardware
  dashboard written in Python 3 + tkinter, as a starting point for your own programs. Tabs: **State** (CPU,
  memory, Wi-Fi, temperatures), **I/O board** (USB port power, watchdog, power off), **Touch** (drawing pad
  and accuracy targets) and **Self-test** (automatic hardware check, report saved in your home folder).
  **EXIT** (top right, or the Esc key) returns to the desktop. It has a desktop icon, a button on the bottom
  panel and an entry at the top of the menu.
- **Calibrate Touch** (`touch-calibrate`): 4-point calibration of the touch screen (see below).
- Delivered units may also carry example programs of their own (for instance for Arduino-based drives);
  they are described on the unit in the folder **Start Here**.
## Hardware you should know about

- **Power**: built-in power supply, **100-240 V AC** (mains inlet on the unit), so it works worldwide
  with a suitable mains cable.
- **Do not remove the I/O board commands from startup.** The I/O board resets the computer every
  150 seconds unless it is told not to, and its USB ports stay unpowered unless it is told to
  power them. This is already set up. Details, command formats and how to repeat it on another
  operating system are in `Start Here/IO-BOARD.md` (also `/usr/share/doc/ioboard/README.md`; tool: `sudo ioboard`).
- **Touch screen**: resistive. Press firmly with a fingertip, fingernail or stylus. If touches
  land off target, run **Calibrate Touch** (icon on the desktop, or the first entries of the menu at the
  bottom left): tap four crosses twice each, check on five targets, press Save. It applies at once and
  stays after a restart. (The factory value is good for panels of this model; typical differences
  between panels are only a few pixels.) Details are in `IO-BOARD.md`. Desktop icons open with a
  **double tap**; the Box Demo button on the bottom panel opens with a single tap.
- **Backup battery**: a small Li-ion pack is included, installed in place and **disconnected**.
  It is more than six years old; check it before connecting (see `IO-BOARD.md`).
- **BIOS**: the BIOS Setup (Del / F2) is protected by a password that we do not know. The unit
  boots from its internal CompactFlash card without needing Setup; there is no boot menu.
  To install another operating system, write it to a CompactFlash card (16 GB or larger) and
  swap the card.
- **System disk**: CompactFlash card (limited write cycles). `/tmp` and `/var/log` live in RAM
  and swap is compressed RAM (zram) to protect it. Please keep heavy writing off the card.
- Clock: time is synchronized over the network (chrony).
