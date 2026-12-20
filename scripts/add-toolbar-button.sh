#!/bin/sh
export DISPLAY=:0 XAUTHORITY=/home/user/.Xauthority
F=/home/user/.icewm/toolbar
if ! grep -q 'Box Demo' $F; then
  sed -i '/^### Commonly used applications/a prog "Box Demo" /home/user/.local/share/icons/boxdemo.png python3 /usr/local/bin/boxdemo' $F
fi
grep -n -B1 -A1 'Box Demo' $F
icewm --restart >/dev/null 2>&1 &
sleep 5
wmctrl -k on; sleep 1
scrot -o /tmp/t1.png
echo shot_ok
