# 湖北大学武昌校区漫游

**直接玩**　打开本机的 [HUBU-Explore.exe](build/windows/HUBU-Explore.exe)。每次启动先看到 [0.5.0 首页](docs/hubu/title/home.png)。选择开始漫游后从一期 B 栋门前的香樟街出发，或从导览图选择其他起点。

**接着编辑**　用 Godot 4.8 标准版导入 [project.godot](project.godot)。首次打开需要等待模型和贴图导入完成。打开 [hubu.tscn](scenes/maps/hubu.tscn) 可以编辑整张地图，按 F5 运行。压缩包包含 Windows 游戏、Godot 工程、GLB、贴图和核验资料，未包含编辑器、导入缓存或 Blender 原件。日常编辑无需安装 Blender。

[角色前后对照](docs/hubu/character/index.html)　·　[角色资源和许可](CHARACTER.md)　·　[实机相册](docs/hubu/README.md)　·　[同机位拖动对比](docs/hubu/compare.html)　·　[模型核验记录](docs/hubu/results/model.json)　·　[自动测试记录](docs/hubu/results/final-playtest.txt)

![漫游出生点](docs/hubu/entry.png)

## 怎样逛校园

| 想做的事 | 操作 |
| --- | --- |
| 移动、冲刺、跳跃 | WASD、按住 Shift、空格 |
| 正常步行、快跑 | 按住 X 移动，或按住 Shift + X 移动 |
| 慢走和慢跑之间切换 | Z。慢走时按住 X 可小步靠近目标 |
| 原地左转、右转 | 静止时按 ← 或 → |
| 侧移、后退 | 按住鼠标右键，配合 A、D 或 S |
| 拿咖啡、开关图书馆移门 | 面向物体靠近，看到提示后按 E |
| 蹲下、蹲走 | 按住 Ctrl，配合 WASD。松开后会检查头顶空间 |
| 跳舞 | 站稳后按 G，再按一次结束 |
| 交谈手势 | 站稳后按 T，播放一次。移动或跳跃可中断手势和跳舞 |
| 改变镜头 | 移动鼠标，滚轮调距离，按住右键拉近 |
| 展开和收起校区图 | M。Esc 也能收起 |
| 查看地图细节 | 滚轮缩放、按住左键拖动，C 定位，Home 显示全图 |
| 设目的地 | 左击主校区范围内的点，收起地图后看方向和直线距离。右击或按 Delete 清除 |
| 快速到达 | 在地图上按 1–9 或选择右侧地点，按 Enter 或点「前往」 |
| 回到出生点 | R。跌出场地时也会自动返回 |
| 继续漫游、地图、画质、设置、返回主菜单和退出游戏 | Esc |
| 隐藏提示、查看帧率、全屏 | H、F3、F11 |

**试试交互**　从出生点往右前方商铺走，靠近遮阳伞下圆桌上的纸杯，放慢脚步，看到「拾取沙湖咖啡」后按 E。按 M、4、Enter 到图书馆广场，沿台阶上去，靠近两侧闭合的玻璃门把手按 E。中间一组门默认开着。走出门扇移动范围再关门。

三杯咖啡的收集数只在本次游玩内有效。现有校园没有可驾驶车辆，F 键未绑定。

[查看动作演示](docs/hubu/student-motion.mp4)。默认慢跑，Z 可切换成慢走。跳跃自动衔接起跳、腾空和落地，跑动中落地会跟上下一步。交谈手势只播放动作。打开地图或暂停菜单时，人物动作也会暂停。蓝点显示当前位置和视角，橙色标记是目的地。地图沿用提供的 [1920 × 1418 PNG](assets/textures/hubu/campus_plan.png)，保留图例与右下角阳逻校区插图。可玩范围取自武昌校区模型。右下角插图、模型外的道路和部分扩建区域无法进入。自定义标记只提供方向和距离，遇到楼房需绕行。

![展开地图](docs/hubu/map.png)

推荐先沿香樟街穿过风华园，到篮球场一侧的路口，再沿宿舍区外的道路前往图书馆。图书馆正面可以连续走上 30 级台阶，从中央门洞进入门厅。校史馆也有可通行的门洞。大部分外围建筑在 v013 中只有外立面，新增的门牌用于辨认楼栋，不代表有可进入的室内。

## 地图来源与取舍

使用原文件 `hubu_G_v013.blend` 的副本，Blender 5.3.1 禁用自动脚本执行后读取。引擎沿用本机 Godot 4.8.stable.official.6b1d9928d。没有使用专用 Blender 或 Godot MCP。游戏运行时直接加载 Godot 导入资源。原场景已有完整布局，保留建筑、道路、街道细节和场地边界。主菜单和漫游共用同一个校园。

| 检查项 | 原模型与导入结果 |
| --- | --- |
| 尺寸和坐标 | 米制，比例 1。Blender 的 X、Y、Z 转为 Godot 的 X、Z、−Y。可见包围盒约 924.37 × 1,074.80 米，高差约 61.61 米。场地多边形约 51.22 公顷 |
| 层级与原点 | 共 2,173 个对象，含 1,999 个网格对象、121 个空物体、40 台相机、13 盏灯。2,062 个对象有父级。导出时按原集合分组，将父级影响写进世界矩阵，保留每个网格的局部坐标和原点 |
| 可见性与网格 | 原有 373 份网格数据，1,902 个可见且参与渲染的网格对象。沿用原文件的隐藏状态，未启用另外 97 个对象。按实例统计有 11,087,310 个顶点、8,529,780 个面，三角化后 10,572,042 个三角形 |
| 法线 | 导出时纠正两处闭合屋面朝内的绕序与法线，略去招牌轮廓中的 4 个零面积三角形。Godot 的全细节网格实测为 10,572,038 个三角形。开放表面未统一强制翻面 |
| UV 和材质 | 373 份网格中 136 份有 UV，其中 5 份有两套，237 份无 UV。原文件有 195 种材质、110 张已打包图片，游戏分区引用 187 种材质，使用 72 张底色、35 张法线、18 张通道贴图 |
| 修改器、骨骼与动画 | 评估了场地的一个实体化修改器。原文件没有骨架或动作，玩家使用独立的[Kai 角色](assets/models/characters/kai.glb)，具备 59 根骨骼和 [Quaternius 的 14 段动作](CHARACTER.md#动作) |
| 导览图 | 图片文件逐字节复制。基于 63 个地标做旋转、尺度和局部偏差校准。示意图与模型之间存在真实差异，无法保证某一楼门在图上的位置精确 |

[导出脚本](tools/hubu/export_scene.py) 保留硬边、UV 接缝、树木顶点色和共享几何。对该文件中的混合颜色、粗糙度映射和凹凸信号做贴图转换。由高度推算法线时采用近似铺贴尺度。金属度、粗糙度和遮蔽使用分通道纹理，树叶做透明裁切，玻璃、反射和间接光为实时近似。阴影和玻璃等效果与 Cycles 原图有差别。纹理无损导入并启用多级纹理，未对原件做减面或缩图。

外围规划模型增加可移除的铺地、绿化、座椅、路灯、门牌、围栏与体育设施。行道树、长椅和材质纹理复用原校园资源。入口装饰、球网、场线和外围种植是游戏布景，未向现场测绘核实。

## 在哪里修改

| 修改目标 | 入口 |
| --- | --- |
| 总场景、出生点、分区开关 | [scenes/maps/hubu.tscn](scenes/maps/hubu.tscn) 中的 Explorer、CampusLayout、Landscape。若修改出生点，需同步更新导览表第一个落点 |
| 宿舍、商街、图书馆 | [scenes/buildings](scenes/buildings) |
| 球场、街道、布景 | [scenes/props](scenes/props)。可在 landscape.tscn 中关闭分项，重新运行查看变化。关闭 CampusLayout 的 detailed_surfaces 可恢复规划层的原色 |
| 玩家、相机与碰撞 | [explorer.tscn](scenes/player/explorer.tscn)、[explorer.gd](scripts/player/explorer.gd)、[import_district.gd](scripts/world/import_district.gd) |
| 校区图和九个落点 | [campus_map.gd](scripts/systems/campus_map.gd)、[campus_atlas.gd](scripts/world/campus_atlas.gd)、[plan_anchors.gd](scripts/world/plan_anchors.gd) |
| 阳光、雾、间接光和天空 | [daylight.tscn](scenes/maps/daylight.tscn)、[winter_day.tres](assets/environments/winter_day.tres)、[shaders](shaders) |
| 原始导入层 | [assets/models/hubu](assets/models/hubu) 下九个 GLB 共同引用 [surfaces](assets/textures/hubu/surfaces) 中的图片。移动 GLB 时需保留相对路径 |

模型分区包括地基与路面、建筑群、公寓、图书馆、街道、树冠、风华园、商铺和篮球场。场景按区组织，一次加载。Godot 导入时生成 LOD、简化分区碰撞和遮挡体，121 组原模型重复物体使用 MultiMesh。新增布景按空间分组。使用斜坡碰撞让楼梯可连续行走，摄像机采用球形扫掠和射线检查。大部分高处不可达的装饰没有独立碰撞。

默认使用 Forward+、实时太阳阴影、环境遮蔽、屏幕空间间接光、天空反射、AgX 色调映射和距离雾。标准画质用时间抗锯齿，窗口不超过 250 万像素时另开 2 倍多重采样。精细档开启 4 倍多重采样、屏幕空间反射和 SDFGI，全局光照体积排除密集树冠以减少过暗遮蔽。流畅档缩短实时阴影视距并降低屏幕空间效果开销。

## 0.5.0 首页验收

[导出程序的运行记录](docs/hubu/results/title-0.5.0.txt) · [首页与子页面截图](docs/hubu/README.md)

在本机 Windows 上两次无参数启动均进入首页，玩家被冻结，首页相机启用。用导出包运行 1080p 首页测试共 87 项通过，包含五轮进入与返回。另起进程验证设置与首页共 4 项通过。六种窗口尺寸和 F11 切换在源码版实测。主场景和路线 324 项、连续交互路线 90 项、路坎 63 项、带截图的交互 31 项通过。画质连续切换 12 次后正常恢复行走。

## 0.4.0 历史实测

在 Windows x64、NVIDIA GeForce RTX 4060 Laptop GPU 上独立启动 0.4.0 导出程序 205 帧并正常退出。用 Godot 4.8 的 `--main-pack` 加载同一 EXE 的内嵌资源执行测试和游戏截图。角色[运行记录](docs/hubu/results/actor.txt)显示 1 个骨架、8 个蒙皮网格、0 个基础几何体，资源为 `res://assets/models/characters/kai.glb`。保留了旧版对照图供查验。

| 测试 | 结果 |
| --- | --- |
| [主场景和路线](docs/hubu/results/final-playtest.txt) | 323 项通过，累计路线 951.6 米。包括人物结构与材质、动作轨道、转向、斜向速度、低顶蹲行、跳跃落地、镜头回缩、跌落恢复、九个落点、菜单、地图、台阶、图书馆门厅等。 |
| [交互](docs/hubu/results/interactions.txt) | 渲染模式 31 项通过，包括 5 张截图、拿杯子、暂停恢复、重复拾取限制、移门碰撞、进门、关门防夹和中途重生。无截图模式共 26 项。 |
| [连续交互路线](docs/hubu/results/route.txt) | 从默认出生点用模拟键鼠收齐 3 杯咖啡，按 M、4、Enter 前往图书馆，走上台阶，从内外两侧开关、穿过三组门。全程通过 90 项检查。 |
| [路边双级矮坎](docs/hubu/results/kerb.txt) | 对第一张咖啡桌前的实际路坎，用 7 种速度、3 个方向和 3 个起步偏移复测，共 63 组。 |
| [脚底接触](docs/hubu/results/foot-contact.txt) | 14 组方向和速度组合。在 60 Hz 平地测试中，两帧同一鞋底采样点均低于 7 毫米时，1.72 米/秒步行的平均水平偏移为每帧 0.76 毫米，8.4 米/秒冲刺为 3.46 毫米。冲刺中所有离地不足 25 毫米的近地帧平均偏移为 6.92 毫米。 |
| [画质切换](docs/hubu/results/quality.txt) | 1080p 从菜单连续切换 12 次，能恢复行走。 |
| [动作回放](docs/hubu/results/motion.txt) | 18 秒固定时间步长，1,080 帧，包含 14 种运行状态。与素材片段数量分开统计。 |
| [交互回放](docs/hubu/interaction.mp4) | 10 秒，600 帧，含接近、提示、拾取、开门和走入门厅。[动作记录](docs/hubu/results/interaction-video.txt) |

下表为最终 Windows 版内嵌资源的标准画质测试。使用 Vulkan、Forward+，帧率上限 90 FPS，开启垂直同步。九个地点各预热 60 帧，五处行走或奔跑，四处原地转动视角。以两次绘制完成信号的实际间隔计算，不包含初次加载或切换地点时的开销。

| 分辨率 | 采样 | 平均 FPS | 香樟街平均 FPS | 第 99 百分位帧时 | 最慢帧 | 超过 16.67 毫秒 |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| [1280 × 720](docs/hubu/results/final-720.txt) | 36.04 秒，3,245 帧 | 90.0 | 90.3 | 13.83 ms | 15.47 ms | 0.00% |
| [1920 × 1080](docs/hubu/results/final-1080.txt) | 63.04 秒，5,598 帧 | 88.8 | 83.1 | 14.07 ms | 15.49 ms | 0.00% |
| [2560 × 1440](docs/hubu/results/final-1440.txt) | 45.03 秒，3,884 帧 | 86.3 | 73.7 | 17.60 ms | 19.23 ms | 2.09% |

1080p 这一轮 5,598 帧均在 16.67 毫秒内完成。1440p 仍有少量慢帧。精细档验证了画面和切换，未做同等时长的基准测试。测试使用程序注入输入和自动路线，未逐一检查所有房间、每个三角面、每个碰撞角度或其他电脑。1,575 个测试点的地图坐标往返最大误差为 0.0137 米，这不衡量平面图与真实校园的偏差。

### 图形设备异常与备用启动方式

另一次[解除帧率上限并关闭垂直同步的测试](docs/hubu/results/stress-interrupted.txt)在体育场报出 Vulkan 错误 -4，Godot 测试进程异常退出。Windows 同时记录了 nvlddmkm 事件 153、nvoglv64.dll 异常和 [LiveKernelEvent 141](https://learn.microsoft.com/en-us/windows-hardware/drivers/debugger/bug-check-0x141---video-engine-timeout-detected)。当时驱动为 610.91。可以确认图形引擎响应超时，具体诱因尚未确定。未更改驱动、注册表或系统设置。失败样本单独保留，不纳入上表。

随后使用默认游戏设置[单独重跑体育场](docs/hubu/results/field-recheck.txt) 12.01 秒，跑过约 100 米，平均 90 FPS。上表为重新测量的整条路线，不能排除长时间运行中再次发生设备错误。

使用 Godot [渲染驱动选项](https://docs.godotengine.org/en/stable/tutorials/editor/command_line_tutorial.html)单独启动同一个 [Windows EXE](build/windows/HUBU-Explore.exe)，[Direct3D 12](docs/hubu/results/d3d12.txt) 模式运行 315 帧后正常退出。如果默认启动遇到同类问题，可以从工程根目录的 PowerShell 运行下方命令。该参数仅对这次启动生效。

~~~powershell
& '.\build\windows\HUBU-Explore.exe' --rendering-driver d3d12 --max-fps 60
~~~

## 复测与重新导出

在项目根目录的 PowerShell 执行。若使用独立安装的 Godot，请把第一行换成该机的控制台程序路径。首次从源码包解压时可直接在 Godot 编辑器导入项目。

```powershell
$engine = '.\build\toolchain\engine\Godot_v4.8-stable_win64_console.exe'
& $engine --path . --headless --import
& $engine --path . --headless --fixed-fps 60 -s tests/hubu_playtest.gd -- campus-qa
& $engine --path . --resolution 1920x1080 -s tests/hubu_benchmark.gd -- campus-qa duration=7 render_size=1920x1080
& $engine --path . -s tests/hubu_walk.gd -- campus-qa
& $engine --path . -s tests/hubu_compare.gd -- campus-qa
```

如需重新从 v013 生成资产，请在工程的副本操作。使用 Blender 5.3.1，在工程根目录对同一份模型副本依次运行 [inspect_scene.py](tools/hubu/inspect_scene.py) 和 [export_scene.py](tools/hubu/export_scene.py)。两次都使用 `--background --factory-startup --disable-autoexec`。随后用带 NumPy、Shapely 2.x 的 Python 运行 [site_layout.py](tools/hubu/site_layout.py)。脚本会重生成 GLB、贴图、边界和种植数据。改动导入脚本后，在 Godot 中选中九个 GLB 重新导入。原相机渲染通过 [reference.py](tools/hubu/reference.py) 完成，镜头参数在 [hubu_views.json](tests/hubu_views.json)。转换逻辑针对 v013 的材质节点、集合名和对象名编写。
