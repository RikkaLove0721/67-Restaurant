param([string]$Exe = '')

# 桌面版冒烟: 启动导出的 exe, 用 --shot-dir 让它自动截五张图再退出, 校验产物完整.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_godot.ps1')
$root = $script:ProjectRoot
if ([string]::IsNullOrEmpty($Exe)) { $Exe = Join-Path $root 'dist/67餐厅.exe' }
if (-not (Test-Path -LiteralPath $Exe)) { throw "找不到桌面版 exe: $Exe" }

$shotDir = Join-Path $root 'temp/smoke'
if (Test-Path -LiteralPath $shotDir) { Remove-Item -LiteralPath $shotDir -Recurse -Force }
New-Item -ItemType Directory -Force -Path $shotDir | Out-Null
$shotArg = '--shot-dir=' + ($shotDir -replace '\\', '/')

Write-Host "[smoke] 启动桌面版并截图: $Exe"
$proc = Start-Process -FilePath $Exe -WorkingDirectory (Split-Path -Parent $Exe) -ArgumentList @('--', $shotArg) -PassThru
if (-not $proc.WaitForExit(120000)) {
    $proc.Kill()
    throw '桌面版冒烟超时 (120s)'
}
if ($proc.ExitCode -ne 0) { throw "桌面版退出码异常: $($proc.ExitCode)" }

$expected = @('home.png', 'skin.png', 'skin_chef.png', 'help.png', 'villain.png', 'villain_dog.png', 'game_outside.png', 'game_hall.png', 'game_doorlocked.png', 'game_doorram.png', 'game_reception.png', 'game_sign.png', 'game_secretdoor.png', 'game_table.png', 'game_waiter.png', 'game_seated.png', 'game_eat.png', 'game_pack.png', 'game_bag.png', 'game_checkout.png', 'game_gateask.png', 'game_dooropen.png', 'game_win.png', 'game_plate.png', 'game_pounce.png', 'game_stealth.png', 'game_steal.png', 'game_stolen.png', 'game_corner.png', 'game_stuffed.png', 'game_bubble.png', 'game_boss_dog.png', 'game_boss_dog_form.png', 'game_boss_manager.png', 'game_boss_slam.png')
foreach ($f in $expected) {
    $p = Join-Path $shotDir $f
    if (-not (Test-Path -LiteralPath $p)) { throw "缺少冒烟截图: $f" }
    if ((Get-Item -LiteralPath $p).Length -lt 20000) { throw "冒烟截图过小: $f" }
}
Write-Host "[smoke] PASS. 截图目录: $shotDir"