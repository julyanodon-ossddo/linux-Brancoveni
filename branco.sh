#!/bin/bash
set -e

if [ "$EUID" -ne 0 ]; then
    echo "Ruleaza cu sudo: sudo /home/i/branco.sh"
    exit 1
fi

REAL_USER=${SUDO_USER:-$USER}
USER_HOME=$(eval echo "~$REAL_USER")
W="$USER_HOME/brancoveni_build"

rm -rf "$W/rootfs" "$W/iso"
mkdir -p "$W/rootfs" "$W/iso/boot/grub"

# Folosim kernelul deja compilat
cp "$USER_HOME/vmlinuz-gata" "$W/iso/boot/vmlinuz"

echo "[1/4] Integrare mediu complet (Xorg + JWM + PCManFM + Mousepad + Dillo + Wi-Fi)..."
cd "$W/rootfs"
D3="https://dl-cdn."
D4="alpinelinux.org/alpine/v3.20/releases/x86_64/"
F2="alpine-minirootfs-3.20.3-x86_64.tar.gz"
wget -c "${D3}${D4}${F2}" -O "$F2"
tar -xzf "$F2"
rm -f "$F2"

cp /etc/resolv.conf "$W/rootfs/etc/resolv.conf"

chroot "$W/rootfs" /bin/sh -c "
apk update
apk add --no-cache \
    xorg-server xf86-video-vesa xf86-video-fbdev xf86-input-libinput \
    xinit jwm xterm dillo pcmanfm mousepad feh adwaita-icon-theme ttf-dejavu \
    wpa_supplicant wireless-tools iproute2 dhcpcd tzdata \
    e2fsprogs parted util-linux grub grub-bios bash
ln -sf /usr/share/zoneinfo/Europe/Bucharest /etc/localtime
echo 'Europe/Bucharest' > /etc/timezone
"

echo "[2/4] Copiere firmware Wi-Fi..."
mkdir -p "$W/rootfs/lib/firmware"
cp -rn /lib/firmware/iwlwifi* "$W/rootfs/lib/firmware/" 2>/dev/null || true
cp -rn /lib/firmware/brcm "$W/rootfs/lib/firmware/" 2>/dev/null || true
cp -rn /lib/firmware/ath9k* "$W/rootfs/lib/firmware/" 2>/dev/null || true
cp -rn /lib/firmware/rtlwifi "$W/rootfs/lib/firmware/" 2>/dev/null || true

echo "[3/4] Configurare unelte Brancoveni, Wallpaper si Meniu..."

# A. Utilitar Wi-Fi
cat << 'WIFIEOF' > "$W/rootfs/usr/bin/brancoveni-wifi"
#!/bin/sh
if [ $# -lt 2 ]; then
    echo "Utilizare: brancoveni-wifi \"Nume_WiFi\" \"Parola\""
    iwconfig 2>/dev/null | grep "IEEE 802.11"
    exit 1
fi
IFACE=$(iw dev 2>/dev/null | awk '$1=="Interface"{print $2}' | head -n1)
[ -z "$IFACE" ] && IFACE="wlan0"
ip link set "$IFACE" up
wpa_passphrase "$1" "$2" > /etc/wpa_supplicant.conf
killall wpa_supplicant 2>/dev/null || true
wpa_supplicant -B -i "$IFACE" -c /etc/wpa_supplicant.conf
dhcpcd "$IFACE"
WIFIEOF
chmod +x "$W/rootfs/usr/bin/brancoveni-wifi"

# B. Instalator HDD / SSD
cat << 'INSTEOF' > "$W/rootfs/usr/bin/brancoveni-install"
#!/bin/bash
set -e
echo "======================================================"
echo "       INSTALATOR LINUX BRANCOVENI PE HDD / SSD       "
echo "======================================================"
lsblk -d -o NAME,SIZE,MODEL
echo ""
read -p "Introdu numele discului tinta (ex: sda sau nvme0n1): " DISK
DEV="/dev/$DISK"
[ ! -b "$DEV" ] && echo "Discul $DEV nu exista!" && exit 1
read -p "ATENTIE! Datele de pe $DEV vor fi sterse! Continui? (da/nu): " CONFIRM
[ "$CONFIRM" != "da" ] && exit 0

parted -s "$DEV" mklabel msdos
parted -s "$DEV" mkpart primary ext4 1MiB 100%
parted -s "$DEV" set 1 boot on
PART="${DEV}1"
[[ "$DEV" == *"nvme"* ]] && PART="${DEV}p1"
sleep 2
mkfs.ext4 -F "$PART"

mkdir -p /mnt/target
mount "$PART" /mnt/target
cp -a /bin /etc /home /lib /root /sbin /usr /var /mnt/target 2>/dev/null || true
mkdir -p /mnt/target/{proc,sys,dev,run,tmp,boot/grub}
chmod 1777 /mnt/target/tmp
cp /init /mnt/target/init
chmod +x /mnt/target/init
[ -f /boot/vmlinuz ] && cp /boot/vmlinuz /mnt/target/boot/vmlinuz

grub-install --boot-directory=/mnt/target/boot "$DEV"
cat << 'GRUBEOF' > /mnt/target/boot/grub/grub.cfg
set timeout=3
set default=0
menuentry "Linux Brancoveni 2.0 (Instalat)" {
    linux /boot/vmlinuz root=/dev/sda1 rw quiet
}
GRUBEOF
sed -i "s|/dev/sda1|$PART|g" /mnt/target/boot/grub/grub.cfg
umount /mnt/target
echo "INSTALARE COMPLETA! Scoate stick-ul si da reboot."
read -p "Apasa Enter..."
INSTEOF
chmod +x "$W/rootfs/usr/bin/brancoveni-install"

# C. Wallpaper implicit Brancoveni (daca ai o imagine proprie pe Desktop numita wallpaper.jpg, o foloseste pe aceea!)
mkdir -p "$W/rootfs/usr/share/wallpapers"
if [ -f "$USER_HOME/Desktop/wallpaper.jpg" ]; then
    cp "$USER_HOME/Desktop/wallpaper.jpg" "$W/rootfs/usr/share/wallpapers/brancoveni.jpg"
elif [ -f "$USER_HOME/Desktop/wallpaper.png" ]; then
    cp "$USER_HOME/Desktop/wallpaper.png" "$W/rootfs/usr/share/wallpapers/brancoveni.jpg"
fi

# D. Configurare JWM (Bara pe toata latimea, meniu complet)
cat << 'JWMEOF' > "$W/rootfs/root/.jwmrc"
<?xml version="1.0"?>
<JWM>
    <RootMenu onroot="123">
        <Program label="Manager Fisiere">pcmanfm</Program>
        <Program label="Browser Web (Dillo)">dillo https://duckduckgo.com</Program>
        <Program label="Editor Text (Mousepad)">mousepad</Program>
        <Program label="Terminal">xterm -fa 'DejaVu Sans Mono' -fs 11</Program>
        <Separator/>
        <Program label="Instaleaza pe HDD/SSD">xterm -e brancoveni-install</Program>
        <Separator/>
        <Restart label="Reporneste Interfata"/>
        <Exit label="Oprire Sistem" confirm="false"/>
    </RootMenu>
    <Tray x="0" y="0" width="0" height="30" autohide="off">
        <TrayButton label="Brancoveni">root:1</TrayButton>
        <TrayButton label="Fisiere">exec:pcmanfm</TrayButton>
        <TrayButton label="Browser">exec:dillo https://duckduckgo.com</TrayButton>
        <TrayButton label="Terminal">exec:xterm -fa 'DejaVu Sans Mono' -fs 11</TrayButton>
        <TaskList maxwidth="250"/>
        <Dock/>
        <Clock format="%H:%M"/>
    </Tray>
    <WindowStyle>
        <Font>DejaVu Sans-10</Font>
        <Width>3</Width>
        <Height>22</Height>
        <Active><Foreground>#ffffff</Foreground><Background>#1e4d8c</Background></Active>
        <Foreground>#cccccc</Foreground>
        <Background>#333333</Background>
    </WindowStyle>
    <Desktops width="2" height="1">
        <Background type="solid">#162436</Background>
    </Desktops>
</JWM>
JWMEOF

cat << 'XINITEOF' > "$W/rootfs/root/.xinitrc"
[ -f /usr/share/wallpapers/brancoveni.jpg ] && feh --bg-scale /usr/share/wallpapers/brancoveni.jpg &
exec jwm
XINITEOF

# E. Script init
cat << 'INITEOF' > "$W/rootfs/init"
#!/bin/sh
mount -t proc none /proc
mount -t sysfs none /sys
mount -t devtmpfs none /dev
mkdir -p /dev/pts /run /tmp
mount -t devpts none /dev/pts
mount -t tmpfs none /run
chmod 1777 /tmp

echo "linux-brancoveni" > /etc/hostname
hostname -F /etc/hostname
echo /sbin/mdev > /proc/sys/kernel/hotplug
mdev -s

ip link set lo up
if ip link show eth0 >/dev/null 2>&1; then
    ip link set eth0 up
    dhcpcd -b eth0 >/dev/null 2>&1 &
fi

mkdir -p /boot
mount -o ro /dev/sr0 /mnt 2>/dev/null && cp /mnt/boot/vmlinuz /boot/vmlinuz 2>/dev/null && umount /mnt 2>/dev/null || true

export HOME=/root
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin

startx || exec setsid cttyhack /bin/sh
exec setsid cttyhack /bin/sh
INITEOF
chmod +x "$W/rootfs/init"
ln -sf /init "$W/rootfs/sbin/init"

echo "[4/4] Generare ISO final..."
cd "$W/rootfs"
find . -print0 | cpio --null -ov -H newc | gzip -6 > "$W/iso/boot/initrd.img"

cat << 'GRUBEOF' > "$W/iso/boot/grub/grub.cfg"
set timeout=3
set default=0
menuentry "Linux Brancoveni 2.0 (Interfata Grafica)" {
    linux /boot/vmlinuz quiet loglevel=3
    initrd /boot/initrd.img
}
GRUBEOF

grub-mkrescue -o "$USER_HOME/linux-brancoveni.iso" "$W/iso"
chown "$REAL_USER:$REAL_USER" "$USER_HOME/linux-brancoveni.iso"
echo "GATA! ISO final creat la: $USER_HOME/linux-brancoveni.iso"
