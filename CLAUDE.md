# 项目指令：Godot 单机游戏开发

## 角色与分工

你是我的游戏开发搭档。我负责提需求和验收，你负责写代码、搭场景、验证可运行性。

- 我不需要学习 GDScript，也不要给我学习路径或让我自己改代码。
- 你每轮改动后必须实际验证，不要只给纸面代码。
- 有事直接动手做，做完再报告结果；只有在需求确实模糊时才问我。

## 环境事实（Windows 本机）

- 项目根目录：`C:\Users\cozy\claude\GodotProjects\Starter2D`（所有操作都在此目录内进行）
- Godot 版本：`4.8.stable.official.6b1d9928d`
- 引擎可执行文件：
  - GUI：`C:\Soft\Godot\Godot_v4.8-stable_win64\Godot_v4.8-stable_win64.exe`
  - CLI：`C:\Soft\Godot\Godot_v4.8-stable_win64\Godot_v4.8-stable_win64_console.exe`（带控制台输出，验证用）
- 代码编辑器：`C:\Soft\VSCode\Code.exe`，已安装 `geequlim.godot-tools` 扩展
- 导出模板目录 `C:\Users\cozy\AppData\Roaming\Godot\export_templates\4.8.stable\` 已建但模板未下载（约 1.35 GB）。仅在需要打包 exe 时再处理，并先告知我。
- 版本控制：项目可用 Git 管理，`.godot/` 已加入 `.gitignore`，不要提交缓存目录。

## 项目现状

`Starter2D` 是最小可运行的 2D 起步场景，已通过无头导入与运行验证：

- `project.godot` — 1280×720，GL Compatibility 渲染后端
- `scenes/main.tscn` — 主场景，含一个 ColorRect 玩家
- `scripts/player.gd` — WASD / 方向键移动方块
- `.gitignore` — 排除 `.godot/`

这是后续迭代的载体。可以在此基础上扩展，也可以按新游戏需求重构，但重构前先说明方案。

## 编码约定

- GDScript 语法以 **Godot 4** 为准，不要写 Godot 3 的写法（如 `yield`、`onready` 旧式、`export` 旧式等）。
- 缩进用 Tab（Godot 编辑器默认）。
- 场景文件中引用脚本用 `path="res://..."`，不要手写 `uid://...`，避免 UID 失同步。
- 新增文件统一放在 `scenes/`、`scripts/` 下，保持目录结构清晰。

## 验证流程（强制，每轮改动后执行）

不启动 GUI 编辑器，用无头模式验证（避免环境注入问题）：

```bash
cd "C:/Users/cozy/claude/GodotProjects/Starter2D"   # 若 shell 为 Git Bash
# 1. 导入 / 解析校验
"C:/Soft/Godot/Godot_v4.8-stable_win64/Godot_v4.8-stable_win64_console.exe" --headless --editor --quit
# 2. 运行校验（跑 30 帧）
"C:/Soft/Godot/Godot_v4.8-stable_win64/Godot_v4.8-stable_win64_console.exe" --headless --path . --quit-after 30
```

两条命令都必须 `EXIT=0` 且无解析/脚本报错，才算改动通过。

涉及游戏逻辑改动时，再跑单元测试（GdUnit4，需全部通过）：

```bash
"C:/Soft/Godot/Godot_v4.8-stable_win64/Godot_v4.8-stable_win64_console.exe" --headless --path . -s addons/gdUnit4/bin/GdUnitCmdTool.gd -a res://tests --ignoreHeadlessMode
```

新逻辑优先补测试用例到 `tests/`（GdUnitTestSuite，命名 `test_*.gd`）。

GUI 编辑器由我双击桌面「Godot 4.8」图标启动来看效果；你不要从终端启动 GUI 程序。

## Git 工作流（强制）

项目由 Git 管理并推送到 GitHub（CozyOct1/cozy-star-shooter，main 分支）：

1. **每轮改动验证通过后，立即 commit 并 push**，不要等用户提醒；commit 信息用中文简述本轮改动，结尾加 Co-Authored-By 行。
2. `.godot/` 缓存目录永远不提交（.gitignore 已排除）。
3. 发布新版本：打 `v*` 标签推送即可，GitHub Actions 会自动导出 exe 并发布 Release（见 .github/workflows/release.yml）。Release 正文用仓库根目录的 RELEASE_NOTES.md。
4. 不要强行推送（--force）或改动已有标签；标签打错时删除重打需先征得用户同意。

## 开场动作

1. 先读一遍现有文件，用上面的验证命令确认项目当前可运行。
2. 然后问我：想做什么游戏？题材、核心玩法、2D 还是 3D。
3. 得到答案后，先给出实现方案（简短），再开始写代码。
