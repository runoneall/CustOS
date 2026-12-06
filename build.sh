#!/usr/bin/env bash
set -e

#setup
sudo apt update
sudo apt install -y \
	build-essential libncurses-dev bison flex libssl-dev libelf-dev bc \
	cpio xorriso mtools dosfstools grub-pc-bin grub-efi-amd64-bin squashfs-tools \
	kmod wget
rm -rf build
mkdir build
cd build
wget https://raw.githubusercontent.com/torvalds/linux/refs/heads/master/scripts/config -O config
chmod +x config
config=$(pwd)/config

#kernel
wget https://cdn.kernel.org/pub/linux/kernel/v6.x/linux-6.18.67.tar.xz -O kernel.tar.xz
mkdir kernel
tar -xf kernel.tar.xz -C kernel --strip-components=1
cd kernel
make x86_64_defconfig
$config --enable CONFIG_USB_UAS
$config --enable CONFIG_EXFAT_FS
$config --enable CONFIG_SQUASHFS
make olddefconfig
make -j$(nproc)
cp arch/x86/boot/bzImage vmlinuz
mkdir module
make modules_install INSTALL_MOD_PATH=module INSTALL_MOD_STRIP=1
cd ..

#initramfs
wget https://busybox.net/downloads/busybox-1.38.0.tar.bz2 -O initramfs.tar.bz2
mkdir initramfs
tar -xf initramfs.tar.bz2 -C initramfs --strip-components=1
cd initramfs
make allnoconfig
$config --enable CONFIG_STATIC
$config --enable CONFIG_MOUNT
$config --enable CONFIG_UMOUNT
$config --enable CONFIG_FEATURE_MOUNT_LOOP
$config --enable CONFIG_FEATURE_MOUNT_LOOP_CREATE
$config --enable CONFIG_SWITCH_ROOT
$config --enable CONFIG_MKDIR
$config --enable CONFIG_RM
$config --enable CONFIG_ASH
$config --enable CONFIG_ASH_TEST
yes "" | make oldconfig
make -j$(nproc)
make install
cd _install
mkdir {tmp,proc,sys,dev,mnt}
cp ../../../files/init.sh init
find . -print0 | cpio --null -ov --format=newc --owner=0:0 | gzip -9 >../initramfs.cpio.gz
cd ../..

#rootfs
wget https://busybox.net/downloads/busybox-1.38.0.tar.bz2 -O rootfs.tar.bz2
mkdir rootfs
tar -xf rootfs.tar.bz2 -C rootfs --strip-components=1
cd rootfs
make defconfig
$config --enable CONFIG_STATIC
yes "" | make oldconfig
make -j$(nproc)
make install
cd _install
mkdir {tmp,proc,sys,dev,mnt,etc,lib,root}
if [ -d ../../kernel/module/lib/modules ]; then
	cp -r ../../kernel/module/lib/modules lib
fi
mkdir etc/init.d
cp ../../../files/rcS.sh etc/init.d/rcS
cp ../../../files/inittab.txt etc/inittab
cp ../../../files/passwd.txt etc/passwd
cp ../../../files/shadow.txt etc/shadow
chmod 640 etc/shadow
mksquashfs . ../rootfs.squashfs -comp gzip -noappend -all-root
cd ../..

#iso
mkdir iso
cd iso
mkdir boot
mkdir boot/grub
cp ../../files/grub.cfg boot/grub
cp ../kernel/vmlinuz boot
cp ../initramfs/initramfs.cpio.gz boot
cp ../rootfs/rootfs.squashfs .
cd ..
grub-mkrescue -o dist.iso iso
