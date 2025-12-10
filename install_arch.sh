#!/usr/bin/env bash
set -euo pipefail

# ================= НАСТРОЙКИ =================
DISK="/dev/nvme0n1"           # ДИСК (БУДЕТ СТЁРТ)
TIMEZONE="Asia/Bishkek"
DEFAULT_USERNAME="onii77chan"
# ============================================

EFI_PART="${DISK}p1"
SWAP_PART="${DISK}p2"
ROOT_PART="${DISK}p3"
HOME_PART="${DISK}p4"

echo "⚠️  ВНИМАНИЕ!"
echo "ВЕСЬ ДИСК ${DISK} БУДЕТ ПОЛНОСТЬЮ УДАЛЁН!"
read -rp "Продолжить? [yes/NO]: " ANSWER
[[ "${ANSWER,,}" == "yes" ]] || exit 1

# Проверки
[[ $EUID -eq 0 ]] || { echo "Запусти от root"; exit 1; }
[[ -d /sys/firmware/efi ]] || { echo "UEFI не обнаружен"; exit 1; }

echo ">>> Включаем NTP"
timedatectl set-ntp true
timedatectl set-timezone "$TIMEZONE"

echo ">>> Очищаем диск и создаём GPT"
swapoff -a || true
umount -R /mnt 2>/dev/null || true

parted -s "$DISK" mklabel gpt
parted -s "$DISK" \
  mkpart EFI fat32 1MiB 513MiB \
  mkpart swap linux-swap 513MiB 8705MiB \
  mkpart root ext4 8705MiB 258.5GiB \
  mkpart home ext4 258.5GiB 100%
parted -s "$DISK" set 1 esp on

echo ">>> Форматируем разделы"
mkfs.fat -F32 "$EFI_PART"
mkswap "$SWAP_PART"
mkfs.ext4 "$ROOT_PART"
mkfs.ext4 "$HOME_PART"
swapon "$SWAP_PART"

echo ">>> Монтируем"
mount "$ROOT_PART" /mnt
mkdir -p /mnt/boot/efi /mnt/home
mount "$EFI_PART" /mnt/boot/efi
mount "$HOME_PART" /mnt/home

echo ">>> Зеркала (Switzerland + Germany)"
cat >/etc/pacman.d/mirrorlist <<'EOF'
Server = https://mirror.init7.net/archlinux/$repo/os/$arch
Server = https://mirror.puzzle.ch/archlinux/$repo/os/$arch
Server = https://ftp.fau.de/archlinux/$repo/os/$arch
Server = https://mirror.netcologne.de/archlinux/$repo/os/$arch
EOF

pacman -Sy --noconfirm archlinux-keyring

echo ">>> pacstrap"
pacstrap /mnt \
  base base-devel \
  linux linux-firmware linux-headers \
  networkmanager \
  sudo vim nano git python \
  grub efibootmgr dosfstools mtools os-prober

genfstab -U /mnt >> /mnt/etc/fstab

echo ">>> Создаём chroot-скрипт"
cat >/mnt/root/setup.sh <<EOF
#!/usr/bin/env bash
set -e

ln -sf /usr/share/zoneinfo/$TIMEZONE /etc/localtime
hwclock --systohc

sed -i 's/^#en_US.UTF-8 UTF-8/en_US.UTF-8 UTF-8/' /etc/locale.gen
sed -i 's/^#ru_RU.UTF-8 UTF-8/ru_RU.UTF-8 UTF-8/' /etc/locale.gen
locale-gen
echo "LANG=en_US.UTF-8" > /etc/locale.conf

read -rp "Hostname: " HOST
echo "\$HOST" > /etc/hostname

cat >/etc/hosts <<H
127.0.0.1 localhost
::1       localhost
127.0.1.1 \$HOST.localdomain \$HOST
H

echo "Set root password"
passwd

read -rp "Username [$DEFAULT_USERNAME]: " USER
USER=\${USER:-$DEFAULT_USERNAME}
useradd -m -G wheel,audio,video,optical,storage "\$USER"
passwd "\$USER"

sed -i 's/^# %wheel ALL=(ALL:ALL) ALL/%wheel ALL=(ALL:ALL) ALL/' /etc/sudoers

sed -i 's/^#ParallelDownloads.*/ParallelDownloads = 25/' /etc/pacman.conf
sed -i '/\[multilib\]/,/Include/s/^#//' /etc/pacman.conf

systemctl enable NetworkManager

grub-install --target=x86_64-efi --efi-directory=/boot/efi --bootloader-id=GRUB
grub-mkconfig -o /boot/grub/grub.cfg
EOF

chmod +x /mnt/root/setup.sh
arch-chroot /mnt /root/setup.sh

echo "✅ ГОТОВО"
echo "Выполни: umount -R /mnt && reboot"
