# 星际射击（Starter2D）

Godot 4.8 制作的 2D 太空射击小游戏。卡通矢量画风，程序合成音效与音乐，零外部音频/字体素材。

## 立即游玩

- **网页版**：<https://cozyoct1.github.io/cozy-star-shooter/>
- **Windows 免安装版**：[Releases](https://github.com/CozyOct1/cozy-star-shooter/releases) 下载 `Starter2D.exe` 双击即玩

## 操作

| 动作 | 键盘 | 手柄 |
|---|---|---|
| 移动 | WASD / 方向键 | 左摇杆 / 十字键 |
| 射击 | 空格（可改键） | A / RT |
| 切换主炮（速射/重炮） | Q | Y |
| 暂停 | Esc | B |
| 静音 | M | — |
| BGM 音量 | `[` / `]` | — |
| 音效音量 | `-` / `=` | — |
| 全屏 | F11 | — |
| 按键重映射 | 标题画面按 O | — |

## 玩法

- **波次进攻**：敌机按波次刷新，波间 3 秒喘息；难度随时间升级（6/9/12/16 架，速度加快）
- **三种敌机 + 精英怪**：小兵（红）、蛇行机（紫）、重装机（灰，3 血会开火）；3 波起出现金圈精英怪（2 倍血、必掉道具）
- **Boss 战**：每 3 波一次，母舰（全弹幕池）与猎手（高速追踪）轮换；6 种弹幕（扇形/环形/瞄准/弹幕墙/追踪弹/螺旋），血量与密度逐轮成长；击败后奖励一次三选一升级
- **局内三选一成长**：每波清空后 7 选 3——强化弹头、射速芯片、推进器、激光透镜（穿透激光）、追踪弹舱、散弹组件（三向→五向）、磁力场（吸附道具）；可重复叠加
- **道具掉落**：散弹升级、护盾（挡一次伤害）、回血
- **Combo 连杀**：连续击杀提升分数倍率（封顶 ×5），受击清零
- **成就系统**：7 项成就（首杀 Boss、无伤击杀、50 连杀、波次 10、2000 分、双武器精通、改造狂人）
- **难度选择**：标题画面 ← → 选 简单 / 普通 / 困难
- **死亡回放**：结算画面回放本局走位
- **本地存档**：最高分、成就、累计统计、键位、音量（`user://highscore.save`，版本化兼容）

## 开发

```bash
# 语法/资源校验（无头模式）
godot --headless --editor --quit
# 运行校验（跑 300 帧）
godot --headless --path . --quit-after 300
# 单元测试（GdUnit4，全部用例需通过）
godot --headless --path . -s addons/gdUnit4/bin/GdUnitCmdTool.gd -a res://tests --ignoreHeadlessMode
# 本地导出 Windows / Web
godot --headless --export-release "Windows Desktop" ../dist/win/Starter2D.exe
godot --headless --export-release "Web" ../dist/web/index.html
```

### 发布流程

推送 `v*` 标签 → GitHub Actions（`.github/workflows/release.yml`）自动：
1. 安装 Godot 4.8 与导出模板
2. 无头校验 → 运行 GdUnit4 单元测试 → 导出 Windows exe + Web 版
3. 发布 Release（exe + web.zip）并部署 Web 版到 GitHub Pages

### 目录结构

```
scenes/         场景（main / enemy / bullet / boss / pickup / explosion …）
scripts/        全部 GDScript（main 主逻辑、player 玩家、enemy 敌机、boss、bgm、sfx、ui_theme …）
tests/          GdUnit4 单元测试（玩家升级、存档/成就、子弹场景）
assets/ai/      AI 生成的卡通矢量美术素材
addons/gdUnit4/ 测试框架（不参与导出）
.github/        CI 工作流
```

## 美术素材

卡通矢量风格素材由 AI 生成（豆包 Seedream 5.0 Pro），白底抠透明后接入；早期版本曾使用 [Kenney Space Shooter Redux](https://kenney.nl/assets/space-shooter-redux)（CC0）。

## 许可

代码 MIT。美术素材见上述说明。
