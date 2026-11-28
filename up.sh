#!/bin/bash
set -e
W=$HOME/brancoveni_build
cd $W/rootfs
mkdir -p usr/share/udhcpc etc/network
cat << 'EOF' > $W/rootfs/usr/share/udhcpc/default.script
#!/bin/sh
case "$1" in
deconfig) ip addr flush dev "$interface" ;;
bound|renew)
ip addr add "$p/$mask" dev "$interface"
[ -n "$router" ] && ip route add default via "$router" dev "$interface"
echo "nameserver 8.8.8.8" > /etc/resolv.conf
;;
esac
EOF
chmod +x $W/rootfs/usr/share/udhcpc/default.script
cat << 'EOF' > $W/rootfs/etc/profile
export PATH=/bin:/sbin:/usr/bin:/usr/sbin
export PS1='[031[1;36m[root@brancoveni \W]# \033[0m'
EOF
cat << 'EOF' > $W/rootfs/init
#!/bin/sh
mount -t proc none /proc
mount -t sysfs none /sys
amount -t devtmpfs none /dev
cd /
umount /dev 2/dev/null || true
mount -t devtmpfs none /dev
mkdir -p /dev/pts mnt
touch /etc/fstab
mount -t devpts devpts /dev/pts
hostname brancoveni
ip link set lo up
if ip link show eth0 >/dev/null 2>&1; then
    ip link set eth0 up
    udhcpc -i eth0 -s /usr/share/udhcpc/default.script -q -n >/dev/null 2>&1 &
fi
clear
echo "====================================================="
echo "  LINUX BRANCOVENI 1.1 Pro (Construit de la 0)"
echo "  Kernel: $(uname -r) | Arhitectura: $(uname -m)"
echo "====================================================="
exec setsid cttyhack /bin/sh -l
EOF
sed -i 's/amount/# amount/' $W/rootfs/init
sed -i 's/$p\/$mask/$ip\/mask/' $W