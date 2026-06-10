# ═══════════════════════════════════════════════════════════
#  🔧  ติดตั้ง OpenSSH Server บน Windows สำหรับ File Server
#  รันด้วย: PowerShell (Run as Administrator)
#  > Set-ExecutionPolicy Bypass -Scope Process -Force
#  > .\ssh-setup\install-ssh.ps1
# ═══════════════════════════════════════════════════════════

if (-NOT ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]"Administrator")) {
    Write-Host "❌  กรุณารันใน PowerShell แบบ Run as Administrator" -ForegroundColor Red
    exit 1
}

$SERVER_DIR = (Resolve-Path "$PSScriptRoot\..").Path
$SSH_PORT   = 2222
$SSH_USER   = "fileserver"
$SHELL_SRC  = "$PSScriptRoot\fileserver-shell.ps1"
$SHELL_DST  = "C:\fileserver-shell.ps1"

Write-Host ""
Write-Host "  ╔══════════════════════════════════════╗" -ForegroundColor Cyan
Write-Host "  ║   🔧  File Server SSH Setup (Windows)║" -ForegroundColor Cyan
Write-Host "  ╚══════════════════════════════════════╝" -ForegroundColor Cyan
Write-Host ""

# ── 1. ติดตั้ง OpenSSH Server ──
Write-Host "[1/5] ติดตั้ง OpenSSH Server..." -ForegroundColor Yellow
$cap = Get-WindowsCapability -Online | Where-Object Name -like "OpenSSH.Server*"
if ($cap.State -ne "Installed") {
    Add-WindowsCapability -Online -Name OpenSSH.Server~~~~0.0.1.0 | Out-Null
    Write-Host "  ✅  ติดตั้งแล้ว" -ForegroundColor Green
} else {
    Write-Host "  ✅  มีอยู่แล้ว" -ForegroundColor Green
}

# ── 2. เปิด service ──
Write-Host "[2/5] เปิด sshd service..." -ForegroundColor Yellow
Set-Service -Name sshd -StartupType Automatic
Start-Service sshd
Write-Host "  ✅  sshd running" -ForegroundColor Green

# ── 3. เปิด Firewall port ──
Write-Host "[3/5] เปิด Firewall port $SSH_PORT..." -ForegroundColor Yellow
$existingRule = Get-NetFirewallRule -Name "FileServer-SSH" -ErrorAction SilentlyContinue
if (-not $existingRule) {
    New-NetFirewallRule -Name "FileServer-SSH" `
        -DisplayName "File Server SSH ($SSH_PORT)" `
        -Direction Inbound -Protocol TCP `
        -LocalPort $SSH_PORT -Action Allow | Out-Null
}
Write-Host "  ✅  Firewall เปิดแล้ว" -ForegroundColor Green

# ── 4. สร้าง local user ──
Write-Host "[4/5] สร้าง Windows user '$SSH_USER'..." -ForegroundColor Yellow
$existingUser = Get-LocalUser -Name $SSH_USER -ErrorAction SilentlyContinue
if (-not $existingUser) {
    $pass = Read-Host "  ตั้ง password สำหรับ SSH login" -AsSecureString
    New-LocalUser -Name $SSH_USER -Password $pass `
        -FullName "File Server SSH User" `
        -Description "SSH-only user for file server" | Out-Null
    Write-Host "  ✅  สร้าง user แล้ว" -ForegroundColor Green
} else {
    Write-Host "  ✅  user มีอยู่แล้ว" -ForegroundColor Yellow
}

# ── 5. คัดลอก shell + ตั้ง sshd_config ──
Write-Host "[5/5] ตั้งค่า SSH ForceCommand..." -ForegroundColor Yellow

# คัดลอก shell script ไปที่ root C:\
Copy-Item -Path $SHELL_SRC -Destination $SHELL_DST -Force

# บันทึก SERVER_DIR ลงไฟล์ env
"SERVER_DIR=$SERVER_DIR" | Set-Content "C:\fileserver.env"

# เขียน sshd_config
$sshdConf = "C:\ProgramData\ssh\sshd_config"

# อ่าน config เดิม แล้วเพิ่ม Port + Match block
$content = Get-Content $sshdConf -Raw

# เพิ่ม Port ถ้ายังไม่มี
if ($content -notmatch "^Port $SSH_PORT") {
    $content = "Port $SSH_PORT`n" + $content
}

# ลบ Match block เดิมถ้ามี แล้วเพิ่มใหม่
$content = $content -replace "(?ms)^# FileServer-Match.*?(?=\n[^#\s]|\z)", ""
$content += @"

# FileServer-Match
Match User $SSH_USER
    ForceCommand powershell.exe -ExecutionPolicy Bypass -File C:\fileserver-shell.ps1
    AllowTcpForwarding no
    X11Forwarding no
"@

$content | Set-Content $sshdConf -Encoding UTF8

Restart-Service sshd
Write-Host "  ✅  sshd restart แล้ว" -ForegroundColor Green

# ── สรุป ──
$ip = (Get-NetIPAddress -AddressFamily IPv4 | Where-Object { $_.InterfaceAlias -notlike "*Loopback*" } | Select-Object -First 1).IPAddress
Write-Host ""
Write-Host "  ╔══════════════════════════════════════════════════╗" -ForegroundColor Green
Write-Host "  ║   ✅  ติดตั้งเสร็จแล้ว!                         ║" -ForegroundColor Green
Write-Host "  ╚══════════════════════════════════════════════════╝" -ForegroundColor Green
Write-Host ""
Write-Host "  วิธี SSH เข้า:" -ForegroundColor White
Write-Host "  ssh ${SSH_USER}@${ip} -p $SSH_PORT" -ForegroundColor Cyan
Write-Host ""
Write-Host "  พอ login จะเจอ prompt ตั้งค่า server ทันที" -ForegroundColor Yellow
Write-Host "  (RAM / Storage / Port / Token / keep-alive)" -ForegroundColor Yellow
Write-Host ""
