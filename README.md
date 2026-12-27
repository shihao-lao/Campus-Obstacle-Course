# 湖北大学 · 武昌校区漫游

0.5.3 每次启动先显示实时校园首页。选择 **开始漫游**，跟随 Kai 从香樟街出发。也可以在 **校园导览** 中选一个地点，按 Enter 直接到那里。校园来自 `hubu_G_v013.blend`。

[0.5.3 视野对比](docs/hubu/scale/wide/compare.png) · [新版出生点](docs/hubu/scale/wide/after/spawn.png)。Kai 的场景身高约 1.53 米，默认跟随距离为 4.80 米，可用滚轮调整。冲刺时视野角从 61° 平滑扩大到 65°，松开后恢复。下方历史截图和动作演示保留原版本的机位和比例。

[![首页 · 香樟街](docs/hubu/title/home.png)](docs/hubu/title/home.png)

**首页操作**　用鼠标或 ↑ ↓、W S 选菜单，Enter 确认。用 ← → 或右下箭头切换实景，右上音符开关配乐。按 Esc 关闭子页面，在首页按 Esc 会询问是否退出。

- **在 Windows 上玩**　解压完整包后双击 [HUBU-Explore.exe](build/windows/HUBU-Explore.exe)，看到首页左下角 v0.5.3 即为新版。
- **在 Godot 里改**　用 Godot 4.8 标准版导入 [project.godot](project.godot)，等待首次导入完成，按 F5。主场景为 [hubu.tscn](scenes/maps/hubu.tscn)。
- **查看资料**　[地图说明和性能实测](HUBU.md) · [编辑与打包](DEVELOPMENT.md) · [实机截图](docs/hubu/README.md) · [原模型与游戏对比](docs/hubu/compare.html)

[同机位人物对照](docs/hubu/character/index.html) · [18 秒动作视频](docs/hubu/student-motion.mp4) · [10 秒交互视频](docs/hubu/interaction.mp4) · [角色模型和许可](CHARACTER.md) · [动作编辑](DEVELOPMENT.md#角色动作)

[![人物更换前后](docs/hubu/character/compare.png)](docs/hubu/character/index.html)

[校园导览](docs/hubu/title/tour.png) · [操作指南](docs/hubu/title/controls.png) · [游戏设置](docs/hubu/title/settings.png) · [暂停菜单](docs/hubu/title/pause.png) · [关于游戏](docs/hubu/title/about.png)

**设置与返回**　设置中可切换画质、显示模式、分辨率、垂直同步和帧率上限，调节音量、鼠标灵敏度和 Y 轴方向。点「应用设置」保存，点「恢复默认」后也需要应用。游戏中按 Esc 可返回主菜单。确认返回会结束本次漫游，重置位置、咖啡和移门，保留设置。

**试试交互**　从出生点往右前方商铺走，靠近遮阳伞下圆桌上的纸杯，放慢脚步，看到「拾取沙湖咖啡」后按 E。按 M、4、Enter 到图书馆广场，沿台阶上去，靠近两侧闭合的玻璃门把手按 E。中间一组门默认开着。走出门扇移动范围再关门。

三杯咖啡的收集数只在本次游玩内有效。现有校园没有可驾驶车辆，F 键未绑定。

![香樟街出生点](docs/hubu/entry.png)

| 操作 | 按键 |
| --- | --- |
| 移动、冲刺、跳跃 | WASD、Shift、空格 |
| 正常步行、快跑 | 按住 X 移动，或按住 Shift + X 移动 |
| 慢走和慢跑之间切换 | Z。慢走时按住 X 可小步靠近目标 |
| 原地左转、右转 | 静止时按 ← 或 → |
| 侧移、后退 | 按住鼠标右键，配合 A、D 或 S |
| 拿咖啡、开关图书馆移门 | 面向物体靠近，看到提示后按 E |
| 蹲下、蹲走 | 按住 Ctrl，配合 WASD。松开后会检查头顶空间 |
| 跳舞 | 站稳后按 G，再按一次结束 |
| 交谈手势 | 站稳后按 T，播放一次。移动或跳跃可中断手势和跳舞 |
| 转动视角、改变距离 | 鼠标移动、滚轮，按住右键拉近 |
| 打开或收起湖北大学平面图 | M |
| 地图缩放、平移、定位 | 滚轮、按住左键拖动、C |
| 选取地点、快速前往 | 地图中按 1 到 9，再按 Enter |
| 回到香樟街 | R |
| 继续、地图、画质、设置、返回主菜单、退出 | Esc |
| 显示帧率、隐藏提示、全屏 | F3、H、F11 |

![校园导览图](docs/hubu/map.png)

平面图沿用提供的原图。可漫游范围以武昌校区三维模型为准，右下角阳逻校区插图仅供查阅。
