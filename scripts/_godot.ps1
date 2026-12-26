# 公共路径解析, 供 scripts 下其他脚本点源引用.
$script:ProjectRoot = Split-Path -Parent $PSScriptRoot
$script:GodotExe = if ($env:GODOT_EXE) { $env:GODOT_EXE } else { 'D:\Apps\Godot\4.8-stable\Godot_v4.8-stable_win64_console.exe' }
if (-not (Test-Path -LiteralPath $script:GodotExe)) {
    throw "找不到 Godot 编辑器: $script:GodotExe (可用环境变量 GODOT_EXE 覆盖)"
}