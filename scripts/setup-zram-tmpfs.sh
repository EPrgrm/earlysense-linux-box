#!/bin/sh
set -e
S="sudo -n"
echo "== lz4 available?"; cat /sys/block/zram0/comp_algorithm 2>/dev/null || true

# ---------- zram swap ----------
$S tee /etc/default/zramswap >/dev/null <<'EOF'
# zram compressed swap in RAM (no writes to the CF card)
ALGO=lz4
PERCENT=50
PRIORITY=100
EOF

$S tee /etc/init.d/zramswap >/dev/null <<'EOF'
#!/bin/sh
### BEGIN INIT INFO
# Provides:          zramswap
# Required-Start:    $local_fs
# Required-Stop:
# Default-Start:     S 2 3 4 5
# Default-Stop:      0 1 6
# Short-Description: Compressed swap in RAM (zram-tools)
### END INIT INFO
case "$1" in
  start)   /usr/sbin/zramswap start ;;
  stop)    /usr/sbin/zramswap stop ;;
  restart|force-reload) /usr/sbin/zramswap stop; /usr/sbin/zramswap start ;;
  status)  swapon --show ;;
  *) echo "Usage: $0 {start|stop|restart|status}"; exit 1 ;;
esac
exit 0
EOF
$S chmod 755 /etc/init.d/zramswap
$S update-rc.d zramswap defaults

$S tee /etc/sysctl.d/99-zram.conf >/dev/null <<'EOF'
vm.swappiness=100
vm.page-cluster=0
EOF

# ---------- /var/log skeleton for tmpfs ----------
$S tee /etc/init.d/varlog-skel >/dev/null <<'EOF'
#!/bin/sh
### BEGIN INIT INFO
# Provides:          varlog-skel
# Required-Start:    $local_fs
# Required-Stop:
# X-Start-Before:    rsyslog syslog-ng cups chrony samba smbd nmbd
# Default-Start:     S
# Default-Stop:
# Short-Description: Recreate the /var/log directory tree (it lives on tmpfs)
### END INIT INFO
case "$1" in
  start)
    mkdir -p /var/log/apt /var/log/cups /var/log/fsck /var/log/live \
             /var/log/partimage /var/log/runit /var/log/samba
    mkdir -p /var/log/chrony
    chown _chrony:_chrony /var/log/chrony 2>/dev/null || true
    chmod 750 /var/log/chrony
    mkdir -p /var/log/private && chmod 700 /var/log/private
    ;;
esac
exit 0
EOF
$S chmod 755 /etc/init.d/varlog-skel
$S update-rc.d varlog-skel defaults

# ---------- fstab: tmpfs for /tmp and /var/log ----------
$S cp -n /etc/fstab /etc/fstab.bak-before-tmpfs
if ! grep -q '^tmpfs /tmp ' /etc/fstab; then
  printf 'tmpfs /tmp tmpfs defaults,noatime,nosuid,nodev,mode=1777,size=128m 0 0\n' | $S tee -a /etc/fstab >/dev/null
fi
if ! grep -q '^tmpfs /var/log ' /etc/fstab; then
  printf 'tmpfs /var/log tmpfs defaults,noatime,nosuid,nodev,mode=0755,size=32m 0 0\n' | $S tee -a /etc/fstab >/dev/null
fi
echo "== fstab"; cat /etc/fstab

# ---------- start zram now to verify ----------
$S /usr/sbin/zramswap stop 2>/dev/null || true
$S /usr/sbin/zramswap start
echo "== swap"; swapon --show; free -m
echo "== sysctl"; $S sysctl -p /etc/sysctl.d/99-zram.conf
echo "== rc links"; ls /etc/rcS.d/*zramswap /etc/rcS.d/*varlog-skel
echo DONE
