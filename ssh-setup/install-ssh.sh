#!/bin/bash
# ═══════════════════════════════════════════════════════════
#  🔧  ติดตั้ง SSH สำหรับ File Server
#  รันด้วย sudo: sudo bash install-ssh.sh
# ═══════════════════════════════════════════════════════════
set -e

CYAN='\033[0;36m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
RED='\033[0;31m'; BOLD='\033[1m'; NC='\033[0m'

if [ "$EUID" -ne 0 ]; then
    echo -e "${RED}❌  กรุณารันด้วย sudo${NC}"
    exit 1
fi

SERVER_DIR="$(cd "$(dirname "$0")/.." && pwd)"
FILESERVER_USER="fileserver"
SSH_PORT=2222

echo -e "${CYAN}${BOLD}"
echo "  ╔══════════════════════════════════════╗"
echo "  ║   🔧  File Server SSH Setup          ║"
echo "  ╚══════════════════════════════════════╝"
echo -e "${NC}"

# ── 1. ติดตั้ง openssh-server ──
echo -e "${BOLD}[1/5] ติดตั้ง OpenSSH Server...${NC}"
if command -v apt-get &>/dev/null; then
    apt-get install -y openssh-server > /dev/null
elif command -v yum &>/dev/null; then
    yum install -y openssh-server > /dev/null
fi
echo -e "  ${GREEN}✅  openssh-server พร้อม${NC}"

# ── 2. สร้าง user fileserver ──
echo -e "${BOLD}[2/5] สร้าง user '${FILESERVER_USER}'...${NC}"
if id "$FILESERVER_USER" &>/dev/null; then
    echo -e "  ${YELLOW}⚠️  user มีอยู่แล้ว — ข้ามขั้นตอนนี้${NC}"
else
    useradd -m -s /bin/bash "$FILESERVER_USER"
    echo -e "  ${GREEN}✅  สร้าง user แล้ว${NC}"
fi

# ── 3. ตั้ง password ──
echo -e "${BOLD}[3/5] ตั้ง password สำหรับ SSH login...${NC}"
echo -e "  ${YELLOW}(password นี้ใช้ SSH เข้าเครื่อง — ไม่ใช่ Admin Token)${NC}"
passwd "$FILESERVER_USER"

# ── 4. วาง login shell ──
echo -e "${BOLD}[4/5] ตั้งค่า login shell...${NC}"

# คัดลอก script ไปที่ home ของ user
cp "$SERVER_DIR/ssh-setup/fileserver-shell.sh" "/home/$FILESERVER_USER/fileserver-shell.sh"
chmod +x "/home/$FILESERVER_USER/fileserver-shell.sh"
chown "$FILESERVER_USER:$FILESERVER_USER" "/home/$FILESERVER_USER/fileserver-shell.sh"

# เขียน path server ลงไปใน env file
echo "SERVER_DIR=$SERVER_DIR" > "/home/$FILESERVER_USER/.server-env"
chown "$FILESERVER_USER:$FILESERVER_USER" "/home/$FILESERVER_USER/.server-env"

# ── 5. config sshd ──
echo -e "${BOLD}[5/5] ตั้งค่า SSH...${NC}"

SSHD_CONF="/etc/ssh/sshd_config.d/fileserver.conf"
mkdir -p /etc/ssh/sshd_config.d

cat > "$SSHD_CONF" << SSHCONF
# File Server SSH Config
Port ${SSH_PORT}
# บังคับ user fileserver ให้เจอ setup shell ทันที
Match User ${FILESERVER_USER}
    ForceCommand /home/${FILESERVER_USER}/fileserver-shell.sh
    AllowTcpForwarding no
    X11Forwarding no
    PermitTTY yes
SSHCONF

# reload sshd
if systemctl is-active --quiet sshd; then
    systemctl reload sshd
elif systemctl is-active --quiet ssh; then
    systemctl reload ssh
fi

echo -e "  ${GREEN}✅  SSH ตั้งค่าเรียบร้อย (port ${SSH_PORT})${NC}"

# ── สรุป ──
IP=$(hostname -I | awk '{print $1}')
echo ""
echo -e "${CYAN}${BOLD}"
echo "  ╔══════════════════════════════════════════════════╗"
echo "  ║   ✅  ติดตั้งเสร็จแล้ว!                         ║"
echo "  ╚══════════════════════════════════════════════════╝"
echo -e "${NC}"
echo -e "  ${BOLD}วิธี SSH เข้า:${NC}"
echo -e "  ${GREEN}ssh ${FILESERVER_USER}@${IP} -p ${SSH_PORT}${NC}"
echo ""
echo -e "  พอ login เข้ามาจะเจอ prompt ตั้งค่า server ทันที"
echo -e "  ${YELLOW}(RAM / Storage / Port / Token / keep-alive)${NC}"
echo ""
