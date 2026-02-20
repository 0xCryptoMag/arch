#!/bin/bash

# $1 = wifi device
# $2 = wifi password

# ------------------------------------------------------------------------------
# This script can be retrieved after booting into the live environment by
# running:
# 
# curl -L https://raw.githubusercontent.com/0xCryptoMag/arch/main/install.sh
# chmod +x install.sh
# 
# Then you can run it with:
# 
# ./install.sh <wifi_ssid> <wifi_password>
# 
# ------------------------------------------------------------------------------

# Connect to the internet
if [[ -z "$1" || -z "$2" ]]; then
	echo "Usage: $0 <wifi_ssid> <wifi_password>" >&2
	exit 1
fi
if ! iwctl --passphrase "$2" station wlan0 connect "$1"; then
	echo "Failed to connect to WiFi. Check SSID and password." >&2
	exit 1
fi

# Set the timezone to America/New_York
timedatectl set-timezone America/New_York

# Create the partitions
# 1GB boot partition
# 8 GB swap partition
# 100% remaining space for root partition
# -s = silent mode
parted -s /dev/nvme0n1 -- mklabel gpt
parted -s /dev/nvme0n1 -- mkpart root ext4 1GB -8GB
parted -s /dev/nvme0n1 -- mkpart swap linux-swap -8GB 100%
parted -s /dev/nvme0n1 -- mkpart ESP fat32 1MB 1GB
parted -s /dev/nvme0n1 -- set 3 esp on

# Format the partitions
# -F = force mode
mkfs.ext4 -F -L arch /dev/nvme0n1p1
mkswap -f -L swap /dev/nvme0n1p2
mkfs.fat -F 32 -n boot /dev/nvme0n1p3

# Mount the partitions
mount /dev/nvme0n1p1 /mnt
swapon /dev/nvme0n1p2
mount --mkdir /dev/nvme0n1p3 /mnt/boot

# Install the base system
pacstrap -K /mnt base linux linux-firmware intel-ucode iwd sudo nano

# Generate the fstab
genfstab -U /mnt >> /mnt/etc/fstab

# Chroot into the new system
arch-chroot /mnt

# Set temporary root password
echo "root:password" | chpasswd

# Install bootloader / boot manager
bootctl install

# Configure bootloader
cat > /boot/loader/loader.conf << 'EOF'
default arch.conf
timeout 4
console-mode max
editor no
EOF

cat > /boot/loader/entries/arch.conf << EOF
title   Arch Linux
linux   /vmlinuz-linux
initrd  /initramfs-linux.img
options root=UUID=$(blkid -s UUID -o value /dev/nvme0n1p1) rw
EOF

cat > /boot/loader/entries/arch-fallback.conf << EOF
title   Arch Linux (fallback initramfs)
linux   /vmlinuz-linux
initrd  /initramfs-linux-fallback.img
options root=UUID=$(blkid -s UUID -o value /dev/nvme0n1p1) rw
EOF

# Exit and reboot
exit
reboot