#!/bin/sh
export DISPLAY=:0 XAUTHORITY=/home/user/.Xauthority
cd /tmp
sed -i 's/\r$//' touch-calibrate touch-save-calibration
sudo -n true || { echo NO_SUDO; exit 1; }
[ "$(pgrep -fc '[m]otorctl|[o]hadctl')" = "0" ] || { echo "a motor app is running - abort"; exit 1; }
python3 -m py_compile touch-calibrate 2>&1 && echo SYNTAX_OK; rm -rf /tmp/__pycache__

echo "== install"
sudo -n install -m 0755 -o root -g root touch-calibrate /usr/local/bin/touch-calibrate
sudo -n install -m 0755 -o root -g root touch-save-calibration /usr/local/sbin/touch-save-calibration
printf '%%users ALL=(root) NOPASSWD: /usr/local/sbin/touch-save-calibration *\n' > /tmp/touch-calibrate-sudoers
sudo -n visudo -c -f /tmp/touch-calibrate-sudoers && sudo -n install -m 0440 -o root -g root /tmp/touch-calibrate-sudoers /etc/sudoers.d/touch-calibrate
sudo -n visudo -c 2>&1 | tail -3

cat > /tmp/touch-calibrate.desktop <<'EOF'
[Desktop Entry]
Type=Application
Name=Calibrate Touch
Comment=4-point calibration of the touch screen
Exec=python3 /usr/local/bin/touch-calibrate
Icon=input-tablet
Terminal=false
Categories=Utility;System;Settings;
EOF
sudo -n install -m 0644 -o root -g root /tmp/touch-calibrate.desktop /usr/share/applications/touch-calibrate.desktop

echo "== first-start hook in the desktop session"
S=/home/user/.desktop-session/startup
if ! grep -q 'touch-calibrate' $S; then
  printf '\n## first start of a new unit: calibrate the touch screen once (flag: ~/.config/box-touch-calibrated)\n[ -f "$HOME/.config/box-touch-calibrated" ] || (sleep 10; python3 /usr/local/bin/touch-calibrate --first-run) &\n' >> $S
fi
tail -4 $S

echo "== current calibration property"
xinput list-props 'DIALOGUE INC PenMount USB' | grep -i 'Axis Calibration'
echo "== flag: $(ls ~/.config/box-touch-calibrated 2>&1)"
echo DONE
