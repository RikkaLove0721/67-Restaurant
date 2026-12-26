param([switch]$Editor)

# 运行游戏 (-Editor 打开 Godot 编辑器)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_godot.ps1')
if ($Editor) {
    Start-Process -FilePath $script:GodotExe -ArgumentList @('--path', $script:ProjectRoot, '--editor')
} else {
    & $script:GodotExe --path $script:ProjectRoot
}