# ═══════════════════════════════════════════════════════════
#  🖥️  File Server — SSH Login Shell (Windows PowerShell)
#  ForceCommand บังคับให้ทุก SSH session เจอ script นี้
# ═══════════════════════════════════════════════════════════

# โหลด SERVER_DIR
$envFile = "C:\fileserver.env"
if (-not (Test-Path $envFile)) { Write-Host "❌ ไม่พบ C:\fileserver.env"; exit 1 }
foreach ($line in Get-Content $envFile) {
    if ($line -match "^SERVER_DIR=(.+)$") { $SERVER_DIR = $matches[1] }
}
if (-not $SERVER_DIR -or -not (Test-Path "$SERVER_DIR\server.js")) {
    Write-Host "❌  ไม่พบ server.js ที่ $SERVER_DIR"; exit 1
}
Set-Location $SERVER_DIR

# โหลดค่าเดิม
$lastEnv = "$SERVER_DIR\.env.last"
$prev = @{
    TOKEN   = "1234"
    PORT    = "3000"
    STORAGE = "500"
    RAM     = "256"
    FILE    = "50"
    KEEP    = "y"
}
if (Test-Path $lastEnv) {
    foreach ($line in Get-Content $lastEnv) {
        if ($line -match "^ADMIN_TOKEN=(.*)$")    { $prev.TOKEN   = $matches[1] }
        if ($line -match "^PORT=(.*)$")            { $prev.PORT    = $matches[1] }
        if ($line -match "^MAX_STORAGE_MB=(.*)$")  { $prev.STORAGE = $matches[1] }
        if ($line -match "^MAX_RAM_MB=(.*)$")      { $prev.RAM     = $matches[1] }
        if ($line -match "^MAX_FILE_MB=(.*)$")     { $prev.FILE    = $matches[1] }
        if ($line -match "^KEEPALIVE=(.*)$")       { $prev.KEEP    = $matches[1] }
    }
}

Clear-Host
Write-Host ""
Write-Host "  ███████╗██╗██╗     ███████╗    ███████╗███████╗██████╗ ██╗   ██╗███████╗██████╗ " -ForegroundColor Cyan
Write-Host "  ██╔════╝██║██║     ██╔════╝    ██╔════╝██╔════╝██╔══██╗██║   ██║██╔════╝██╔══██╗" -ForegroundColor Cyan
Write-Host "  █████╗  ██║██║     █████╗      ███████╗█████╗  ██████╔╝██║   ██║█████╗  ██████╔╝" -ForegroundColor Cyan
Write-Host "  ██╔══╝  ██║██║     ██╔══╝      ╚════██║██╔══╝  ██╔══██╗╚██╗ ██╔╝██╔══╝  ██╔══██╗" -ForegroundColor Cyan
Write-Host "  ██║     ██║███████╗███████╗    ███████║███████╗██║  ██║ ╚████╔╝ ███████╗██║  ██║" -ForegroundColor Cyan
Write-Host "  ╚═╝     ╚═╝╚══════╝╚══════╝    ╚══════╝╚══════╝╚═╝  ╚═╝  ╚═══╝  ╚══════╝╚═╝  ╚═╝" -ForegroundColor Cyan
Write-Host ""
Write-Host "  📁  File Server — ตั้งค่าก่อนเริ่ม" -ForegroundColor White
Write-Host "  (กด Enter เพื่อใช้ค่าเดิมที่แสดงใน [วงเล็บ])" -ForegroundColor Yellow
Write-Host "  ─────────────────────────────────────────────────────"
Write-Host ""

function Ask($label, $default) {
    Write-Host -NoNewline "  $($label.PadRight(28))" -ForegroundColor Cyan
    Write-Host -NoNewline "[" -ForegroundColor DarkGray
    Write-Host -NoNewline $default -ForegroundColor Yellow
    Write-Host -NoNewline "]: " -ForegroundColor DarkGray
    $val = Read-Host
    if ([string]::IsNullOrWhiteSpace($val)) { return $default }
    return $val
}

function AskPass($label) {
    Write-Host -NoNewline "  $($label.PadRight(28))" -ForegroundColor Cyan
    Write-Host -NoNewline "[ซ่อน / Enter=ค่าเดิม]: " -ForegroundColor DarkGray
    $val = Read-Host -AsSecureString
    $plain = [Runtime.InteropServices.Marshal]::PtrToStringAuto(
        [Runtime.InteropServices.Marshal]::SecureStringToBSTR($val))
    if ([string]::IsNullOrWhiteSpace($plain)) { return $prev.TOKEN }
    return $plain
}

# ── ถามค่า ──
Write-Host "  🔑  Security" -ForegroundColor White
$ADMIN_TOKEN = AskPass "Admin Token"

Write-Host ""
Write-Host "  🌐  Network" -ForegroundColor White
$PORT = Ask "Port" $prev.PORT

Write-Host ""
Write-Host "  💾  ทรัพยากร  (0 = ไม่จำกัด)" -ForegroundColor White
$MAX_STORAGE_MB = Ask "Storage สูงสุด (MB)" $prev.STORAGE
$MAX_RAM_MB     = Ask "RAM สูงสุด (MB)" $prev.RAM
$MAX_FILE_MB    = Ask "ขนาดไฟล์สูงสุด (MB)" $prev.FILE

Write-Host ""
Write-Host "  🔄  Keep-Alive  (auto-restart เมื่อ crash)" -ForegroundColor White
$KEEPALIVE = Ask "เปิด keep-alive? (y/n)" $prev.KEEP

# ── สรุป ──
Write-Host ""
Write-Host "  ─────────────────────────────────────────────────────"
Write-Host "  📋  สรุปการตั้งค่า" -ForegroundColor White
Write-Host "  ─────────────────────────────────────────────────────"
Write-Host "  🌐  Port       : $PORT" -ForegroundColor Green
Write-Host "  📦  Storage    : $MAX_STORAGE_MB MB" -ForegroundColor Green
Write-Host "  🧠  RAM heap   : $MAX_RAM_MB MB  (--max-old-space-size=$MAX_RAM_MB)" -ForegroundColor Green
Write-Host "  📄  Max file   : $MAX_FILE_MB MB" -ForegroundColor Green
Write-Host "  🔄  Keep-alive : $KEEPALIVE" -ForegroundColor Green
Write-Host "  ─────────────────────────────────────────────────────"
Write-Host ""
$confirm = Read-Host "  ยืนยันและเริ่ม server? [Y/n]"
if ($confirm -ne "" -and $confirm -notmatch "^[Yy]$") {
    Write-Host "`n  ยกเลิก" -ForegroundColor Red; exit 0
}

# ── บันทึก config ──
@"
ADMIN_TOKEN=$ADMIN_TOKEN
PORT=$PORT
MAX_STORAGE_MB=$MAX_STORAGE_MB
MAX_RAM_MB=$MAX_RAM_MB
MAX_FILE_MB=$MAX_FILE_MB
KEEPALIVE=$KEEPALIVE
"@ | Set-Content $lastEnv

# ── Set ENV ──
$env:ADMIN_TOKEN    = $ADMIN_TOKEN
$env:PORT           = $PORT
$env:MAX_STORAGE_MB = $MAX_STORAGE_MB
$env:MAX_RAM_MB     = $MAX_RAM_MB
$env:MAX_FILE_MB    = $MAX_FILE_MB

$nodeCmd = "node --max-old-space-size=$MAX_RAM_MB server.js"

Write-Host ""

if ($KEEPALIVE -match "^[Yy]$") {
    Write-Host "  🔄  เริ่ม server พร้อม keep-alive..." -ForegroundColor Green
    Write-Host "  (กด Ctrl+C เพื่อหยุดและออกจาก SSH)" -ForegroundColor Yellow
    Write-Host ""
    while ($true) {
        Write-Host "  [$(Get-Date -Format 'HH:mm:ss')] ▶  server กำลังทำงาน..." -ForegroundColor Green
        Invoke-Expression $nodeCmd
        $code = $LASTEXITCODE
        if ($code -eq 0) {
            Write-Host "  [$(Get-Date -Format 'HH:mm:ss')] ⏹  หยุดปกติ" -ForegroundColor Yellow
            break
        }
        Write-Host "  [$(Get-Date -Format 'HH:mm:ss')] 💥  crash (exit $code) — restart ใน 3 วินาที..." -ForegroundColor Red
        Start-Sleep 3
    }
} else {
    Write-Host "  ▶  เริ่ม server..." -ForegroundColor Green
    Write-Host ""
    Invoke-Expression $nodeCmd
}

Write-Host "`n  Server หยุดแล้ว — ออกจาก SSH`n" -ForegroundColor Yellow
