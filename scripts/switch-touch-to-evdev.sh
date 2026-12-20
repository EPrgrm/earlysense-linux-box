#!/bin/sh
# Switch the touch screen to the evdev X driver and restart X. Rolls back automatically on failure.
LOG=/tmp/evdev-restart.log
C=/etc/X11/xorg.conf.d/99-calibration.conf
BAK=/etc/X11/xorg.conf.d/99-calibration.conf.libinput-bak
exec >$LOG 2>&1
say() { echo "$(date +%H:%M:%S) $*"; }

# Restarting X closes every program on the screen: close your applications first.
sudo -n true || { say NO_SUDO; echo ABORT; exit 1; }
[ -f $BAK ] || { say "no backup of the old config - abort"; echo ABORT; exit 1; }

wait_x() {  # wait until a NEW X session answers, up to 60 s
  i=0
  while [ $i -lt 30 ]; do
    sleep 2
    DISPLAY=:0 XAUTHORITY=/home/user/.Xauthority xinput list --short >/dev/null 2>&1 && return 0
    i=$((i+1))
  done
  return 1
}
restart_x() {
  sudo -n /etc/init.d/slimski restart
  sleep 6
  wait_x
}
touch_ok() { DISPLAY=:0 XAUTHORITY=/home/user/.Xauthority xinput list --short | grep -q -i penmount; }
driver() { grep -i 'PenMount' /var/log/Xorg.0.log | grep -i 'Using input driver' | tail -1; }

say "writing the evdev configuration"
sudo -n tee $C >/dev/null <<'EOF'
# Touch screen: use the evdev X driver (like the original EarlySense system) instead of libinput.
# Raw axes are 0..1023. Calibration is "min_x max_x min_y max_y"; min > max = axis inverted (panel is mounted rotated).
# Measured with xinput_calibrator on 2026-12-01 (scale 0..65535: 62320 2847 62012 4123) -> rescaled to 0..1023.
Section "InputClass"
	Identifier	"calibration"
	MatchProduct	"DIALOGUE INC PenMount USB"
	Driver		"evdev"
	Option		"Calibration"	"973 44 968 64"
	Option		"SwapAxes"	"0"
EndSection
EOF

say "restarting X"
if restart_x && touch_ok && driver | grep -q "'evdev'"; then
  say "OK: $(driver)"
  DISPLAY=:0 XAUTHORITY=/home/user/.Xauthority xinput list-props 'DIALOGUE INC PenMount USB' | grep -i -E 'Calibration|Axis|Swap|Device Node' | head -8
  say "desktop processes:"; ps -u user -o args | grep -E '[z]zzfm|[i]cewm-session|[c]onky' | cut -c1-60
  echo APPLIED
else
  say "FAILED (X up: $(DISPLAY=:0 XAUTHORITY=/home/user/.Xauthority xinput list --short >/dev/null 2>&1 && echo yes || echo no), touch: $(touch_ok && echo yes || echo no), driver: $(driver))"
  say "rolling back"
  sudo -n cp -f $BAK $C
  restart_x
  say "after rollback: touch $(touch_ok && echo present || echo MISSING); $(driver)"
  echo ROLLED_BACK
fi
