# 《下课去哪儿？》开发指南

[返回玩法与联机说明](README.md) · [游戏仓库](https://github.com/shihao-lao/Campus-Obstacle-Course)

## 第一次开发

按 README 导入项目。先按 F5 走出宿舍、打开地图，确认角色能移动。以下命令在仓库根目录的 PowerShell 中运行，将引擎路径改成本机的 Godot 4.8 控制台程序。

```powershell
git switch main
git pull --ff-only
git switch -c feat/campus-activity
$engine = 'C:\Godot\Godot_v4.8-stable_win64_console.exe'
& $engine --version
& $engine --headless --import
& $engine --path .
```

## 设计记录 · 课堂、抢座与早八变故

早八的 U 盘、投影和到场状态由房主维护。若每端自行抽题，队友可能无法接着操作。
由房主每轮抽取一项事件，在现有展示快照中保存题号和解决状态，按轮次、位置和报名状态校验操作。
联机协议升至 4。旧单人档已进行的展示沿用原规则，下一轮开始抽题。

课堂与抢座各自使用独立的挑战场景和规则。房主确认两人都在教室后排才会转发巡视预警与敲桌提醒。
两人可以同时参加，座位竞争对象是模拟同学，
不占用队友的位置。挑战过程中不写入分数，退出或读档可重开，当日通过后可练习。
继续使用任务凭证和统一结算，首次通过写入个人综测候选。验收包括地图导航、键鼠操作、
暂停退出、失败重试、重复结算、旧档恢复、双端同步与队友离开。

回退时让双方使用同一旧构建，并恢复升级前备份。旧版综测不认识新增的活动名，
不要用旧版直接覆盖已完成新活动的存档。

新增规则测试在 `tests/study_test.gd`，覆盖每种早八题面、过期凭证、抢座时机、取书、课堂点名和敲桌。
`tests/network_test.gd` 验证房主只在同桌范围内转发提醒，`tests/playthrough.gd` 验证地图、键鼠、练习与综测。

## 新增一个校园活动

以食堂为例，按下面的顺序查看代码。

1. 在 `game/places.gd` 定义交互点、半径和地图入口。平面坐标对应 3D 的 X 和 Z。同步检查建筑碰撞、入口宽度和导航终点。
2. 在 `game/data/quest_data.gd` 配置唯一任务 ID、步骤、前置条件、奖励和重复规则。用 `game/player/interaction.gd` 接入附近提示和 E 键。
3. 参考 `game/minigames/cafeteria/`，把规则和画面分开。场景继承 `game/minigames/challenge.gd` 的输入与暂停逻辑，在 `runner.gd` 注册。用完成或放弃信号交还控制权。
4. 在 `game/core/campus_day.gd` 准备输入和处理结果。通过 `game_state.gd` 的 `settle` 校验本次任务凭证。检查重复提交、取消、余额不足和中途退出。新增存档字段要为旧档提供默认值。
5. 共享任务由房主验证参与者、位置与进度。修改网络协议时同步检查 `game/session.gd` 的协议版本，双方使用相同构建。

## 测试与 Windows 导出

```powershell
foreach ($test in 'lesson','core','balance','defense','study') {
    & $engine --headless -s "tests/${test}_test.gd"
    if ($LASTEXITCODE -ne 0) { throw "$test failed" }
}
& $engine --headless --fixed-fps 20 -s tests/playthrough.gd -- --full
& $engine --headless --fixed-fps 20 -s tests/incident_paths.gd
```

在 Godot 的导出模板管理器安装同版本模板后执行完整验证。也可在命令后加 `-Template` 并提供 `windows_release_x86_64.exe` 的绝对路径。运行前关闭占用 UDP 23816 的测试房间。渲染测试会短暂捕获鼠标，请保持测试窗口在前台。

```powershell
.\tests\check_windows.ps1 -Godot $engine -Render
```

成功后检查 `build/windows/下课去哪儿-校园生活.exe`。省略 `-Render` 可做无窗口验证，鼠标捕获与实际截图仍需带渲染复测。

## 提交前

提交相关脚本、场景和 Godot 生成的 UID 文件。排除本地存档、构建、导出模板和缓存。在合并请求中列出复现步骤、测试结果和未测环境，附必要截图，请另一位成员复测。下方为 0.2 版验收记录。

## 项目与验证

Godot 4.8 stable 标准版、GDScript、Compatibility、GodotPhysics3D 和 ENet。检出上述分支，用编辑器导入 project.godot，按 F5 运行。单人存档为 user://campus_day_v1.sav，另有上一次保存的 .bak，照片在 user://相册。

| 入口 | 主要职责 |
| --- | --- |
| campus.gd、campus.tscn | 连接场景、输入、会话与界面 |
| game/core/ | campus_day.gd 串联活动与存档，game_state.gd 统一结算，player_stats.gd、time_manager.gd、save_manager.gd 管理各自的数据 |
| game/data/quest_data.gd、game/quests/quest_manager.gd | 任务定义、状态、进度、追踪、唯一领取凭证 |
| game/npc/people.gd、game/dialogue/ | 角色好感、历史互动、答辩选项和追问 |
| game/minigames/ | runner.gd 与 challenge.gd 管理输入和退出。cafeteria 和 defense 分别包含场景、规则与表现 |
| game/player/、game/student.gd | 附近互动、镜头避障、角色动作与体力 |
| game/campus_world.gd、game/world/、game/places.gd、game/route.gd | 宿舍、食堂、教室、昼夜、活动点与寻路 |
| game/ui/、game/interface.gd、game/map_view.gd | 手机、任务提示、奖励、地图 |
| game/session.gd、game/lesson.gd、game/activities.gd | 房主判定、早八和原有校园活动 |

在本机 RTX 4060 Laptop 上从干净副本导出 x86_64 独立程序并启动。tests/check_windows.ps1 配合匹配的 Godot 控制台程序、Windows release 模板和 -Render 可复测。每次运行生成的日志和截图可在 `build/qa/` 查看。

- 单人实机渲染流程 134 项通过，覆盖拍照保存、交餐、取餐途中读档、答辩和次日恢复。另用两个先后启动的进程验证关闭窗口后的存档恢复。
- 鼠标 22 项通过，在相同屏幕边缘坐标分别转动约 1815 度，支持手机、地图、小游戏和失焦后恢复。
- 同机双进程联机房主 28 项、客机 32 项通过，覆盖私人订单隔离和共同过夜。另测交接、掉线和重新报名。
- 早八规则 15 项、核心系统 20 项通过。答辩覆盖 486 条回答路径和五档成绩。锅铲测试用 100 组抖动对照，静置平均保留 64.8%，定时修正平均保留 84.4%。这是模拟输入结果。
- 本轮另做过 272 条冲刺导航路径检查，无卡住。不同实体电脑、跨网连接、长时间反复游玩及低配置电脑仍需团队实测。

## 下一轮

用两台电脑验证局域网连接、掉线和帧率，收集新玩家对镜头、锅铲、巡视预警和抢座时间的意见。当前为一日循环，重点人物使用简化动作与台词，答辩是离线分支文本，只有单人保存进度，未提供公网房间或多人持久世界。后续可扩展定点投篮、体测分项、宿舍整理、快递、骑行与天气，最后评估学期成长及更多玩家协作。
