#!/bin/sh
# Adds entries for your own programs to the top of the icewm menu (~/.icewm/menu).
M=/home/user/.icewm/menu
cp -n $M $M.bak-before-apps
if ! grep -q 'Box Demo' $M; then
  {
    echo 'prog "Box Demo" /home/user/.local/share/icons/boxdemo.png python3 /usr/local/bin/boxdemo'
    echo 'prog "Calibrate Touch" /usr/share/pixmaps/xinput_calibrator.svg python3 /usr/local/bin/touch-calibrate'
    echo 'separator'
    cat $M.bak-before-apps
  } > $M
fi
head -6 $M
touch $M    # let icewm notice the change