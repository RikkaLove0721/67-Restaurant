# 自测: 导入工程 -> 数据层冒烟 -> 真实渲染四页截图冒烟.
# 任何一步失败立即抛出, 供 build.ps1 中止导出.

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_godot.ps1')
$root = $script:ProjectRoot
$godot = $script:GodotExe

Write-Host '[1/3] 导入工程 (类缓存与资源)'
$importOut = & $godot --headless --path $root --import 2>&1 | Out-String
if ($LASTEXITCODE -ne 0) { Write-Host $importOut; throw 'Godot 导入失败' }
if ($importOut -match 'SCRIPT ERROR|Parse Error') { Write-Host $importOut; throw '导入阶段存在脚本错误' }

Write-Host '[2/3] 数据层冒烟'
$dataOut = & $godot --headless --path $root --script res://tests/smoke_data.gd 2>&1 | Out-String
Write-Host $dataOut.Trim()
if ($LASTEXITCODE -ne 0 -or $dataOut -notmatch 'SMOKE_DATA_OK') { throw '数据层冒烟未通过' }

Write-Host '[3/3] 界面截图冒烟 (真实渲染)'
$shotDir = Join-Path $root 'temp/shots'
if (Test-Path -LiteralPath $shotDir) { Remove-Item -LiteralPath $shotDir -Recurse -Force }
New-Item -ItemType Directory -Force -Path $shotDir | Out-Null
$shotArg = '--shot-dir=' + ($shotDir -replace '\\', '/')
$uiOut = & $godot --path $root -- $shotArg 2>&1 | Out-String
if ($uiOut -match 'SCRIPT ERROR|Parse Error') { Write-Host $uiOut; throw '运行阶段存在脚本错误' }
$expected = @('home.png', 'skin.png', 'skin_chef.png', 'help.png', 'villain.png', 'villain_dog.png', 'game_outside.png', 'game_hall.png', 'game_doorlocked.png', 'game_doorram.png', 'game_reception.png', 'game_sign.png', 'game_secretdoor.png', 'game_table.png', 'game_waiter.png', 'game_seated.png', 'game_eat.png', 'game_pack.png', 'game_bag.png', 'game_checkout.png', 'game_gateask.png', 'game_dooropen.png', 'game_win.png', 'game_plate.png', 'game_pounce.png', 'game_stealth.png', 'game_steal.png', 'game_stolen.png', 'game_corner.png', 'game_stuffed.png', 'game_bubble.png', 'game_boss_dog.png', 'game_boss_dog_form.png', 'game_boss_manager.png', 'game_boss_slam.png')
foreach ($f in $expected) {
    $p = Join-Path $shotDir $f
    if (-not (Test-Path -LiteralPath $p)) { throw "缺少截图: $f" }
    if ((Get-Item -LiteralPath $p).Length -lt 20000) { throw "截图过小: $f" }
}
Write-Host "自测通过. 截图目录: $shotDir"