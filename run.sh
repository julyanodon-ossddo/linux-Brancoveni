#!/bin/bash
set -e
W=$HOME/brancoveni_build
mkdir -p $W/src $W/rootfs $W/iso/boot/grub
cd $W/src
wget -c https://cdn.kernel.org/pub/linux/kernel/v6.x/linux-6.6.62.tar.xz
wget -c https://busybox.net/downloads/busybox-1.36.1.tar.bz2
tar -xf linux-6.6.62.tar.xz
tar -xf busybox-1.36.1.tar.bz2
cd $W/src/linux-6.6.62
make defconfig && make -j2
cp arch/x86/boot/bzImage $W/iso/boot/vmlinuz
cd $W/src/busybox-1.36.1
make defconfig
sed -i "s/# CONFIG_STATIC.*/CONFIG_STATIC=y/" .config
sed -i "s/CONFIG_TC=y/# CONFIG_TC is not set/" .config
make -j2 && make CONFIG_PREFIX=$W/rootfs install
cd $W/rootfs
mkdir -p proc sys dev etc tmp root
chmod 1777 tmp
printf "#!/bin/sh\nmount -t proc none /proc\n" > init
printf "mount -t sysfs none /sys\n" >> init
printf "mount -t devtmpfs none /dev\n" >> init
printf "echo LINUX BRANCOVENI 1.0\n" >> init
printf "exec /bin/sh\n" >> init
chmod +x init
rm -f $W/rootfs.list
find . -print0 | cpio --null -ov -H newc | gzip > $W/iso/boot/initrd.img
printf "set timeout=5\nmenuentry Brancoveni -\t1{
\n" > $W/rootfs.list
printf "set timeout=5\nmenuentry Brancoveni {\n" > $W/rootfs.grub
printf "linux /boot/vmlinuz\ninitrd /boot/initrd.img\n}\n" >> $W/rootfs.grub
cp $W/rootfs.grub $W/iso/boot/grub/grub.cfg
grub-mkrescue -o $HOME/linux-brancoveni.iso $W/rootfs.iso
true
