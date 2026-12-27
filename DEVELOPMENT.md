# 武昌校区漫游开发说明

项目使用 Godot 4.8 标准版、GDScript 和 Forward+。用 Godot 打开项目根目录的 [project.godot](project.godot)，首次扫描会从九个校园 GLB、Kai 人物 GLB 和配套贴图生成本地缓存。常规编辑不需要 Blender 或 Python。

## 从主场景开始

| 工作 | 入口 |
| --- | --- |
| 摆放分区和玩家 | [hubu.tscn](scenes/maps/hubu.tscn) |
| 切换步行、地图、暂停，设置画质 | [hubu.gd](scripts/world/hubu.gd) |
| 调整玩家运动和相机 | [explorer.gd](scripts/player/explorer.gd) |
| 调整外观与骨架绑定 | [explorer.tscn](scenes/player/explorer.tscn)、[kai.glb](assets/models/characters/kai.glb)、[student_avatar.gd](scripts/player/student_avatar.gd) |
| 双脚与地面贴合、接触阴影 | [foot_placement.gd](scripts/player/foot_placement.gd)、[ground_contact.tscn](scenes/player/ground_contact.tscn) |
| 圆桌咖啡和图书馆移门 | [campus_actions.gd](scripts/world/campus_actions.gd)、[library_door.gd](scripts/world/library_door.gd)、[coffee.tscn](scenes/props/coffee.tscn) |
| 调整动作、步幅、切换时长与落地 | [student_motion.gd](scripts/player/student_motion.gd)、[student.tres](assets/animations/student.tres) |
| 修改暂停菜单和目的地指引 | [exploration_hud.gd](scripts/systems/exploration_hud.gd) |
| 修改 M 键地图与落点 | [campus_map.gd](scripts/systems/campus_map.gd)、[campus_atlas.gd](scripts/world/campus_atlas.gd) |
| 分区导入、物件实例化、碰撞 | [import_district.gd](scripts/world/import_district.gd)、[linked_batch.gd](scripts/world/linked_batch.gd) |
| 修改环境和表面 | [daylight.tscn](scenes/maps/daylight.tscn)、[winter_day.tres](assets/environments/winter_day.tres)、[shaders](shaders) |

修改 GLB 导入逻辑后，请在 Godot 文件系统里选择对应的 GLB 并重新导入。单独编辑某栋建筑时，可优先改 [scenes/buildings](scenes/buildings) 的外层场景，避免重新导入覆盖改动。原模型导出步骤和材质处理见 [HUBU.md](HUBU.md)。

## 首页与漫游

[主场景](scenes/maps/hubu.tscn) 只实例化一份校园。正常启动经过 [hubu.gd](scripts/world/hubu.gd) 的 HOME，冻结角色并切换到 MenuCamera。TOUR 和游戏内 MAP 共用 [导览图](scripts/systems/campus_map.gd)，关闭导览回首页，关闭地图继续漫游。进入游戏和结束本轮时，Curtain 遮挡镜头切换并拦截输入。返回首页会重置角色、标记、提示、咖啡与移门。

| 调整内容 | 文件 |
| --- | --- |
| 菜单交互与弹窗 | [场景](scenes/ui/main_menu.tscn) · [主菜单](scripts/ui/main_menu.gd) |
| 字体、布局与操作指南 | [标题绘制](scripts/ui/title_art.gd) · [说明页](scripts/ui/menu_info.gd) |
| 镜头与淡入淡出 | [menu_camera.gd](scripts/ui/menu_camera.gd) 的 VIEWS 引用真实落点，16 秒切换一次 |
| 设置 | [设置界面](scripts/ui/settings_menu.gd) · [存取和应用](scripts/systems/settings_manager.gd) |
| 配乐、环境声与按键声 | [audio_manager.gd](scripts/systems/audio_manager.gd) · [音频目录](assets/audio) |

显示采用 1280 × 720 逻辑画布，按 16:9 等比缩放。窗口分辨率受可用桌面限制。全屏保留屏幕原生 UI，按目标高度调节 3D 渲染比例，范围 0.25–2 倍。音量、画质、控制与窗口设置使用 `user://campus.cfg`，不保存游戏进度。标题使用系统行楷、楷体、宋体等回退字体。配乐《课后》和林间环境声由 OpenAI Sound 生成，做了淡入淡出与音量处理，提示音由程序合成。

## 角色动作

0.4.0 在 Explorer/Avatar 下直接实例化 Kai。场景中的 Body 只承担物理碰撞。真实骨架路径为 `Avatar/Kai/Kai/Skeleton3D`。角色共 59 根骨骼、8 个蒙皮网格。运行时的 [动作库](assets/animations/student.tres) 含 14 段动作，每段使用相同顺序的 52 条旋转轨道和一条髋部位移轨道。另有 7 根面部骨骼，控制视线、眨眼和说话时的下颌。资源与许可见 [CHARACTER.md](CHARACTER.md)。

- [控制器](scripts/player/explorer.gd) 在物理帧内处理移动、转向、跳跃、蹲下和起身净空。默认慢跑 4.10 米/秒，Z 慢走 1.32，X 步行 1.72，慢走时按住 X 为 0.82，Shift + X 快跑 6.20，Shift 冲刺 8.40，Ctrl 蹲走 1.05。按住鼠标右键可侧移和后退。←、→ 控制原地转身。
- [状态机](scripts/player/student_motion.gd) 用实际速度限制步幅进度，按相同相位混合邻近步态，用四元数插值过渡到新姿势。冲刺松键、转向、腾空、下落预判和落地都有过渡。位移由 CharacterBody3D 负责，动作轨道不推着玩家穿墙。
- [双脚控制](scripts/player/foot_placement.gd) 向两只脚下方分别投射射线，以地面法线、鞋跟和前掌接触点估算踝关节目标，再用两段式反向运动学调整髋、膝、脚和脚趾。测试见[脚底接触记录](docs/hubu/results/foot-contact.txt)。碰撞斜坡与可见的阶梯之间仍可能有小偏差。
- [跟随镜头](scripts/player/explorer.gd) 在肩膀右侧，球形扫掠加射线检测墙体。空间不足时立刻缩短，自由时逐步恢复。普通视野 57°，冲刺最高 63.2°，右键聚焦 46°。贴墙至镜头进入肩膀时会临时隐藏人物。
- [交互](scripts/world/campus_actions.gd) 从原场景里找桌子与三组门，按距离、角色朝向、相机朝向和遮挡筛选目标。E 触发走近、转身、伸手、接触和恢复。开关门时仅移动原门扇，碰撞随门移动。进入地图或菜单时动作暂停，重生时取消。改动原始校园分区的网格名或层级时，同步检查这里的查找路径。

### 重生成人物资源

已有 GLB 和动作可直接编辑和游玩。只有重新塑形、烘焙或转动作时才需要下面的步骤。请在项目副本中执行，脚本会写入人物 GLB 和动作库。按 [输入记录](CHARACTER.md#可复现的输入) 准备 MakeHuman 数据、系统包、Quaternius Standard 包，分别保存成对应路径。此次复现环境使用 Python 3.12.12、NumPy 2.5.2、SciPy 1.18.1 和 Godot 4.8。

~~~powershell
$godot = '.\build\toolchain\engine\Godot_v4.8-stable_win64_console.exe'
python tools/hubu/build_kai.py build/urban/makehuman.zip build/urban/system.zip --prepare
& $godot --path . --headless -s tools/hubu/bake_character.gd
python tools/hubu/build_kai.py build/urban/makehuman.zip build/urban/system.zip
python tools/hubu/student_motion.py build/motion/standard.zip
& $godot --path . --headless --import
~~~

替换嵌入贴图后，核对人物目录中提取的 PNG 和导入选项。用 [角色测试](tests/character_views.gd) 检查实际加载的资源、骨架数量和各角度画面。请保留 [入口场景](scenes/player/explorer.tscn) 的人物引用和动画路径。

## Windows 构建和测试

以下命令从工程根目录运行。此工作区已备有工具。若使用解压包，请将引擎路径换成本机 Godot 4.8 控制台程序，使用编辑器安装导出模板后可省略 -Template 参数。

~~~powershell
$godot = '.\build\toolchain\engine\Godot_v4.8-stable_win64_console.exe'
$template = '.\build\toolchain\templates\windows_release_x86_64.exe'
& $godot --path . --headless --import
& $godot --path . --headless --fixed-fps 60 -s tests/title_menu.gd
& $godot --path . --audio-driver Dummy --fixed-fps 60 -s tests/title_menu.gd -- sizes "shots=$($PWD.Path)/build/title/check"
& $godot --path . --headless --fixed-fps 60 -s tests/hubu_playtest.gd -- campus-qa
& $godot --path . --headless --fixed-fps 60 -s tests/character_actions.gd -- campus-qa
& $godot --path . --headless --fixed-fps 60 -s tests/character_stride.gd -- campus-qa
& $godot --path . --fixed-fps 60 --resolution 1600x900 -s tests/character_views.gd -- campus-qa "shots=$($PWD.Path)/build/character-views"
.\tests\check_windows.ps1 -Godot $godot -Template $template -Render
~~~

[首页测试](tests/title_menu.gd) 走正常启动流程，使用独立测试配置，覆盖首页输入、四个镜头的切换逻辑、导览、设置读写、确认弹窗及五轮进入与返回。`sizes` 额外测试六种窗口尺寸和全屏。旧路线脚本显式传入 `campus-qa` 才会跳到 WALK、静音并隔离玩家配置。发布验证还会单独启动进程读回上一次设置，核对入口依然是首页。

[构建脚本](tests/check_windows.ps1) 会将运行所需的资源复制到临时目录，在没有导入缓存的情况下生成自带游戏数据的 Windows x64 程序。接着使用同版本引擎加载程序内的资源，检查真实主场景、模型、角色、运动路径、菜单和导览图。每次打包都跑[交互路线](tests/character_route.gd)、[双级路坎](tests/character_kerb.gd)、[脚底接触](tests/character_stride.gd)和[交互流程](tests/character_actions.gd)。加上 -Render 会启动游戏 205 帧，生成 17 张校园和 12 张角色与交互截图，验证菜单中连续切换画质 12 次后仍能恢复行走。

- 默认输出到 [build/windows](build/windows)。如已有正在运行的同名程序，可通过 -OutputDirectory 指定另一目录。
- 日志与截图保存在 `build/standalone`。打包时排除测试、工具、文档和构建目录。
- [自动路线测试](tests/hubu_playtest.gd) 固定 60 Hz。测帧率请使用 [独立基准脚本](tests/hubu_benchmark.gd)，使用方法和本机结果见 [HUBU.md](HUBU.md)。
- [压缩包脚本](tools/hubu/package_windows.py) 用 Python 3.11 或以上版本运行。发布前更新 docs/hubu 下的截图和测试记录，确保 build/windows 中是最新的 EXE，然后运行 `python tools/hubu/package_windows.py build/windows/HUBU-Explore-new.zip`。脚本逐个核对包内文件，使用新文件名可保留旧包直到验收通过。
- 压缩包包含运行文件、工程、测试、文档和转换脚本。原始 Blender 文件由项目作者单独保管。

## 动作回放

[回放脚本](tests/hubu_motion_view.gd) 向主场景注入按键。使用 `--fixed-fps 60 --resolution 1280x720 -s tests/hubu_motion_view.gd -- campus-qa full` 可将 1,080 张 JPG 写入 `build/motion/preview`。回放前五秒用默认镜头，之后用侧面和正面跟拍机位。左下角说明只在回放中出现。此演示使用固定时间步长，不用于衡量性能。

[交互回放脚本](tests/character_interaction_view.gd) 在香樟街和图书馆各设一个起点，用 W 走近并按 E 拿杯子和开门。先使用游玩镜头，再切到侧面以看清手部接触。参数为 `--fixed-fps 60 --resolution 1280x720 -s tests/character_interaction_view.gd -- campus-qa full shots=res://build/interaction`。输出 600 张 JPG。
