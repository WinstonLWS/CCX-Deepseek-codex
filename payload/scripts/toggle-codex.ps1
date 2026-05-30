# Codex Mode Switch Script
# Installed by CCX Setup

$configDir = "$env:USERPROFILE\.codex"
$configFile = "$configDir\config.toml"
$ccxDir = "{{CCX_DIR}}"
$ccSwitchPaths = @(
    "$env:LOCALAPPDATA\Programs\CC Switch\cc-switch.exe",
    "$ccxDir\cc-switch.exe"
)

function Show-Usage {
    Write-Host "========================================" -ForegroundColor Cyan
    Write-Host "  Codex Mode Switcher" -ForegroundColor Cyan
    Write-Host "========================================" -ForegroundColor Cyan
    Write-Host "  Usage: toggle-codex [gpt|ccx]" -ForegroundColor White
    Write-Host "    gpt  -> GPT Direct Mode" -ForegroundColor Green
    Write-Host "    ccx  -> CCX + DeepSeek Mode" -ForegroundColor Yellow
    Write-Host "    (no args) -> Show current mode" -ForegroundColor White
    Write-Host "========================================" -ForegroundColor Cyan

    $current = Get-Content $configFile -Raw -ErrorAction SilentlyContinue
    if ($current -match 'model_provider\s*=\s*"ccx-deepseek"') {
        Write-Host "  [Current] CCX + DeepSeek" -ForegroundColor Yellow
    } else {
        Write-Host "  [Current] GPT Direct" -ForegroundColor Green
    }
}

function Switch-ToGPT {
    Write-Host ">>> Switching to GPT Direct Mode" -ForegroundColor Green
    Write-Host ""

    Write-Host "[1/3] Stopping CCX processes..." -NoNewline
    Stop-Process -Name "cc-switch" -Force -ErrorAction SilentlyContinue
    Stop-Process -Name "ccx-windows-amd64" -Force -ErrorAction SilentlyContinue
    Write-Host " Done"

    Write-Host "[2/3] Disabling CCX auto-start..." -NoNewline
    schtasks /Change /TN "CCX-AutoStart" /DISABLE 2>&1 | Out-Null
    schtasks /Change /TN "CCX-HealthCheck" /DISABLE 2>&1 | Out-Null
    Write-Host " Done"

    Write-Host "[3/3] Switching config..." -NoNewline
    Copy-Item "$configDir\config.gpt.toml" $configFile -Force
    Write-Host " Done"

    Write-Host ""
    Write-Host ">>> Done! Codex now uses GPT Direct." -ForegroundColor Green
    Write-Host "    Restart Codex desktop to take effect."
}

function Switch-ToCCX {
    Write-Host ">>> Switching to CCX + DeepSeek Mode" -ForegroundColor Yellow
    Write-Host ""

    Write-Host "[1/3] Enabling CCX auto-start..." -NoNewline
    schtasks /Change /TN "CCX-AutoStart" /ENABLE 2>&1 | Out-Null
    schtasks /Change /TN "CCX-HealthCheck" /ENABLE 2>&1 | Out-Null
    Write-Host " Done"

    Write-Host "[2/3] Switching config..." -NoNewline
    Copy-Item "$configDir\config.ccx.toml" $configFile -Force
    Write-Host " Done"

    Write-Host "[3/3] Starting CC-Switch..." -NoNewline
    $started = $false
    foreach ($p in $ccSwitchPaths) {
        if (Test-Path $p) {
            Start-Process $p
            Write-Host " Done"
            $started = $true
            break
        }
    }
    if (-not $started) {
        Write-Host " Not found. Please start manually." -ForegroundColor Red
    }

    Write-Host ""
    Write-Host ">>> Done! Codex now uses CCX + DeepSeek." -ForegroundColor Yellow
    Write-Host "    Restart Codex desktop to take effect."
}

# Main
if ($args.Count -eq 0) {
    Show-Usage
} elseif ($args[0] -eq "gpt") {
    Switch-ToGPT
} elseif ($args[0] -eq "ccx") {
    Switch-ToCCX
} else {
    Write-Host "Unknown mode: $($args[0])" -ForegroundColor Red
    Show-Usage
}
