#!/bin/sh
# Final preparation of the master image. DESTRUCTIVE for remote access: removes the authorized SSH keys,
# so run it last, as ONE root process (sudo sh finalize-golden.sh) with its log in /var/log (RAM).
# ORDER MATTERS: (1) install docs/helpers, (2) stop the writers (connman, ssh sessions stay), (3) delete every
# personal item, (4) THEN zero the free space, (5) power off. Zeroing before deleting leaves remnants (found the hard way).
sudo -n true || { echo "NO SUDO"; exit 1; }
cd /tmp
sed -i 's/\r$//' README-FIRST.md IO-BOARD.md 2>/dev/null

echo "== ssh helpers (the delivered system has SSH OFF; the buyer turns it on with: sudo enable-ssh)"
sed -i 's/\r$//' enable-ssh disable-ssh 2>/dev/null
sudo -n install -m 0755 -o root -g root /tmp/enable-ssh /usr/local/sbin/enable-ssh
sudo -n install -m 0755 -o root -g root /tmp/disable-ssh /usr/local/sbin/disable-ssh

echo "== docs (desktop folder 'Start Here' + system copy)"
SH="/home/user/Desktop/Start Here"
for f in README-FIRST.md README-FIRST.html IO-BOARD.md IO-BOARD.html; do
  [ -f /tmp/$f ] && sudo -n install -m 0644 -o user -g user /tmp/$f "$SH/$f"
done
sudo -n install -m 0644 -o root -g root /tmp/IO-BOARD.md /usr/share/doc/ioboard/README.md

echo "== temporary password (also rewrites /etc/shadow-, so the old hash is purged below)"
echo 'user:changeme' | sudo -n chpasswd

echo "== stop the services that rewrite their files, so nothing new lands after the wipe"
sudo -n sv down connman 2>/dev/null || true
sudo -n service connman stop 2>/dev/null || true
sudo -n pkill -x connmand 2>/dev/null || true
sudo -n pkill -x cmst 2>/dev/null || true
sleep 2

echo "== remove personal / session data"
sudo -n rm -f /etc/ssh/ssh_host_*
sudo -n sh -c ': > /etc/machine-id; rm -f /var/lib/dbus/machine-id'
sudo -n sh -c 'rm -rf /var/lib/connman/wifi_* /var/lib/connman/ethernet_* /var/lib/connman/*.tmp'
# network settings that remember the Wi-Fi name
sudo -n sh -c 'sed -i "s/^before_connect_service=.*/before_connect_service=/" /home/user/.config/cmst/cmst.conf 2>/dev/null'
sudo -n sh -c 'rm -f /etc/shadow- /etc/passwd- /etc/group- /etc/gshadow- /etc/subuid- /etc/subgid-'
sudo -n sh -c 'rm -f /root/.bash_history /root/.ssh/known_hosts; rm -rf /root/.cache'
sudo -n sh -c 'rm -rf /home/user/.cache /home/user/.xsession-errors* /home/user/.local/share/Trash /home/user/.sudo_as_admin_successful /home/user/.mozilla/firefox/*/cache2 /home/user/.Xauthority'
sudo -n sh -c ': > /home/user/.bash_history; rm -f /home/user/.ssh/known_hosts /home/user/.ssh/authorized_keys /home/user/boxdemo-report-*.txt /home/user/.boxdemo-test.tmp'
sudo -n sh -c 'rm -f /etc/slimski.local.conf.bak-golden /etc/fstab.bak-before-tmpfs'
sudo -n sh -c 'rm -f /home/user/.gtkrc-2.0.bak-before-touch /home/user/.gtkrc-2.0.mine.bak-before-touch /home/user/.icewm/toolbar.bak-before-boxdemo /home/user/.config/zzzfm/session.bak-before-dblclick'
sudo -n sh -c 'rm -f /home/user/.icewm/menu.bak-before-apps /home/user/.icewm/menu-applications.bak-stock /home/user/.config/box-touch-calibrated'
sudo -n sh -c 'rm -f /etc/X11/xorg.conf.d/99-calibration.conf.previous /etc/X11/xorg.conf.d/99-calibration.conf.libinput-bak'
sudo -n apt-get clean
sudo -n rm -rf /var/lib/apt/lists/* /var/cache/apt/archives/*.deb 2>/dev/null

echo "== SSH: keep the package, switch autostart OFF (this session stays alive until power-off)"
sudo -n rm -f /etc/runit/runsvdir/default/ssh
sudo -n update-rc.d ssh disable >/dev/null 2>&1
ls -l /etc/runit/runsvdir/default/ 2>&1 | grep -i ssh || echo "runit: no ssh link (good)"
ls /etc/rc2.d/ 2>/dev/null | grep -i ssh || echo "sysv: no S*ssh link in rc2.d (good)"

echo "== sync, then zero ALL free space LAST (this wipes the remnants of everything deleted above)"
sudo -n rm -f /tmp/* 2>/dev/null
sudo -n sync
sudo -n sh -c 'dd if=/dev/zero of=/zerofill bs=1M 2>&1 | tail -1; sync; rm -f /zerofill; sync'
df -h / | tail -1

echo "== remaining checks"
ls /etc/ssh/ssh_host_* 2>&1 | head -2
ls -A /home/user/.ssh 2>&1
ls /var/lib/connman
echo "READY - powering off in 5 s through the I/O board (journal committed first)"
sudo -n sh -c '( sleep 5; sync; echo 1 > /proc/sys/kernel/sysrq; echo s > /proc/sysrq-trigger; sleep 2; echo u > /proc/sysrq-trigger; sleep 2; stty -F /dev/ttyS2 57600 cs8 -cstopb; printf "\252\007\127\001\015\043\001\071\314" > /dev/ttyS2 ) >/dev/null 2>&1 &'
