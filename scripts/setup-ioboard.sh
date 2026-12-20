#!/bin/sh
set -e
cd /tmp
sed -i 's/\r$//' ioboard-init ioboard-init.initd
echo "== bytes (wd off, usb on)"
sh -c "printf '\\252\\007\\127\\200\\002\\000\\001\\212\\314'" | od -An -tx1
sh -c "printf '\\252\\007\\127\\001\\020\\001\\001\\032\\314'" | od -An -tx1
sudo -n install -m 0755 -o root -g root ioboard-init /usr/local/sbin/ioboard-init
sudo -n install -m 0755 -o root -g root ioboard-init.initd /etc/init.d/ioboard-init
sudo -n update-rc.d ioboard-init defaults
# retire the old watchdog-only script
sudo -n update-rc.d -f iowd-off remove
sudo -n rm -f /etc/init.d/iowd-off /usr/local/sbin/iowd-off
sudo -n sed -i 's#/usr/local/sbin/iowd-off#/usr/local/sbin/ioboard-init#' /etc/rc.local
echo "== rc.local"; grep -v '^#' /etc/rc.local
echo "== links"; ls -l /etc/rcS.d/*ioboard* /etc/rcS.d/*iowd* 2>&1
echo DONE
