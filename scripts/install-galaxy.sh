#!/usr/bin/env bash
set -euo pipefail

# Instalador automatizado do NixOS (host: galaxy, user: mateus)
# Particionamento: EFI (1 GiB, FAT32) + Raiz (restante do disco, Btrfs com subvolumes)

if [[ "${EUID}" -ne 0 ]]; then
  echo "Execute como root: sudo install-galaxy /dev/<disco>"
  exit 1
fi

DISK="${1:-}"

if [[ -z "${DISK}" ]]; then
  echo "Discos disponíveis:"
  lsblk -d -o NAME,SIZE,MODEL,TRAN
  echo ""
  read -r -p "Informe o disco de destino (ex: /dev/sda ou /dev/nvme0n1): " DISK
fi

if [[ ! -b "${DISK}" ]]; then
  echo "Erro: '${DISK}' não é um dispositivo de bloco válido."
  exit 1
fi

echo ""
echo "ATENÇÃO: TODOS os dados em ${DISK} serão APAGADOS."
read -r -p "Digite 'SIM' para confirmar a formatação de ${DISK}: " CONFIRM
if [[ "${CONFIRM}" != "SIM" ]]; then
  echo "Operação cancelada."
  exit 0
fi

# Define sufixo de partição (nvme0n1 -> nvme0n1p1, sda -> sda1)
if [[ "${DISK}" =~ (nvme|mmcblk|loop) ]]; then
  PART_EFI="${DISK}p1"
  PART_ROOT="${DISK}p2"
else
  PART_EFI="${DISK}1"
  PART_ROOT="${DISK}2"
fi

echo "==> Particionando ${DISK} (GPT: EFI 1GiB + Btrfs restante)..."
parted -s "${DISK}" -- mklabel gpt
parted -s "${DISK}" -- mkpart ESP fat32 1MiB 1025MiB
parted -s "${DISK}" -- set 1 esp on
parted -s "${DISK}" -- mkpart primary btrfs 1025MiB 100%

udevadm settle
sleep 1

echo "==> Formatando partições..."
mkfs.fat -F 32 -n NIXOS_EFI "${PART_EFI}"
mkfs.btrfs -f -L NIXOS_ROOT "${PART_ROOT}"

echo "==> Criando subvolumes Btrfs (@, @home, @nix, @log)..."
mount "${PART_ROOT}" /mnt
btrfs subvolume create /mnt/@
btrfs subvolume create /mnt/@home
btrfs subvolume create /mnt/@nix
btrfs subvolume create /mnt/@log
umount /mnt

echo "==> Montando subvolumes em /mnt..."
BTRFS_OPTS="compress=zstd,noatime"
mount -o "subvol=@,${BTRFS_OPTS}" "${PART_ROOT}" /mnt
mkdir -p /mnt/{home,nix,var/log,boot}
mount -o "subvol=@home,${BTRFS_OPTS}" "${PART_ROOT}" /mnt/home
mount -o "subvol=@nix,${BTRFS_OPTS}" "${PART_ROOT}" /mnt/nix
mount -o "subvol=@log,${BTRFS_OPTS}" "${PART_ROOT}" /mnt/var/log
mount -o umask=0077 "${PART_EFI}" /mnt/boot

echo "==> Copiando dtbloader.efi para a partição EFI..."
if [[ -f /etc/galaxy-boot/dtbloader.efi ]]; then
  mkdir -p /mnt/boot/EFI/dtbloader
  cp /etc/galaxy-boot/dtbloader.efi /mnt/boot/EFI/dtbloader/dtbloader.efi
fi

echo "==> Gerando hardware-configuration.nix..."
mkdir -p /mnt/etc/nixos
nixos-generate-config --root /mnt

echo "==> Instalando NixOS (flake #galaxy)..."
if [[ -d /etc/config-rag ]]; then
  mkdir -p /mnt/home/mateus/.config-rag
  cp -a /etc/config-rag/. /mnt/home/mateus/.config-rag/
  cp /mnt/etc/nixos/hardware-configuration.nix /mnt/home/mateus/.config-rag/hosts/galaxy/hardware-configuration.nix
  nixos-install --no-root-passwd --flake "/mnt/home/mateus/.config-rag#galaxy"
else
  echo "Aviso: /etc/config-rag não encontrado; instalando configuração gerada padrão."
  nixos-install --no-root-passwd
fi

echo ""
echo "==> Instalação concluída!"
echo "Defina a senha do usuário 'mateus' com:"
echo "  nixos-enter --root /mnt -c 'passwd mateus'"
echo "Depois reinicie com: reboot"
