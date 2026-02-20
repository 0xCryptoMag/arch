#!/bin/bash

# ------------------------------------------------------------------------------
# This script can be retrieved after booting into the live environment by
# running:
# 
# iwctl --passphrase <wifi_password> station <wifi_device> connect <wifi_ssid>
# 
# You can find your device with `iwctl station list`
# You can find a list of ssids with `iwctl station <device> get-networks`
# 
# curl -O https://raw.githubusercontent.com/0xCryptoMag/arch/main/install.sh
# chmod +x install.sh
# 
# Then you can run it with:
# 
# ./install.sh
# 
# ------------------------------------------------------------------------------

# Set the keyboard layout to US
loadkeys us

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

# Ensure partition nodes exist before mkfs/mount
partprobe /dev/nvme0n1
sleep 1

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

# Run post-install steps inside the new system (chroot)
ROOT_UUID=$(blkid -s UUID -o value /dev/nvme0n1p1)
arch-chroot /mnt /bin/bash -e << CHROOT_EOF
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
options root=UUID=$ROOT_UUID rw
EOF

cat > /boot/loader/entries/arch-fallback.conf << EOF
title   Arch Linux (fallback initramfs)
linux   /vmlinuz-linux
initrd  /initramfs-linux-fallback.img
options root=UUID=$ROOT_UUID rw
EOF
CHROOT_EOF

reboot