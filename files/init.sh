#!/bin/sh
set -e

mount -t tmpfs none /tmp
mount -t proc none /proc
mount -t sysfs none /sys
mount -t devtmpfs none /dev

rootfs_path=rootfs.squashfs
iso_mnt=/mnt/iso

find_and_mount_rootfs() {
	for dev in /dev/sr* /dev/sd* /dev/vd*; do
		[ -b "$dev" ] || continue

		mkdir -p "$iso_mnt"
		if mount -t auto -o ro "$dev" "$iso_mnt" 2>/dev/null; then
			if [ -f "$iso_mnt/$rootfs_path" ]; then
				return 0
			fi
			umount "$iso_mnt" 2>/dev/null || true
		fi
		rm -rf "$iso_mnt"
	done

	return 1
}

if ! find_and_mount_rootfs; then
	exec /bin/sh
fi

mkdir -p /mnt/rootfs
if ! mount -t squashfs -o loop,ro "$iso_mnt/$rootfs_path" /mnt/rootfs; then
	exec /bin/sh
fi

umount "$iso_mnt" 2>/dev/null || true
mount --move /tmp /mnt/rootfs/tmp
mount --move /proc /mnt/rootfs/proc
mount --move /sys /mnt/rootfs/sys
mount --move /dev /mnt/rootfs/dev
exec switch_root /mnt/rootfs /sbin/init
