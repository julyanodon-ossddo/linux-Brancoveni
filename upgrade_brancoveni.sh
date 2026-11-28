#!/bin/bash
set -e

W="$HOME/brancoveni_build"
cd "$W/rootfs"

mkdir -p usr/share/udhcpc etc/network

# 1. Script DHCP pentru configurare automata a retelei (IP + DNS)
cat << 'INNER' > "$W/rootfs/usr/share/udhcpc/default.script"
#!/bin/sh
case "$1" in
    deconfig)
        ip addr flush dev "$interface"
        ;;
    bound|renew)
        ip addr add "$ip/$mask" dev "$interface"
        [ -n "$router" ] && ip route add default via "$router" dev "$interface"
        echo "" > /etc/resolv.conf
        for i in $dns; do
            echo "nameserver $i" >> /etc/resolv.conf
        done
        ;;
esac
INNER
chmod +x "$W/rootfs/usr/share/udhcpc/default.script"

# 2. Configurare /etc/os-release si profil shell profesional
cat << 'INNER' > "$W/rootfs/etc/os-release"
NAME="Linux Brancoveni"
VERSION="1.1 Pro"
ID=brancoveni
PRETTY_NAME="Linux Brancoveni 1.1 Pro"
INNER

cat << 'INNER' > "$W/rootfs/etc/profile"
export PATH=/bin:/sbin:/usr/bin:/usr/sbin
export PS1='\033[1;36m[root@brancoveni \W]# \033[0m'
alias ll='ls -la --color=auto'
alias sysinfo='uname -a && free -m && df -h'
INNER

# 3. Noul /init cu tty complet, retea automata si banner ASCII
cat << 'INNER' > "$W/rootfs/init"
#!/bin/sh
mount -t proc none /proc
mount -t sysfs none /sys
mount -t devtmpfs none /dev
mkdir -p /dev/pts
mount -t devpts devpts /dev/pts

hostname brancoveni

# Pornire interfata de retea si solicitare IP prin DHCP
ip link set lo up
if ip link show eth0 >/dev/null 2>&1; then
    ip link set eth0 up
    udhcpc -i eth0 -s /usr/share/udhcpc/default.script -q -n >/dev/null 2>&1 &
fi

clear
echo -e "\033[1;36m"
echo "  ____  ____      _    _   _  ____ _____     _______ _   _ ___ "
echo " | __ )|  _ \    / \  | \ | |/ ___/ _ \ \   / / ____| \ | |_ _|"
echo " |  _ \| |_) |  / _ \ |  \| | |  | | | \ \ / /|  _| |  \| || | "
echo " | |_) |  _ <  / ___ \| |\  | |__| |_| |\ V / | |___| |\  || | "
echo " |____/|_| \_\/_/   \_\_| \_|\____\___/  \_/  |_____|_| \_|___|"
echo -e "\033[0m"
echo "  Sistem de Operare Construit de la Zero  •  Versiunea 1.1 Pro"
echo "  Kernel: $(uname -r)  |  Arhitectura: $(uname -m)"
echo "  Comenzi rapide: 'sysinfo' (resurse) | 'ip a' (retea) | 'poweroff' (oprire)"
echo "========================================================================"
echo ""

exec setsid cttyhack /bin/sh -l
INNER
chmod +x "$W/rootfs/init"

# 4. Impachetare initrd si regenerare ISO curat (quiet boot)
find . -print0 | cpio --null -ov -H newc | gzip > "$W/iso/boot/initrd.img"

cat << 'INNER' > "$W/iso/boot/grub/grub.cfg"
set timeout=3
set default=0

menuentry "Linux Brancoveni 1.1 Pro (Live)" {
    linux /boot/vmlinuz quiet loglevel=3
    initrd /boot/initrd.img
}
INNER

grub-mkrescue -o "$HOME/linux-brancoveni.iso" "$W/iso"
echo "GATA! Linux Brancoveni 1.1 Pro a fost actualizat!"
