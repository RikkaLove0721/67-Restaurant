param([switch]$SkipTest)

# 发布构建: 自测 -> Godot 导出 Windows 桌面版 (单 exe, 内嵌 pck) -> 桌面版冒烟.
# 每次代码改动自测通过后都跑本脚本, 不需要逐次询问.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_godot.ps1')
$root = $script:ProjectRoot
$godot = $script:GodotExe

if (-not $SkipTest) {
    & (Join-Path $PSScriptRoot 'test.ps1')
}

$dist = Join-Path $root 'dist'
New-Item -ItemType Directory -Force -Path $dist | Out-Null
$outExe = Join-Path $dist '67餐厅.exe'

# exe 图标与版本资源由 rcedit 写入 (路径登记在 Godot 编辑器设置 export/windows/rcedit)
$editorSettings = Join-Path $env:APPDATA 'Godot\editor_settings-4.8.tres'
$rcedit = ''
if (Test-Path -LiteralPath $editorSettings) {
    $m = Select-String -LiteralPath $editorSettings -Pattern 'export/windows/rcedit\s*=\s*"([^"]+)"' | Select-Object -First 1
    if ($m) { $rcedit = $m.Matches[0].Groups[1].Value }
}
if ($rcedit -and (Test-Path -LiteralPath $rcedit)) {
    Write-Host "[build] exe 资源工具 rcedit: $rcedit"
} else {
    Write-Host '[build] 警告: 未配置 rcedit, 导出的 exe 不会内嵌自定义图标与版本信息'
}

Write-Host '[build] 导出 Windows 桌面版...'
$exportOut = & $godot --headless --path $root --export-release 'Windows Desktop' $outExe 2>&1 | Out-String
if ($exportOut -match 'SCRIPT ERROR|Parse Error') { Write-Host $exportOut; throw '导出阶段存在脚本错误' }
if ($exportOut -match 'rcedit|Resources Modification') { Write-Host $exportOut; throw '导出时 rcedit 修改 exe 资源失败 (图标/版本未写入)' }
if (-not (Test-Path -LiteralPath $outExe)) { Write-Host $exportOut; throw '导出失败: 未生成 exe' }
Write-Host ("[build] 已生成: {0} ({1:N1} MB)" -f $outExe, ((Get-Item -LiteralPath $outExe).Length / 1MB))

& (Join-Path $PSScriptRoot 'smoke.ps1') -Exe $outExe
Write-Host '[build] 全部完成.'