# 湖北大学武昌校区 · 实机相册

[打开拖动对比页](compare.html)　·　[玩法和验收说明](../../HUBU.md)　·　[实机截图记录](results/pack-views.txt)　·　[同机位渲染记录](results/matched-views.txt)

离线查看时请保留本目录及其子目录。双击 `compare.html`，选择机位，左右拖动分隔线。也可在下表直接打开原尺寸 PNG。

## 0.5.3 漫游视野

[香樟街](scale/wide/after/spawn.png) · [图书馆](scale/wide/after/library.png) · [步行](scale/wide/after/walking.png) · [冲刺](scale/wide/after/sprint.png) · [停步后视野恢复](scale/wide/after/rest.png)

![同地点跟随视角，左侧 0.5.2，右侧 0.5.3](scale/wide/compare.png)

## 0.5.2 人物与校园比例

[香樟街](scale/slim/spawn.png) · [图书馆正面](scale/slim/front.png) · [侧面](scale/slim/side.png) · [冲刺](scale/slim/run.png) · [开门](scale/slim/reach.png)

![同机位，左侧 0.5.1，右侧 0.5.2](scale/compare-slim.png)

## 0.5.1 人物尺寸

[默认跟随视角](scale/after/spawn.png) · [同机位正面](scale/after/front.png) · [侧面](scale/after/side.png) · [冲刺](scale/after/run.png)

![左侧 0.5.0，右侧 0.5.1](scale/compare.png)

## 0.5.0 主菜单

[首页](title/home.png) · [图书馆机位](title/library.png) · [校园导览](title/tour.png) · [操作指南](title/controls.png) · [设置](title/settings.png) · [关于游戏](title/about.png) · [暂停与返回](title/pause.png)

## Kai 和原角色

[切换正面、背面、侧面、近景、冲刺和出生点](character/index.html) · [模型来源与修改](../../CHARACTER.md)

[![图书馆前同机位人物对照](character/compare.png)](character/index.html)

| [拿咖啡](character/after/pickup.png) | [开门](character/after/reach.png) | [走进图书馆](character/after/open.png) |
| --- | --- | --- |
| ![拾取](character/after/pickup.png) | ![按门把手](character/after/reach.png) | ![入口](character/after/open.png) |

[10 秒实机交互](interaction.mp4) · [按键和动作记录](results/interaction-video.txt) · [真实出生点至全部交互路线](results/route.txt)

[旧版角色记录](results/actor-before.txt) · [新版角色记录](results/actor.txt) · [交互测试](results/interactions.txt) · [脚步测试](results/foot-contact.txt)

## 实际游玩

[18 秒实机动作演示](student-motion.mp4) · [回放记录](results/motion.txt)。开头使用正常跟随镜头，后面切到侧面和正面，方便看清摆臂、步伐和落地。

| [香樟街出生点](entry.png) | [M 键校区图](map.png) |
| --- | --- |
| ![第三人称漫游](entry.png) | ![校区地图](map.png) |
| [风华园商街](stop1.png) | [一期篮球场](stop2.png) |
| ![风华园](stop1.png) | ![篮球场](stop2.png) |
| [图书馆广场](stop3.png) | [校史馆](stop4.png) |
| ![图书馆](stop3.png) | ![校史馆](stop4.png) |
| [求索广场](stop5.png) | [一号体育场](stop6.png) |
| ![广场](stop5.png) | ![跑道](stop6.png) |
| [三号教学楼](stop7.png) | [桃李园](stop8.png) |
| ![教学区](stop7.png) | ![生活区](stop8.png) |

[定位到我](zoom.png)　·　[选定图书馆](selected.png)　·　[步行方向提示](towards.png)　·　[菜单](menu.png)　·　[流畅](low.png)　·　[标准](stop0.png)　·　[精细](high.png)

## 相同机位对照

Blender 原图来自 v013 的原有相机，使用 Cycles、12 个采样并降噪。Godot 在游戏主场景载入同一组镜头坐标和焦距，隐藏界面和玩家。两端均为 1145 × 790。两张正交俯视图关闭了游戏远雾和遮挡剔除，部分小物件仍受视距限制。

| 机位 | Blender 5.3.1 | Godot 4.8 |
| --- | --- | --- |
| 香樟街 | [查看原图](blender/32.png) | [查看实时渲染](godot/32.png) |
| 风华园店面 | [查看原图](blender/35.png) | [查看实时渲染](godot/35.png) |
| 一期篮球场 | [查看原图](blender/09.png) | [查看实时渲染](godot/09.png) |
| 图书馆广场 | [查看原图](blender/25.png) | [查看实时渲染](godot/25.png) |
| 图书馆门厅 | [查看原图](blender/28.png) | [查看实时渲染](godot/28.png) |
| 校史馆入口 | [查看原图](blender/29.png) | [查看实时渲染](godot/29.png) |
| 商铺立面 | [查看原图](blender/37.png) | [查看实时渲染](godot/37.png) |
| 商街与公寓 | [查看原图](blender/38.png) | [查看实时渲染](godot/38.png) |
| 屋顶与球场 | [查看原图](blender/14.png) | [查看实时渲染](godot/14.png) |
| 校园鸟瞰 | [查看原图](blender/01.png) | [查看实时渲染](godot/01.png) |
| 校园总图 | [查看原图](blender/00.png) | [查看实时渲染](godot/00.png) |

街道、宿舍和球场保留了原布局。对比后修正了球场泛白和校史馆入口被树遮挡的问题。外围的灰模增加了材质、绿化与体育场标线。玻璃折射、树叶透光、阴影和间接光仍有差别。
