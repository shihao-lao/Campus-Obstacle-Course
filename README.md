# 湖北大学 · 武昌校区漫游

**0.7.0　秋色双园**　[新学期版 Windows 游戏](build/semester-windows/HUBU-Explore.exe)　·　[任务指南与自测清单](docs/hubu/semester/README.md)　·　[26 秒实机短片](docs/hubu/park/walk.mp4)　·　[18 站环校路线](docs/hubu/park/route.html)　·　[19 个机位对照](docs/hubu/park/index.html)　·　[模型与验收说明](HUBU.md)

在首页选择 **开始漫游**。第一次进入时，Kai 站在图书馆前的校训石旁。转动鼠标看看树梢，沿铺装步道穿过双园，或按 **M** 用湖北大学平面图选地点。全部地点都在同一张 `hubu_L_v019_park.blend` 校园中。

## 新生报到

在校园里按 **M → J → Enter** 前往北门，向金色感叹号走几步，按 **E** 找林老师领取学生证和地图。跟着右侧目标完成五章任务，回北门登记满 **30 学分**。也可以先在校训石附近找头顶有青色感叹号的同学接委托，赚取金币。

[![北门报到与学期目标](docs/hubu/semester/arrival.png)](docs/hubu/semester/README.md)

按 **J** 看手册、追踪委托和调车。耐力耗尽会改为走路，恢复到白线后可以再冲刺。到风华园内街向张阿姨买饮料，按 **Q** 喝。任务保存在本轮漫游中，确认回首页或退出游戏会清空本轮进度。

## 校园骑行与新同学

[打开骑行版 Windows 游戏](build/ride-windows/HUBU-Explore.exe) · [碰撞和人物反应实机短片](build/contact-qa/campus-contacts.mp4) · [自测清单和实机画面](docs/hubu/mobility/README.md)

选择「开始漫游」，在校训石附近转动镜头。靠近小禾按 **E** 闲聊或问路，路过的学生不会触发菜单。按 **M → 6 → Enter** 到求索广场，走到车侧面向车辆，出现提示后按 **F** 上车。**W** 前进，**S** 减速后倒推，**A / D** 转向，**空格** 刹车，鼠标环视。再按 **F** 会先刹停，再自动下车。撞倒后等角色起身，走到车架未倒向的一侧，面向原车按 **F** 扶起。

车会留在停车处，包括地图传送和按 R 返回校训石时。确认返回首页会结束本轮并恢复初始车位。全校固定 98 辆可骑车，其他车保留碰撞。

## 打开游戏

- **Windows**　双击 `build/semester-windows/HUBU-Explore.exe` 打开新学期版。骑行版仍保留在 `build/ride-windows/`。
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

## 用 AI 发布 Windows 版到 GitHub Releases

在 Windows 上用 Codex 等能运行终端命令的 AI 打开项目根目录，复制下面整段即可。版本号会自动读取。**发送这段话即授权 AI 为已推送的 main 提交创建标签并发布 Release。** 如果只想试跑，把最后一步替换成「只生成本地文件和发布说明，不创建标签，不上传，不发布」。

```text
请直接执行以下步骤，为当前仓库发布 Windows x64 玩家版。遵守 AGENTS.md，保留我的本地修改，不自动提交或推送分支。

1. 读取 project.godot 的 config/version 作为 X.Y.Z，核对 export_presets.cfg 的文件版本和产品版本均为 X.Y.Z.0。检查 origin、GitHub 登录状态和发布权限，确认远端没有同名标签或 Release（含草稿）。记录当前提交 SHA。若有未提交或未跟踪的项目文件，或 HEAD 与远端 main 不一致，可以继续本地构建，但不要发布，告诉我需要先处理哪些差异。
2. 检查 Godot 4.8 标准版和匹配的 Windows 导出模板。在项目根目录用 PowerShell 执行以下命令，若引擎位置不同就使用实际路径。
   .\tests\check_windows.ps1 -Godot ".\build\toolchain\engine\Godot_v4.8-stable_win64_console.exe" -Render
3. 只有脚本成功、测试通过且确认本次生成了新 EXE，才把 build/ride-windows/HUBU-Explore.exe 复制到新的发布目录，命名为 HUBU-Explore-vX.Y.Z-Windows-x64.exe。生成配套的 SHA256SUMS.txt。不要复用旧包或上传可编辑工程 ZIP。根据实际提交和测试结果写中文更新说明，附下载、启动方法和已知问题。
4. 发布前再次确认工作区干净、HEAD 和远端 main 仍指向记录的 SHA。检查待发布提交、附件及说明中的敏感信息、素材分发许可和仓库可见性。若检查不完整、存在风险或前面任何条件未满足，停止发布并说明原因，不输出密钥。全部通过后，用 GitHub CLI 或 GitHub 工具在该 SHA 上创建 vX.Y.Z 标签和 Release 草稿，上传 EXE 和 SHA256SUMS.txt，核对附件名称、大小和校验值后发布。不要覆盖已有版本。最后返回 Release 链接、玩家下载链接、提交 SHA、SHA-256 和测试摘要。
```

构建细节见[开发说明](DEVELOPMENT.md#windows-构建和测试)和[Windows 测试脚本](tests/check_windows.ps1)。如需另外提供可编辑工程，先确认原始素材允许再分发，再用[打包脚本](tools/hubu/package_windows.py)生成新 ZIP。
