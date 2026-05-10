#!/bin/bash


set -e

RED='\033[1;31m'
GREEN='\033[1;32m'
CYAN='\033[1;36m'
YELLOW='\033[1;33m'
MAGENTA='\033[1;35m'
NC='\033[0m'

clear

echo -e "${MAGENTA}"
echo "=================================================="
echo "            USB REPAIR & FORMAT TOOL"
echo "=================================================="
echo -e "${NC}"

# Root check
if [[ $EUID -ne 0 ]]; then
    echo -e "${RED}Execute como root.${NC}"
    echo "Use: sudo $0"
    exit 1
fi

echo -e "${CYAN}Detectando dispositivos removíveis...${NC}"
echo

# Lista somente dispositivos USB/removíveis
mapfile -t DEVICES < <(
lsblk -dpno NAME,SIZE,MODEL,TRAN | grep usb
)

if [[ ${#DEVICES[@]} -eq 0 ]]; then
    echo -e "${RED}Nenhum pendrive detectado.${NC}"
    exit 1
fi

echo -e "${YELLOW}Pendrives encontrados:${NC}"
echo

INDEX=1

for DEVICE_INFO in "${DEVICES[@]}"; do
    echo "[$INDEX] $DEVICE_INFO"
    ((INDEX++))
done

echo
read -p "Escolha o número do dispositivo: " CHOICE

DEVICE=$(echo "${DEVICES[$((CHOICE-1))]}" | awk '{print $1}')

if [[ -z "$DEVICE" ]]; then
    echo -e "${RED}Escolha inválida.${NC}"
    exit 1
fi

echo
echo -e "${CYAN}Dispositivo selecionado:${NC} $DEVICE"

echo
echo -e "${RED}ATENÇÃO:${NC}"
echo "TODOS os dados serão destruídos."

read -p "Digite YES para continuar: " CONFIRM

if [[ "$CONFIRM" != "YES" ]]; then
    echo "Abortado."
    exit 0
fi

echo
echo -e "${CYAN}[1/8] Desmontando partições...${NC}"

umount ${DEVICE}?* 2>/dev/null || true

echo -e "${CYAN}[2/8] Limpando assinaturas antigas...${NC}"

wipefs -a "$DEVICE"

echo -e "${CYAN}[3/8] Zerando setores iniciais...${NC}"

dd if=/dev/zero of="$DEVICE" bs=1M count=100 status=progress

sync

echo -e "${CYAN}[4/8] Criando tabela GPT...${NC}"

parted -s "$DEVICE" mklabel gpt

echo -e "${CYAN}[5/8] Criando partição FAT32...${NC}"

parted -s "$DEVICE" mkpart primary fat32 1MiB 100%

sleep 2

PARTITION="${DEVICE}1"

# Compatibilidade NVMe
if [[ "$DEVICE" =~ nvme ]]; then
    PARTITION="${DEVICE}p1"
fi

echo -e "${CYAN}[6/8] Formatando...${NC}"

mkfs.vfat -F 32 -n USB_RP "$PARTITION"

echo -e "${CYAN}[7/8] Verificando filesystem...${NC}"

fsck.vfat -a "$PARTITION" || true

echo -e "${CYAN}[8/8] Informações finais:${NC}"

lsblk "$DEVICE"

echo
echo -e "${GREEN}=================================================="
echo "Pendrive reparado com sucesso."
echo "Partição criada: $PARTITION"
echo -e "==================================================${NC}"
