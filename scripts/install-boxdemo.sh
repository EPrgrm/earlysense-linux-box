#!/bin/sh
set -e
cd /tmp
sudo -n true || { echo "NO SUDO"; exit 1; }

echo "== python3-tk"
sudo -n apt-get install -y python3-tk 2>&1 | tail -3
python3 -c 'import tkinter; print("tkinter", tkinter.TkVersion)'

echo "== sudoers rule (checked with visudo first)"
visudo -c -f /tmp/ioboard-sudoers 2>&1 || sudo -n visudo -c -f /tmp/ioboard-sudoers
sudo -n install -m 0440 -o root -g root /tmp/ioboard-sudoers /etc/sudoers.d/ioboard
sudo -n visudo -c 2>&1 | tail -2

echo "== program + launcher"
sudo -n install -m 0755 -o root -g root /tmp/boxdemo.py /usr/local/bin/boxdemo
sudo -n install -m 0644 -o root -g root /tmp/boxdemo.desktop /usr/share/applications/boxdemo.desktop
ls -l /usr/local/bin/boxdemo /usr/share/applications/boxdemo.desktop
echo "== sudo rule listed for the user"
sudo -n -l | grep -i ioboard | head -2
echo DONE
