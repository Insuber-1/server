#!/bin/bash
# ═══════════════════════════════════════════════════════════
#  🖥️  File Server — SSH Login Shell
#  ForceCommand บังคับให้ทุก SSH session เจอ script นี้
# ═══════════════════════════════════════════════════════════

# โหลด path ของ server
source "$HOME/.server-env" 2>/dev/null
if [ -z "$SERVER_DIR" ] || [ ! -f "$SERVER_DIR/server.js" ]; then
    echo "❌  ไม่พบ server.js — ตรวจสอบ ~/.server-env"
    exit 1
fi

cd "$SERVER_DIR"

CYAN='\033[0;36m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
RED='\033[0;31m'; BOLD='\033[1m'; NC='\033[0m'

# ── โหลดค่าเดิม (ถ้ามี) ──
LAST_ENV="$SERVER_DIR/.env.last"
PREV_TOKEN="1234"
PREV_PORT="3000"
PREV_STORAGE="500"
PREV_RAM="256"
PREV_FILE="50"
PREV_KEEPALIVE="y"

if [ -f "$LAST_ENV" ]; then
    source "$LAST_ENV"
    PREV_TOKEN="${ADMIN_TOKEN:-$PREV_TOKEN}"
    PREV_PORT="${PORT:-$PREV_PORT}"
    PREV_STORAGE="${MAX_STORAGE_MB:-$PREV_STORAGE}"
    PREV_RAM="${MAX_RAM_MB:-$PREV_RAM}"
    PREV_FILE="${MAX_FILE_MB:-$PREV_FILE}"
    PREV_KEEPALIVE="${KEEPALIVE:-$PREV_KEEPALIVE}"
fi

clear
echo -e "${CYAN}${BOLD}"
cat << 'LOGO'
  ███████╗██╗██╗     ███████╗    ███████╗███████╗██████╗ ██╗   ██╗███████╗██████╗
  ██╔════╝██║██║     ██╔════╝    ██╔════╝██╔════╝██╔══██╗██║   ██║██╔════╝██╔══██╗
  █████╗  ██║██║     █████╗      ███████╗█████╗  ██████╔╝██║   ██║█████╗  ██████╔╝
  ██╔══╝  ██║██║     ██╔══╝      ╚════██║██╔══╝  ██╔══██╗╚██╗ ██╔╝██╔══╝  ██╔══██╗
  ██║     ██║███████╗███████╗    ███████║███████╗██║  ██║ ╚████╔╝ ███████╗██║  ██║
  ╚═╝     ╚═╝╚══════╝╚══════╝    ╚══════╝╚══════╝╚═╝  ╚═╝  ╚═══╝  ╚══════╝╚═╝  ╚═╝
LOGO
echo -e "${NC}"
echo -e "  ${BOLD}📁  File Server — ตั้งค่าก่อนเริ่ม${NC}"
echo -e "  ${YELLOW}  (กด Enter เพื่อใช้ค่าเดิมที่แสดงใน [วงเล็บ])${NC}"
echo -e "  ─────────────────────────────────────────────────────"
echo ""

ask() {
    local label="$1" default="$2" val
    printf "  ${CYAN}%-28s${NC}[${YELLOW}%s${NC}]: " "$label" "$default"
    read -r val
    echo "${val:-$default}"
}

ask_pass() {
    local label="$1" val
    printf "  ${CYAN}%-28s${NC}[${YELLOW}ซ่อน / Enter=ค่าเดิม${NC}]: " "$label"
    read -rs val; echo ""
    echo "${val:-$PREV_TOKEN}"
}

# ── ถามค่า ──
echo -e "  ${BOLD}🔑  Security${NC}"
ADMIN_TOKEN=$(ask_pass "Admin Token")

echo ""
echo -e "  ${BOLD}🌐  Network${NC}"
PORT=$(ask "Port" "$PREV_PORT")

echo ""
echo -e "  ${BOLD}💾  ทรัพยากร${NC}"
echo -e "  ${YELLOW}  (0 = ไม่จำกัด)${NC}"
MAX_STORAGE_MB=$(ask "Storage สูงสุด (MB)" "$PREV_STORAGE")
MAX_RAM_MB=$(ask "RAM สูงสุด (MB)" "$PREV_RAM")
MAX_FILE_MB=$(ask "ขนาดไฟล์สูงสุด (MB)" "$PREV_FILE")

echo ""
echo -e "  ${BOLD}🔄  Keep-Alive${NC}"
echo -e "  ${YELLOW}  auto-restart เมื่อ server crash${NC}"
KEEPALIVE_RAW=$(ask "เปิด keep-alive? (y/n)" "$PREV_KEEPALIVE")
KEEPALIVE="${KEEPALIVE_RAW,,}"   # lowercase

# ── สรุป ──
echo ""
echo -e "  ─────────────────────────────────────────────────────"
echo -e "  ${BOLD}📋  สรุปการตั้งค่า${NC}"
echo -e "  ─────────────────────────────────────────────────────"
echo -e "  🌐  Port          : ${GREEN}${PORT}${NC}"
echo -e "  📦  Storage       : ${GREEN}${MAX_STORAGE_MB} MB${NC}"
echo -e "  🧠  RAM heap      : ${GREEN}${MAX_RAM_MB} MB${NC}  ${YELLOW}(--max-old-space-size=${MAX_RAM_MB})${NC}"
echo -e "  📄  Max file      : ${GREEN}${MAX_FILE_MB} MB${NC}"
echo -e "  🔄  Keep-alive    : ${GREEN}${KEEPALIVE}${NC}"
echo -e "  ─────────────────────────────────────────────────────"
echo ""
printf "  ยืนยันและเริ่ม server? [Y/n]: "
read -r CONFIRM
CONFIRM="${CONFIRM:-y}"

if [[ ! "$CONFIRM" =~ ^[Yy]$ ]]; then
    echo -e "\n  ${RED}ยกเลิก — ออกจาก SSH${NC}\n"
    exit 0
fi

# ── บันทึก config ──
cat > "$LAST_ENV" << ENVEOF
ADMIN_TOKEN=${ADMIN_TOKEN}
PORT=${PORT}
MAX_STORAGE_MB=${MAX_STORAGE_MB}
MAX_RAM_MB=${MAX_RAM_MB}
MAX_FILE_MB=${MAX_FILE_MB}
KEEPALIVE=${KEEPALIVE}
ENVEOF

# ── Export ENV → server.js จะอ่าน ──
export ADMIN_TOKEN PORT MAX_STORAGE_MB MAX_RAM_MB MAX_FILE_MB

NODE_CMD="node --max-old-space-size=${MAX_RAM_MB} server.js"

echo ""

if [[ "$KEEPALIVE" == "y" ]]; then
    echo -e "  ${GREEN}🔄  เริ่ม server พร้อม keep-alive...${NC}"
    echo -e "  ${YELLOW}  กด Ctrl+C เพื่อหยุดและออกจาก SSH${NC}"
    echo ""
    trap 'echo -e "\n\n  ${YELLOW}⏹  หยุด server — ออกจาก SSH${NC}\n"; exit 0' INT TERM
    while true; do
        echo -e "  [$(date '+%H:%M:%S')] ${GREEN}▶  server กำลังทำงาน...${NC}"
        eval "$NODE_CMD"
        EXIT_CODE=$?
        if [ $EXIT_CODE -eq 0 ]; then
            echo -e "  [$(date '+%H:%M:%S')] ${YELLOW}⏹  หยุดปกติ${NC}"
            break
        fi
        echo -e "  [$(date '+%H:%M:%S')] ${RED}💥  crash (exit ${EXIT_CODE}) — restart ใน 3 วินาที...${NC}"
        sleep 3
    done
else
    echo -e "  ${GREEN}▶  เริ่ม server...${NC}"
    echo ""
    eval "$NODE_CMD"
fi

echo -e "\n  ${YELLOW}Server หยุดแล้ว — ออกจาก SSH${NC}\n"
