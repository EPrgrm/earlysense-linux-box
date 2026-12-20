# EarlySense I/O Board — notes for the new owner

This unit was an EarlySense 2.0 bedside monitor control unit (P/N AME-00900). It has been
re-purposed as a general-purpose Linux computer. It is **not a medical device** any more.

Inside is an **AAEON GENE-LN05 Rev.B** single-board computer (Intel Atom, ICH8M, 1 GB RAM,
16 GB CompactFlash as the system disk) and a second board, the **EarlySense I/O Board 2.6**.
The I/O board has its own microcontroller, an **Atmel (now Microchip) ATmega128L**
([datasheet, Microchip doc 2467](https://ww1.microchip.com/downloads/en/DeviceDoc/doc2467.pdf)),
that is connected to the SBC through a serial port (the SBC's `ttyS2`, i.e. one of the MCU's USARTs).
The ATmega128L is an 8-bit AVR with 128 KB flash, 4 KB SRAM, 4 KB EEPROM, two USARTs, an 8-channel
10-bit ADC, timers/PWM, SPI/TWI, a hardware watchdog and boot-section self-programming (the original
software could update the board's firmware over the serial port with a small downloader).
Which of its analog inputs, outputs and pins are wired on the board is not documented here.
It does two things that matter to you:

1. It contains a **watchdog**: if the computer does not switch it off within **150 seconds
   after power-on**, the I/O board resets the computer. Symptom: the PC reboots by itself
   every 2 min 30 s — even while sitting in the BIOS, so it is not an operating-system bug.
2. It **powers the external USB ports** on the I/O board. By default they are off.
   Symptom: a mouse or flash drive plugged into those ports is not detected.
   (The USB ports directly on the GENE-LN05 board work without any of this.)

Both are controlled by short commands sent to the serial port.

## What is already set up on this unit (antiX Linux)

| Item | Where |
|---|---|
| Boot script that switches the watchdog off and the USB ports on | `/usr/local/sbin/ioboard-init`, started by `/etc/init.d/ioboard-init` (runs very early at boot), and once more from `/etc/rc.local` |
| Command-line tool | `ioboard` (`sudo ioboard status`) |
| This document | `/usr/share/doc/ioboard/README.md` |

Nothing to do if you keep this system. The watchdog is switched off and the USB ports are
powered a few seconds after the kernel starts.

## The `ioboard` tool

```
sudo ioboard status     # serial device + USB devices currently detected
sudo ioboard wd-off     # watchdog off
sudo ioboard wd-on      # watchdog on  (!!! PC resets 150 s later unless switched off again)
sudo ioboard usb-on     # power the I/O-board USB ports
sudo ioboard usb-off    # cut their power
sudo ioboard init       # wd-off + usb-on (what the boot script does)
sudo ioboard poweroff   # sync, read-only remount, then the I/O board cuts power (power button turns it on again)
```

## If you install a different operating system

You must send the "watchdog off" command **within 150 seconds of every power-on**, otherwise
the unit keeps rebooting. Do it from an early boot script / service of your OS.

Serial port: Linux `/dev/ttyS2` (the third legacy UART of the GENE-LN05; on Windows it is
the COM port that corresponds to it — check Device Manager), **57600 baud, 8 data bits,
no parity, 1 stop bit** (the original vendor code configured 2 stop bits for the USB command and
1 for the watchdog command; the board accepts either).

Packet format (all bytes hexadecimal):

```
AA  07  57  d1 d2 d3 d4  chk  CC
chk = (0x07 + d1 + d2 + d3 + d4) & 0xFF
```

| Action | Bytes sent |
|---|---|
| Watchdog **off** | `AA 07 57 80 02 00 01 8A CC` |
| Watchdog **on** | `AA 07 57 80 02 12 01 9C CC` |
| USB ports **on** | `AA 07 57 01 10 01 01 1A CC` |
| USB ports **off** | `AA 07 57 01 10 00 01 19 CC` |
| Power the unit **off** (instant, see below) | `AA 07 57 01 0D 23 01 39 CC` |

Shell example (Linux, as root):

```sh
stty -F /dev/ttyS2 57600 cs8 -cstopb
printf '\252\007\127\200\002\000\001\212\314' > /dev/ttyS2   # watchdog off
printf '\252\007\127\001\020\001\001\032\314' > /dev/ttyS2   # USB on
```

(In `dash`/`sh` use octal escapes as shown; in `bash` you may use `echo -en '\xAA\x07\x57\x80\x02\x00\x01\x8A\xCC'`.)

**Power off via the I/O board** (tested on this unit): `AA 07 57 01 0D 23 01 39 CC` makes the
board cut the unit's power instantly, with no clean shutdown. Always `sync` first and make the
disks read-only (or run a normal `shutdown`/`halt` and send it once the system has stopped), or
you risk filesystem damage on the CompactFlash card. `sudo ioboard poweroff` does this for you.
The unit's **power button is wired through the I/O board** and switches it back on normally
after such a power-off; no need to unplug the power cable.

More commands (LEDs and buzzer, button and battery/AC status) are described in the next
section; they were read out of the original software and are **not yet tested on this unit**.

## Further commands decoded from the original software (NOT yet tested on this unit)

All packets are 9 bytes: `AA 07 TYPE b3 b4 b5 b6 CHK CC`. TYPE `57` = write/command, `52` = read request
(the board answers with a packet of type `44`, whose first data byte(s) carry the value).
For write packets `CHK = (0x07 + b3 + b4 + b5 + b6) & 0xFF`; the three read requests below were decoded
with `CHK = b3 + b4 + b5 + b6 + 2`.

**LED + buzzer** (one packet, `b3 b4 = 01 06`): `AA 07 57 01 06 D 01 CHK CC` with `CHK = 0x0F + D`, where the
byte `D` is built like this (from the original `startAlarm`):

| Bits of `D` | Meaning |
|---|---|
| 1-0 | colour code: 1 = red, 2 = yellow, 3 = blue (0 = off) |
| 7 | set by the original software for red (`0x81`) and blue (`0x83`), clear for yellow (`0x02`); exact meaning unknown |
| 4-2 | buzzer tone (0-7) |
| 6-5 | buzzer volume minus one (only when a volume was requested) |

Examples (tone and volume 0): off `AA 07 57 01 06 00 01 0F CC`, red `... 06 81 01 90 CC`,
yellow `... 06 02 01 11 CC`, blue `... 06 83 01 92 CC`. The original software sent "off" to stop an alarm.
Whether an LED can be lit silently is not known yet.

**Read the hard buttons**: send `AA 07 52 01 00 05 01 09 CC`. In the first data byte of the reply
bit 0 = power/shutdown button, bit 1 = silence, bit 2 = suspend, bit 3 = download.

**Read power/battery status**: send `AA 07 52 01 09 01 01 0E CC`. The reply carries status flags:
no battery, low battery, no AC power, power-voltage problem, fan error, very low battery, lost
contact with the user panel. This is the only way to see the backup battery; Linux itself does not.

Watchdog constants seen in the original code: keep-alive interval 30, set values `0xB4` and `0xFA`
(the board's timeout setting; the factory default is the 150 s reset described above).

## Backup battery (included, disconnected)

A small Li-ion battery pack is attached to the I/O board and is **included with the unit. It
is installed in its place, but its connector is unplugged.** The unit runs from mains power
only. Label: Epsilon Ind y.y.m ltd., model EPES742600LIP, 7.4 V (2 cells in series, ICR19/65-2),
2600 mAh / 19.24 Wh, made 2020-03-03 (red = plus, black = minus).

- Linux does **not** see this battery (`/sys/class/power_supply/` is empty); it is managed by the
  I/O board. The original software read the charge level from the board, the protocol is not
  documented here.
- The I/O board will most likely charge the pack by itself as soon as it is connected.
- The pack is more than six years old and its condition is unknown. **Before connecting it:**
  look for swelling, dents, leaks or smell, and measure the voltage on its wires with a
  multimeter. About 7.0-8.4 V is normal. Below ~5 V (deeply discharged) or a damaged case: do not
  connect or charge it; recycle it as hazardous waste and, if you need a backup battery, fit a
  new 2S Li-ion pack of the same size and connector.
- If you ship the unit further, note that lithium batteries are subject to carrier rules; the
  easiest way is to ship it with the battery removed.

## Other hardware notes for this model

- **Display**: 800x600 LVDS panel. Linux also sees a phantom `VGA1` output that forces the
  desktop to 1024x768 and makes windows run off the screen. This unit switches it off at login
  (`xrandr --output VGA1 --off; xrandr --output LVDS1 --mode 800x600 --fb 800x600`
  in `~/.desktop-session/startup`).
- **Touch screen**: resistive PenMount USB controller (`14e1:6000`). It is run by the **`evdev`** X
  driver, like in the original system; the newer `libinput` driver made the desktop icons (GTK2
  `zzzfm`) react as if you were dragging instead of tapping. Settings are in
  `/etc/X11/xorg.conf.d/99-calibration.conf`:
  `Driver "evdev"` and `Option "Calibration" "973 44 968 64"` (= min_x max_x min_y max_y of the raw
  0..1023 axes; min > max means the axis is inverted because the panel is mounted rotated). The
  original EarlySense file used `976 40 981 51`, so panels differ only slightly. A change of this
  file takes effect when X is restarted (log out and in, or `sudo /etc/init.d/slimski restart`).
  If touches land off target, run the **Calibrate Touch** program (`touch-calibrate`; desktop icon or
  menu). It sets a temporary raw mapping, solves the four numbers from eight taps, applies them live
  (`xinput set-prop "DIALOGUE INC PenMount USB" "Evdev Axis Calibration" ...`, no X restart), lets you check
  them on five targets, and saves them with the root helper `touch-save-calibration` (sudo rule
  `/etc/sudoers.d/touch-calibrate`). Cancel restores the old values.
- **Clock**: the system synchronizes the time over the network (chrony).
- **BIOS**: AMI, Setup is password protected (Del / F2) and there is no boot menu; the
  system boots from the CompactFlash card. To boot something else, replace the card.
- **Disk wear**: the system disk is a CompactFlash card. `/tmp` and `/var/log` are in RAM and
  swap is zram (compressed RAM), to avoid needless writes.
