# 湖北大学 · 武昌校区漫游

**0.7.0　秋色双园**　[复制 AI 下载启动提示词](#让-ai-下载并启动游戏)　·　[任务指南与自测清单](docs/hubu/semester/README.md)　·　[26 秒实机短片](docs/hubu/park/walk.mp4)　·　[18 站环校路线](docs/hubu/park/route.html)　·　[19 个机位对照](docs/hubu/park/index.html)　·　[模型与验收说明](HUBU.md)

在首页选择 **开始漫游**。第一次进入时，Kai 站在图书馆前的校训石旁。转动鼠标看看树梢，沿铺装步道穿过双园，或按 **M** 用湖北大学平面图选地点。全部地点都在同一张 `hubu_L_v019_park.blend` 校园中。

## 新生报到

在校园里按 **M → J → Enter** 前往北门，向金色感叹号走几步，按 **E** 找林老师领取学生证和地图。跟着右侧目标完成五章任务，回北门登记满 **30 学分**。也可以先在校训石附近找头顶有青色感叹号的同学接委托，赚取金币。

[![北门报到与学期目标](docs/hubu/semester/arrival.png)](docs/hubu/semester/README.md)

按 **J** 看手册、追踪委托和调车。耐力耗尽会改为走路，恢复到白线后可以再冲刺。到风华园内街向张阿姨买饮料，按 **Q** 喝。任务保存在本轮漫游中，确认回首页或退出游戏会清空本轮进度。

## 校园骑行与新同学

[下载并启动游戏](#让-ai-下载并启动游戏) · [碰撞和人物反应实机短片](build/contact-qa/campus-contacts.mp4) · [自测清单和实机画面](docs/hubu/mobility/README.md)

选择「开始漫游」，在校训石附近转动镜头。靠近小禾按 **E** 闲聊或问路，路过的学生不会触发菜单。按 **M → 6 → Enter** 到求索广场，走到车侧面向车辆，出现提示后按 **F** 上车。**W** 前进，**S** 减速后倒推，**A / D** 转向，**空格** 刹车，鼠标环视。再按 **F** 会先刹停，再自动下车。撞倒后等角色起身，走到车架未倒向的一侧，面向原车按 **F** 扶起。

车会留在停车处，包括地图传送和按 R 返回校训石时。确认返回首页会结束本轮并恢复初始车位。全校固定 98 辆可骑车，其他车保留碰撞。

## 打开游戏

- **Windows**　[复制下方提示词](#让-ai-下载并启动游戏)交给 Agent 自动下载并启动。已有玩家版的可以直接双击游戏 EXE。
- **Godot**　用 Godot 4.8 标准版导入 [project.godot](project.godot)，首次导入结束后按 F5。主场景为 [hubu.tscn](scenes/maps/hubu.tscn)，常规编辑无需 Blender。参见[开发说明](DEVELOPMENT.md)。
- **首页**　鼠标或 ↑ ↓、W S 选菜单，Enter 确认，← → 切换六处实景。右上角音符开关配乐。按 V 可以直接进入三号场 3V3。
- **设置**　Esc 打开暂停菜单。可调画质、显示模式、分辨率、垂直同步、帧率上限、声音、鼠标灵敏度和 Y 轴方向。点击「应用设置」后保存。确认返回首页会结束本次漫游，重置位置、收集和移门。

[首页](docs/hubu/park/gameplay/home.png)　·　[导览](docs/hubu/park/gameplay/tour.png)　·　[操作](docs/hubu/park/gameplay/controls.png)　·　[设置](docs/hubu/park/gameplay/settings.png)　·　[暂停](docs/hubu/park/gameplay/pause.png)

## 先去这几处

[离线环校导览](docs/hubu/park/route.html)收录了一条实测能跑通的 2.95 公里环线。点图钉或站名能看 18 个地点的实机画面，按 ← → 切换。图钉数字与 M 键地图对应。

| 去哪儿 | 怎么走 | 可以做什么 |
| --- | --- | --- |
| 北门 | M → 0 → ↓ → ↓ → Enter | 面向石狮之间的铁门按 W，门扇会向校内开启，离开后会合上 |
| 湖大林下 | M → 0 → ↓ → Enter | 在红枫和银杏间看 I ♥ HUBU 景观字 |
| 图书馆 | M → 4 → Enter | 沿台阶上平台。靠近两侧玻璃门把手按 E，离开门扇范围再关门。中门可直接通行 |
| 风华园 · 香樟街 | M → 1 → Enter | 沿右前方商铺走到遮阳伞下，放慢脚步，看到「拾取沙湖咖啡」按 E，共三杯 |
| 一号体育场 | M → 7 → Enter | 在小林旁按 E 再按 2，顺着跑道上的金色标记计时一圈 |
| 一期篮球场 | M → 3 → Enter | B 自由练习，E 和阿泽交谈，V 进入 3V3 |

[![按 M 展开的地图](docs/hubu/park/gameplay/map.png)](docs/hubu/park/gameplay/map.png)

地图有 18 个落点。Tab 或左右键换页，↑ ↓ 选择，Enter 前往。点图中校园内的空白处可设置步行目标，按 M 返回游戏看方向和距离。平面图使用提供的 1920 × 1418 原图，路网经过示意性简化。可漫游范围以武昌校区模型为准，右下角的阳逻校区插图仅供查阅。

## 漫游操作

| 操作 | 按键 |
| --- | --- |
| 走路、跑步 | WASD 走路，按住 Shift 跑步，松开 Shift 恢复走路 |
| 跳跃、蹲下 | 空格、按住 Ctrl |
| 原地左转、右转 | 静止时按 ← 或 → |
| 侧移、后退 | 按住鼠标右键，配合 A、D 或 S |
| 转动视角、改变距离、聚焦 | 鼠标移动、滚轮、按住右键 |
| 交互 | 靠近并面向目标，看到提示后按 E |
| 学期手册、喝饮料、上下车 | J、Q、F |
| 定位主线或轮流定位已接委托 | 地图中按 J 或 K，再按 Enter 前往。限时委托途中不能传送 |
| 跳舞、交谈手势 | 站稳后按 G 或 T，移动或跳跃可中断 |
| 显示或收起平面图 | M |
| 地图缩放、平移、定位、复位、清除标记 | 滚轮、左键拖动、C、Home、Delete |
| 直接选取前九个地点或校训石 | 地图中按 1–9 或 0，再按 Enter |
| 回到校训石 | R，限时委托期间暂停使用 |
| 暂停、返回首页或退出 | Esc |
| 显示帧率、隐藏提示、全屏 | F3、H、F11 |

Kai 沿用之前调小的身材与 4.80 米跟随距离。冲刺时视野角从 61° 扩大到 65°，松开后恢复。右键可拉近观察。

[角色模型与许可](CHARACTER.md)　·　[动作编辑](DEVELOPMENT.md#角色动作)　·　[新版和历史相册](docs/hubu/README.md)

### 三号场 3V3

从首页按 V 或点「3V3 篮球赛」，选规则后按 Enter。比赛中按 F 切换镜头、Q 传球。回到校园后 F 用于上下车，Q 用于喝饮料。

[操作和比赛规则](docs/basketball/README.md)　·　[比赛录像](docs/basketball/3v3.mp4)　·　[六种出手](docs/basketball/actions.mp4)　·　[动作来源与许可](docs/basketball/MOCAP.md)　·　[比赛测试](docs/basketball/QA.md)

## 让 AI 下载并启动游戏

在 Windows x64 电脑上，把下面整段复制给能联网、下载文件和运行程序的 Agent。无需提前打开项目目录。首次从源码运行时需要下载并导入校园模型，请耐心等待。

```text
请在我这台 Windows x64 电脑上下载并启动《湖北大学·武昌校区漫游》，直接执行，直到看到游戏主菜单。仓库是 https://github.com/shihao-lao/Campus-Obstacle-Course 。

1. 使用当前用户的 %LOCALAPPDATA%\HUBU-Explore 目录，按版本分别存放。已有同一版本且校验通过就复用，游戏已运行就切到现有窗口。不要覆盖我的文件，也不要修改或推送仓库。
2. 先查 https://api.github.com/repos/shihao-lao/Campus-Obstacle-Course/releases/latest 。如果有正式版，下载该版本附件中的 HUBU-Explore-vX.Y.Z-Windows-x64.exe 和 SHA256SUMS.txt，版本号取实际标签。用 PowerShell 的 Get-FileHash -Algorithm SHA256 核对对应文件的校验值，一致后直接启动 EXE。校验失败就停止并告知我。
3. 如果公开仓库的 latest 接口返回 404，或正式版没有 Windows 玩家包，直接从源码运行。优先用 git clone --depth 1 --branch main https://github.com/shihao-lao/Campus-Obstacle-Course.git "<新目录>" 下载，记录提交号。没有 Git 时，下载 https://github.com/shihao-lao/Campus-Obstacle-Course/archive/refs/heads/main.zip 并解压。以包含 project.godot 的目录为项目目录。
4. 源码运行使用 Godot 4.8 标准版。优先复用本机匹配的引擎，否则从 https://github.com/godotengine/godot-builds/releases/download/4.8-stable/Godot_v4.8-stable_win64.exe.zip 下载便携版。核对 ZIP 的 SHA-256 为 a7e86c1dcbf8a1846f5f26c3d35a2bdd222459b5fc74c52f13f4422941e38001 后解压。先用引擎执行 --headless --path "<项目目录>" --import，等待资源导入成功，再用同一引擎执行 --path "<项目目录>" 启动游戏窗口。无需安装导出模板或打开编辑器。
5. 下载大文件时允许重定向并留足时间。如果引擎直链超时且本机已配置 GitHub CLI，可在新目录执行 gh release download 4.8-stable -R godotengine/godot-builds -p "Godot_v4.8-stable_win64.exe.zip"，仍须核对上述摘要。不要从第三方镜像下载或关闭系统防护。
6. 确认游戏窗口出现且进程稳定运行，能查看屏幕时确认显示“开始漫游”。保持游戏打开，告诉我版本或提交号、保存位置和下次启动方法。如果系统拦截或启动失败，保留安全设置，说明具体原因和已完成的步骤。
```
