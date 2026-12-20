# EarlySense 2.0 control unit → a general-purpose Linux computer

Turn a decommissioned **EarlySense 2.0 bedside-monitor control unit** (P/N AME-00900) into a clean,
working all-in-one Linux computer with an 800×600 resistive touch screen, a built-in 100–240 V power
supply, a hardware button and a small I/O board you can talk to.

> **Not a medical device.** This project has nothing to do with the medical function of the original
> unit and must not be used for any medical purpose. It is not affiliated with or endorsed by EarlySense,
> AAEON, Microchip/Atmel or any other company named here; names are used only to identify hardware.

## What is inside the unit

| Part | What we found |
|---|---|
| Single-board computer | **AAEON GENE-LN05 Rev.B**, 3.5" SubCompact board, Intel **Atom D525** (2 cores, 1.8 GHz), Intel ICH8M, 1 GB DDR3 SODIMM (up to 4 GB), 2× Gigabit Ethernet, AMI BIOS (Setup password protected, no boot menu) |
| System disk | 16 GB **CompactFlash** card (IDE/PATA), the only boot device |
| Wireless | Intel Wi-Fi + Bluetooth (M.2 card) |
| Display | 800×600 LVDS panel with a **resistive touch** controller (PenMount, USB `14e1:6000`) |
| **I/O board** | **EarlySense I/O Board 2.6** built around an **Atmel ATmega128L** ([datasheet](https://ww1.microchip.com/downloads/en/DeviceDoc/doc2467.pdf)); connected to the SBC through a serial port (`ttyS2`, 57600 8N1) |
| Power | Built-in power supply, 100–240 V AC; power button wired through the I/O board; small Li-ion backup pack (not used here) |

```mermaid
flowchart LR
  MAINS["Mains 100-240 V<br/>built-in PSU"] --> IO
  subgraph UNIT["The unit"]
    SBC["AAEON GENE-LN05<br/>Atom D525, 1 GB, CF card"]
    IO["EarlySense I/O Board 2.6<br/>ATmega128L"]
    LCD["800x600 resistive<br/>touch panel"]
  end
  SBC -- "serial ttyS2, 57600 8N1<br/>9-byte command packets" --> IO
  IO -- "watchdog: resets the SBC<br/>150 s after power-on unless told not to" --> SBC
  IO -- "powers the external USB ports<br/>(only after a command)" --> USB["USB mouse / keyboard"]
  IO -- "power button, power-off,<br/>LEDs / buzzer / battery status (decoded, untested)" --> EXT["Button, LEDs, battery"]
  SBC -- "LVDS" --> LCD
  SBC -- "USB" --> TOUCH["PenMount touch controller"]
```

## The problems this project solves

| Symptom | Cause | Fix |
|---|---|---|
| The computer **reboots every 2 min 30 s**, even in the BIOS | A watchdog in the I/O board resets the SBC unless the original software switches it off | One 9-byte serial command at every boot ([docs/IO-BOARD.md](docs/IO-BOARD.md)) |
| Mouse / keyboard in the I/O board's USB ports are **not detected** | Those ports are unpowered until the I/O board is told to power them | Another serial command at boot |
| Desktop icons **react as if you were dragging**, double taps do not open anything | The `libinput` X driver and the old GTK2 desktop do not get along with this resistive panel | Use the **`evdev`** X driver, like the original system ([docs/TOUCH.md](docs/TOUCH.md)) |
| Touch lands off target | Panels differ slightly | A 4-point **calibration tool** with live preview and an on-screen Cancel |
| A CompactFlash card does not like swap and logs | Limited write cycles | `noatime`, `/tmp` and `/var/log` in RAM, swap in compressed RAM (zram) |
| BIOS Setup is password protected and there is no boot menu | Locked by the integrator | Not needed: replace the CF card (see [docs/BUILD-IMAGE.md](docs/BUILD-IMAGE.md)) |

## What you get

An **antiX 23.2** (Debian 12 based, no systemd, light IceWM desktop) system, with:

- the I/O board handled at boot (watchdog off, USB ports on), a `ioboard` command-line tool and a
  decoded description of the board's serial protocol: **[docs/IO-BOARD.md](docs/IO-BOARD.md)**
- screen, touch (evdev), time sync (chrony), zram, RAM-based `/tmp` and `/var/log`, auto-login;
- **Box Demo**, an example touch application in one readable Python/tkinter file (dashboard, I/O-board panel,
  touch test, self-test with a PASS/FAIL report) and a **Calibrate Touch** tool;
- a guide for the new owner: **[docs/README-FIRST.md](docs/README-FIRST.md)**;
- safe defaults: SSH installed but **off** (`sudo enable-ssh` refuses to run while the factory password is
  still set), no stored Wi-Fi, per-unit SSH host keys and machine-id created at first boot.

Box Demo (800×600 touch screen) and the calibration tool:

| State | I/O board |
|---|---|
| ![Box Demo, State tab](screenshots/box-demo-state.png) | ![Box Demo, I/O board tab](screenshots/box-demo-io-board.png) |

| Touch test | Self-test report |
|---|---|
| ![Box Demo, Touch tab](screenshots/box-demo-touch.png) | ![Box Demo, Self-test tab](screenshots/box-demo-selftest.png) |

| Touch calibration (first cross; Cancel at the bottom) |
|---|
| ![Touch calibration](screenshots/touch-calibration.png) |

## Repository layout

```
docs/          README-FIRST (guide for the owner), IO-BOARD (hardware + serial protocol), HARDWARE,
               TOUCH (driver and calibration notes), BUILD-IMAGE (how the master image is made and checked)
unit-files/    files exactly as installed on the unit (usr/local/bin, usr/local/sbin, etc/...)
scripts/       setup scripts that were run on the unit, in the order they are described in BUILD-IMAGE
tools/image/   PC-side tools: read / write / verify CF card images, scan an image for leftovers,
               zero the free space of an ext4 image (Windows PowerShell + Python)
tools/analysis/ small helpers used to find things out (touch event traces, calibration math test, Java class dump)
screenshots/
```

## Quick start (same unit, your own card)

1. Back up the original CF card first (`tools/image/backup-card-windows.ps1` or `dd`). It may hold data you
   must not publish or keep.
2. Install antiX 23.2 onto the CF card in BIOS/MBR mode, one ext4 partition, **no swap**, GRUB to the MBR
   (see [docs/BUILD-IMAGE.md](docs/BUILD-IMAGE.md): a VirtualBox VM with the card as a raw disk works well on Windows).
3. Copy `unit-files/` onto the system and run the scripts in `scripts/` (I/O board first, so the unit stops rebooting).
4. Put the card into the unit and power it on.

## Security notes

- The delivered system uses the temporary password `changeme` for the user `user` and auto-login; change it
  (`passwd`) and keep SSH off until you did. Never forward port 22 on your router.
- Images made from a used device can hold remnants of the previous owner's data. Zero the free space **after**
  deleting everything personal and scan the final image (`tools/image/`).

## License

Code and documentation: MIT, see [LICENSE](LICENSE). The antiX system and all other software keep their own licenses.
