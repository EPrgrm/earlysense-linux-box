# Hardware notes

What was identified on the unit (P/N AME-00900, "EarlySense 2.0 Control Unit"). Everything here was read from
the running system, the board silkscreen or the BIOS screen; nothing is taken from the manufacturer's
confidential documents.

## Single-board computer

- **AAEON GENE-LN05 Rev.B**, 3.5" SubCompact Board. Intel **Atom D525** (`lscpu`: 2 cores, 4 threads, 1.8 GHz,
  64-bit), chipset Intel **ICH8M**. One DDR3-800 SODIMM, 1 GB fitted (952 MB visible), 4 GB is the maximum for
  the D525.
- **BIOS**: AMI Plug&Play SPI (`Version 2.01.1204`, 2010). Setup (Del / F2) is **password protected**; there is
  **no boot-device menu** (F11/F12 do nothing). The password only guards Setup: the unit boots from the CF card
  without asking. Removing the CMOS battery and moving the Clear-CMOS jumper (3 pins next to the LAN port) did
  **not** clear it on the unit we worked on, and we did not need to: to boot another system, replace the CF card.
- **Storage**: one CompactFlash card (Apacer, 16 GB), IDE/PATA emulation, partition table MBR with one Linux
  partition starting at LBA 2048. The BIOS boots it in legacy mode, so the replacement system must be installed in
  BIOS/MBR mode, not UEFI.
- **Network**: 2× Gigabit Ethernet on the board, but only one port is routed to the outside of the case; Intel Wi-Fi + Bluetooth on an M.2 card (Bluetooth USB id `8087:0a2b`).
- **Display**: 800×600 LVDS. The X server also sees a phantom `VGA1` output that forces a 1024×768 desktop; switch it
  off (`xrandr --output VGA1 --off; xrandr --output LVDS1 --mode 800x600 --fb 800x600`).
- **Touch**: resistive PenMount USB controller, id `14e1:6000`, raw axes 0..1023, the panel is mounted rotated so both
  axes are inverted. See [TOUCH.md](TOUCH.md).

## EarlySense I/O Board 2.6

- Microcontroller: **Atmel ATmega128L** ([datasheet](https://ww1.microchip.com/downloads/en/DeviceDoc/doc2467.pdf)):
  8-bit AVR, 128 KB flash, 4 KB SRAM/EEPROM, 2 USARTs, 8-channel 10-bit ADC, hardware watchdog, boot section.
- It sits between the SBC and the outside world: SBC power, USB ports, the power button, LEDs / buzzer and a backup
  battery connector. One of its USARTs is connected to the SBC's `ttyS2` (57600 baud, 8N1).
- What is known about its serial protocol (watchdog, USB power, power-off, LED/buzzer, button and battery/AC status)
  is in [IO-BOARD.md](IO-BOARD.md). Parts of it are tested on hardware, parts are only decoded: each is marked.
- The external USB ports of the unit are wired to the SBC's USB host controller (a mouse plugged in there shows
  up as an ordinary USB device), but the I/O board switches their **power**: until it is told to power them, nothing
  plugged in is detected. USB ports on the SBC board itself are always powered.

## Power

Built-in power supply, 100–240 V AC. A small Li-ion pack (2 cells in series, 7.4 V, 2600 mAh, made 2020) can be
connected to the I/O board; on the units we handled it was disconnected. Do not connect old packs without checking
the voltage and the casing first.

## Original software (for orientation only)

Debian 9, a Java user interface and a C++ signal-processing program, data in encrypted directories. None of it is
used or distributed here; the original card should be backed up and then overwritten.
