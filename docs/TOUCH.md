# Touch screen: driver and calibration

## The short version

- Use the **`evdev`** X driver for the PenMount controller (`/etc/X11/xorg.conf.d/99-calibration.conf`):

  ```
  Section "InputClass"
      Identifier   "calibration"
      MatchProduct "DIALOGUE INC PenMount USB"
      Driver       "evdev"
      Option       "Calibration" "973 44 968 64"
      Option       "SwapAxes"    "0"
  EndSection
  ```

- The four numbers are `min_x max_x min_y max_y` in the controller's **raw units (0..1023)**; `min > max` inverts the
  axis (this panel is mounted rotated). A different unit of this model, measured on the original system, had
  `976 40 981 51`, so panels differ only by a few pixels.
- Input classes are read **only when X starts**. Re-plugging the USB device does not apply a new file; restart X
  (`sudo /etc/init.d/slimski restart`, this closes every program on the screen) or set the live property
  `xinput set-prop "DIALOGUE INC PenMount USB" "Evdev Axis Calibration" 973 44 968 64`.
- `touch-calibrate` (in `unit-files/usr/local/bin`) does the whole calibration: raw mapping → 8 taps → solved numbers
  applied live → check on 5 targets → Save (root helper `touch-save-calibration`). **Cancel** restores the old values.

## Why not libinput

With the default `libinput` driver the touch controller appeared to X as a touch device. Everything below the
cursor looked fine (xev showed clean left clicks, 50–120 ms, double taps 85–105 ms apart) and every synthetic
`xdotool` double click opened the desktop icons, yet real finger taps on the GTK2 desktop (`zzzfm`) either did
nothing or behaved as if an icon was being dragged. The original EarlySense system used `evdev` with a
calibration very close to ours; switching to it fixed all of it. We did not find the exact mechanism, only that the
two drivers behave differently for this panel.

Other things we measured and ruled out: a right-button event (always button 1), a stuck touch (no events in 40 s of
silence), jitter between press and release (a few percent of touches slide 50–180 px down-left when the finger is
held; short taps are perfectly still).

## Calibration facts worth knowing

- In raw (identity) mode the panel uses only part of 0..1023 (about 64..968), so raw positions are **compressed and
  mirrored**; any on-screen control you want to be reachable in that mode (the Cancel button) has to be mapped back
  with the current numbers. `touch-calibrate` does this.
- Solving the four numbers from taps is a two-variable least squares per axis; see `tools/analysis/calibration-math-test.py`
  for a self-test that recovers known numbers from noisy synthetic taps.
- Desktop: open icons with a **double tap** (the desktop is in double-click mode); the panel button of an application opens
  it with a single tap.

## Tools used to investigate

`xinput test-xi2 --root` (touch begin/update/end with coordinates), `xev` (what applications really receive),
`tools/analysis/touchparse.py`, `touchpath.py`, `xevparse.py` (turn those logs into tables).
