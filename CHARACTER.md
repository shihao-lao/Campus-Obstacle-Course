# Kai · 人物资源与授权

在 [Godot 项目](project.godot) 中按 F5，或运行 [Windows 版](build/windows/HUBU-Explore.exe)。识别新版时看窗口标题或 Esc 菜单中的 Kai 0.5.3。已经运行的旧进程需要退出后再启动。

[人物前后对照与视频](docs/hubu/character/index.html) · [运行时角色记录](docs/hubu/results/actor.txt) · [操作与测试](HUBU.md)

## 0.5.3 第三人称视野

[香樟街和体育场对比](docs/hubu/scale/wide/compare.png) · [图书馆和步行对比](docs/hubu/scale/wide/walk.png) · [运行记录](docs/hubu/results/wide-0.5.3.txt)

继续使用原创 Kai。当前人物高度约 1.53 米，碰撞体站高 1.51 米，蹲高 1.30 米，半径 0.237 米。默认视距 4.80 米，垂直视野角 61°，肩部偏移 0.375 米。全速冲刺时镜头向后多移 0.22 米，视野角扩至 65°。贴墙时优先避障，右键保留近距离观察。滚轮可以随时调整视距。

## 0.5.2 人物与校园比例

[同机位实测](docs/hubu/scale/compare-slim.png) 左侧为 0.5.1，右侧为 0.5.2。默认跟随仍为 4.20 米，角色高度缩放到原始模型的 87%（约 1.59 米），宽度和厚度缩放到 80%。香樟街出生点的道路模型横截面约 2.60 米，图书馆入口 30 级台阶共高 4.62 米，均来自 v013 模型，未经现场测量。

碰撞体站高 1.56 米，蹲高 1.34 米，半径 0.246 米。水平步幅与垂直接地分别换算，开门时向前多走 5 厘米。[运行记录](docs/hubu/results/scale-0.5.2.txt)

## 0.5.1 人物尺寸

[实机对比](docs/hubu/scale/compare.png) 左侧是 0.5.0，右侧是 0.5.1。上排为各自的默认跟随视角，下排为图书馆前同机位。碰撞体站立高度 1.69 米、蹲姿高度 1.45 米、半径 0.286 米。默认镜头距离从 3.83 米调整至 4.20 米。脚底探测和步幅按实际缩放换算，行走及奔跑速度不变。

## 之前为什么没有变

0.3 的角色脚本在 `_ready()` 内建立圆柱、立方体和球体，再按各个部位拼成穿绿外套、戴帽子的学生。上次接入的是驱动这些节点的关节动作库。原启动场景没有绑定人物 GLB，旧构建的[运行记录](docs/hubu/results/actor-before.txt)显示有 58 个基础几何体、0 个骨架、0 个蒙皮网格。检查没有发现第二个玩家、隐藏的替代角色或资源加载失败时的回退。

0.4 在 [explorer.tscn](scenes/player/explorer.tscn) 中把 [kai.glb](assets/models/characters/kai.glb) 直接实例化在 `Explorer/Avatar/Kai`。主场景和默认出生点保持原样。物理碰撞由独立的 `Body` 负责。视觉脚本 [student_avatar.gd](scripts/player/student_avatar.gd) 初始化材质和真实骨架，更新面部、朝向和接地投影。[student_motion.gd](scripts/player/student_motion.gd) 从 [student.tres](assets/animations/student.tres) 读取匹配骨骼名的轨道。游戏没有切换旧人物的选项。

## 本次改动入口

| 部分 | 文件 |
| --- | --- |
| 主场景、版本及 Windows 构建 | [project.godot](project.godot)、[export_presets.cfg](export_presets.cfg)、[hubu.tscn](scenes/maps/hubu.tscn)、[hubu.gd](scripts/world/hubu.gd) |
| 人物装配、碰撞、移动和相机 | [explorer.tscn](scenes/player/explorer.tscn)、[explorer.gd](scripts/player/explorer.gd)、[student_avatar.gd](scripts/player/student_avatar.gd) |
| 动作、落脚、地面接触 | [student_motion.gd](scripts/player/student_motion.gd)、[foot_placement.gd](scripts/player/foot_placement.gd)、[ground_contact.tscn](scenes/player/ground_contact.tscn)、[动作库](assets/animations/student.tres) |
| 拾取、移门和按键提示 | [campus_actions.gd](scripts/world/campus_actions.gd)、[library_door.gd](scripts/world/library_door.gd)、[coffee.tscn](scenes/props/coffee.tscn)、[exploration_hud.gd](scripts/systems/exploration_hud.gd) |
| 人物受光和环境 | [daylight.tscn](scenes/maps/daylight.tscn)、[winter_day.tres](assets/environments/winter_day.tres) |
| 导出与检查 | [build_kai.py](tools/hubu/build_kai.py)、[bake_character.gd](tools/hubu/bake_character.gd)、[student_motion.py](tools/hubu/student_motion.py)、[package_windows.py](tools/hubu/package_windows.py)、[check_windows.ps1](tests/check_windows.ps1) 与 [tests 目录](tests) 中的角色、场景和性能测试 |

## 人体、外观与贴图

| 内容 | 来源与处理 |
| --- | --- |
| 身材和脸 | 使用 [MakeHuman 基础资产](https://github.com/makehumancommunity/makehuman/tree/a8bc2d54ff0ac92e78ff71431b1023eda42bf482/makehuman/data) 中的 hm08 人体拓扑、成年男性体型、肌肉、比例和五官形变目标。单独调整下颌、面颊、鼻梁、嘴角、肩宽和发际线。GLB 原始身高约 1.82 米。0.5.1 版本在 Avatar 节点统一缩放到 94%，游戏内约 1.71 米。 |
| 服装 | [MakeHuman System Assets](https://static.makehumancommunity.org/assets/assetpacks/makehuman_system_assets.html) 的 male_casualsuit06 和 shoes05。贴合新体型，分开短袖与牛仔布，重新制作纯色针织材质，保留衣物褶皱法线、阴影细节和鞋面纹理。 |
| 皮肤与五官 | 同一套系统资源中的 `skins/young_asian_male/young_lightskinned_male_diffuse3.png`、short01、high-poly eyes、brown_eye、eyebrow012、eyelashes01。导出包含眉毛、睫毛、眼球、眼睑、耳廓、发片和每只手五指。皮肤微表面法线和粗糙度由底色局部细节与材质参数推导，并非实测扫描。 |
| 绑定 | 使用默认骨架位置与原始顶点权重，缩并辅助骨骼并重新绑定到直立姿势。每个顶点最多 4 个影响，衣物按对应体表权重绑定。59 根骨骼含 30 根手指骨、双眼、上下眼睑和下颌。面部眨眼参考 MakeHuman face-poseunits。 |
| 交付资源 | 8 个蒙皮网格共 106,318 个全细节三角形，GLB 自带 12 张纹理。相邻 PNG 是 Godot 为导入材质提取的资源，需随工程保留。身体、上衣和牛仔裤在运行时均有底色、法线及粗糙度通道。 |

上述图形资产使用 [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/)，参见 [MakeHuman 许可证 C 节](https://github.com/makehumancommunity/makehuman/blob/a8bc2d54ff0ac92e78ff71431b1023eda42bf482/LICENSE.md)。MakeHuman 程序代码另有协议，工程只读取图形资产，未随游戏分发 MakeHuman 程序。校园、导览图仍来自用户提供的文件。角色未使用 GTA 游戏资源或既有角色。

## 动作

[Quaternius Universal Animation Library 1 · Standard](https://quaternius.itch.io/universal-animation-library) 使用 [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/)。从包内 `Unreal-Godot/UAL1_Standard.glb` 选取下列 14 段。转换脚本调整了骨骼局部轴、手掌、手指、躯干、跑姿与腾空摆臂，移除平移根运动。运行时由物理角色决定实际位移。

| 用途 | 原动作 |
| --- | --- |
| 待机、交谈、舞蹈 | Idle_Loop、Idle_Talking_Loop、Dance_Loop |
| 慢步、行走、慢跑、冲刺 | Walk_Formal_Loop、Walk_Loop、Jog_Fwd_Loop、Sprint_Loop |
| 蹲下、蹲走 | Crouch_Idle_Loop、Crouch_Fwd_Loop |
| 起跳、空中、落地 | Jump_Start、Jump_Loop、Jump_Land |
| 操作门把手、拾取 | Interact、PickUp_Table |

快跑按速度混合，后退使用反向步态，侧移、转身和制动结合腿部反向运动学、躯干转动与重心偏移。交互用手臂反向运动学修正接触点。这些状态使用上述素材与程序控制，没有额外的专用动作捕捉文件。

## 可复现的输入

普通运行无需再次下载。重新生成人物时用 [制作脚本](tools/hubu/build_kai.py)、[离线材质烘焙](tools/hubu/bake_character.gd) 和 [重定向脚本](tools/hubu/student_motion.py)。具体命令见 [开发说明](DEVELOPMENT.md#角色动作)。

| 输入 | SHA-256 |
| --- | --- |
| [MakeHuman 数据快照](https://github.com/makehumancommunity/makehuman/archive/a8bc2d54ff0ac92e78ff71431b1023eda42bf482.zip)，本次下载时 master 指向 a8bc2d54ff0ac92e78ff71431b1023eda42bf482。记录的校验值对应当时的 master 压缩包，按提交下载的包根目录名不同 | `d1eda624cc0f5a13f23ac6a938fc3dd58f0819121ba086d6d98daf89a758f486` |
| [系统资产包](https://files.makehumancommunity.org/asset_packs/makehuman_system_assets/makehuman_system_assets_cc0.zip) | `b542127a8e25547c7c29c19f2d1d2adb9a664c80396ecd694095dbc8028a0107` |
| Quaternius Standard ZIP | `cc73fc4e495b82958207316596317a3f40b9fa38065bde1027937452da537724` |
| [转换后的 student.tres](assets/animations/student.tres) | `4bb1d4f6023abafe714a412c191eeace2d90b49b234c81fbd6fa6b7efceffe88` |
| [导出的 kai.glb](assets/models/characters/kai.glb) | `fcae506b872929bcafce42a0b478287163b21589bacf1ca01dc887556e18da81` |
