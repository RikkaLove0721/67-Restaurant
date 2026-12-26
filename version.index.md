# 版本号索引

当前版本:`v0.10.0`

修改版本号时同步以下位置.

| 文件 | 位置 | 内容 |
|:---:|:---:|:---:|
| `src/VERSION` | 第 1 行 | `0.10.0` |
| `src/core/version.gd` | 第 6 行 | `const VERSION := "0.10.0"` |
| `project.godot` | 第 9 行 | `config/version="0.10.0"` |
| `export_presets.cfg` | 第 36 行 | `application/file_version="0.10.0.0"` |
| `export_presets.cfg` | 第 37 行 | `application/product_version="0.10.0.0"` |
| `AGENTS.md` | 版本号索引节 | 当前版本与出现位置 |
| `README.md` | 第 5 行 | `当前版本: 0.10.0` |
| `version.index.md` | 本文件 | 当前版本与出现位置 |

说明:

- 主页标题区, 右下角署名与帮助页的版本文字在运行时读取 `GameVersion.VERSION`, 不单独维护
- `export_presets.cfg` 使用四段式版本号, 在 `0.10.0` 后补 `.0`
- `tests/smoke_data.gd` 会校验 `src/VERSION`, `project.godot` 与 `GameVersion.VERSION` 三者一致, 并检查品牌素材是否存在