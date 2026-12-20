#!/bin/sh
set -e
export DISPLAY=:0
# 1) apply 800x600 right now
xrandr --output LVDS1 --mode 800x600 --fb 800x600
xrandr | head -3
# 2) persist in the desktop session startup (runs at every login)
F="$HOME/.desktop-session/startup"
if ! grep -q 'LVDS1 --mode 800x600' "$F"; then
  printf '\n## EarlySense panel is 800x600: keep the X screen the same size\nxrandr --output LVDS1 --mode 800x600 --fb 800x600 &\n' >> "$F"
fi
grep -n 'LVDS1' "$F"
# 3) touch calibration tool
sudo apt-get install -y xinput-calibrator
which xinput_calibrator
echo DONE
