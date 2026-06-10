# File Server - Startup Script
$SERVER_DIR = $PSScriptRoot
$lastEnv    = "$SERVER_DIR\.env.last"

$prev = @{ TOKEN="1234"; PORT="3000"; STORAGE="0"; RAM="256"; FILE="0"; KEEP="y" }
if (Test-Path $lastEnv) {
    foreach ($line in Get-Content $lastEnv -Encoding UTF8) {
        if ($line -match "^ADMIN_TOKEN=(.*)$")   { $prev.TOKEN   = $matches[1] }
        if ($line -match "^PORT=(.*)$")           { $prev.PORT    = $matches[1] }
        if ($line -match "^MAX_STORAGE_MB=(.*)$") { $prev.STORAGE = $matches[1] }
        if ($line -match "^MAX_RAM_MB=(.*)$")     { $prev.RAM     = $matches[1] }
        if ($line -match "^MAX_FILE_MB=(.*)$")    { $prev.FILE    = $matches[1] }
        if ($line -match "^KEEPALIVE=(.*)$")      { $prev.KEEP    = $matches[1] }
    }
}

Clear-Host
Write-Host ""
Write-Host "  =======================================" -ForegroundColor Cyan
Write-Host "       File Server - Setup" -ForegroundColor Cyan
Write-Host "  =======================================" -ForegroundColor Cyan
Write-Host "  Press Enter to keep the value in [brackets]" -ForegroundColor DarkGray
Write-Host ""

function Ask($label, $default) {
    Write-Host -NoNewline ("  " + $label.PadRight(28)) -ForegroundColor Cyan
    Write-Host -NoNewline ("[" + $default + "]: ") -ForegroundColor Yellow
    $val = Read-Host
    if ([string]::IsNullOrWhiteSpace($val)) { return $default }
    return $val
}
function AskPass($default) {
    Write-Host -NoNewline "  Admin Token                    " -ForegroundColor Cyan
    Write-Host -NoNewline "[Press Enter = keep current]: " -ForegroundColor Yellow
    $sec = Read-Host -AsSecureString
    $plain = [Runtime.InteropServices.Marshal]::PtrToStringAuto(
                [Runtime.InteropServices.Marshal]::SecureStringToBSTR($sec))
    if ([string]::IsNullOrWhiteSpace($plain)) { return $default }
    return $plain
}

Write-Host "  --- Security ---" -ForegroundColor White
$ADMIN_TOKEN = AskPass $prev.TOKEN

Write-Host ""
Write-Host "  --- Network ---" -ForegroundColor White
$PORT = Ask "Port" $prev.PORT

Write-Host ""
Write-Host "  --- Resources (0 = unlimited) ---" -ForegroundColor White
$MAX_STORAGE_MB = Ask "Max Storage (MB)" $prev.STORAGE
$MAX_RAM_MB     = Ask "Max RAM (MB)"     $prev.RAM
$MAX_FILE_MB    = Ask "Max File Size (MB)" $prev.FILE

Write-Host ""
Write-Host "  --- Keep-Alive ---" -ForegroundColor White
$KEEPALIVE = Ask "Auto-restart on crash? (y/n)" $prev.KEEP

Write-Host ""
Write-Host "  =======================================" -ForegroundColor DarkGray
Write-Host "  Port     : $PORT"             -ForegroundColor Green
Write-Host "  Storage  : $MAX_STORAGE_MB MB" -ForegroundColor Green
Write-Host "  RAM      : $MAX_RAM_MB MB (--max-old-space-size=$MAX_RAM_MB)" -ForegroundColor Green
Write-Host "  Max file : $MAX_FILE_MB MB"    -ForegroundColor Green
Write-Host "  Keep-alive: $KEEPALIVE"        -ForegroundColor Green
Write-Host "  =======================================" -ForegroundColor DarkGray
Write-Host ""

$confirm = Read-Host "  Start server? [Y/n]"
if ($confirm -ne "" -and $confirm -notmatch "^[Yy]$") {
    Write-Host "  Cancelled." -ForegroundColor Red
    pause
    exit 0
}

# Save config
@"
ADMIN_TOKEN=$ADMIN_TOKEN
PORT=$PORT
MAX_STORAGE_MB=$MAX_STORAGE_MB
MAX_RAM_MB=$MAX_RAM_MB
MAX_FILE_MB=$MAX_FILE_MB
KEEPALIVE=$KEEPALIVE
"@ | Set-Content $lastEnv -Encoding UTF8

# Set ENV
$env:ADMIN_TOKEN    = $ADMIN_TOKEN
$env:PORT           = $PORT
$env:MAX_STORAGE_MB = $MAX_STORAGE_MB
$env:MAX_RAM_MB     = $MAX_RAM_MB
$env:MAX_FILE_MB    = $MAX_FILE_MB

Set-Location $SERVER_DIR

$nodeCmd = "node --max-old-space-size=$MAX_RAM_MB server.js"

Clear-Host
Write-Host ""
Write-Host "  =======================================" -ForegroundColor Green
Write-Host "   File Server is running!" -ForegroundColor Green
Write-Host "  =======================================" -ForegroundColor Green
Write-Host "  http://localhost:$PORT" -ForegroundColor Cyan
Write-Host "  http://localhost:$PORT/admin" -ForegroundColor Cyan
Write-Host ""
Write-Host "  Storage : $MAX_STORAGE_MB MB  |  RAM: $MAX_RAM_MB MB  |  Max file: $MAX_FILE_MB MB" -ForegroundColor DarkGray
Write-Host "  Press Ctrl+C to stop" -ForegroundColor DarkGray
Write-Host "  ---------------------------------------" -ForegroundColor DarkGray
Write-Host ""

if ($KEEPALIVE -match "^[Yy]$") {
    while ($true) {
        Invoke-Expression $nodeCmd
        $code = $LASTEXITCODE
        if ($code -eq 0) {
            Write-Host "  Server stopped normally." -ForegroundColor Yellow
            break
        }
        Write-Host "  Server crashed (exit $code) - restarting in 3s..." -ForegroundColor Red
        Start-Sleep 3
        Write-Host "  [$(Get-Date -Format 'HH:mm:ss')] Restarting..." -ForegroundColor Green
    }
} else {
    Invoke-Expression $nodeCmd
}

Write-Host ""
Write-Host "  Server stopped." -ForegroundColor Yellow
Write-Host ""
pause
