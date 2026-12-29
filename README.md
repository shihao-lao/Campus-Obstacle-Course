# 湖北大学 · 武昌校区漫游

**[下载 Windows x64 玩家版 · v0.7.0](https://github.com/shihao-lao/Campus-Obstacle-Course/releases/download/v0.7.0/HUBU-Explore-v0.7.0-Windows-x64.exe)**　·　[更新说明](https://github.com/shihao-lao/Campus-Obstacle-Course/releases/tag/v0.7.0)　·　[SHA-256 校验文件](https://github.com/shihao-lao/Campus-Obstacle-Course/releases/download/v0.7.0/SHA256SUMS.txt)　·　[让 AI 帮我安装](#让-ai-帮我安装)

从图书馆前的校训石出发，借一辆自行车去北门报到，或者先去三号场打一局 3V3。这个学期，你要在五章主线里修满 **30 学分**，还要和总爱骑电动车抄近路的阿凯比一场。

![校园运动会，玩家沿跑道冲刺，阿凯骑电动车走内场](docs/hubu/semester/duel.png)

## 第一次玩

1. 下载上方 **EXE**，保存到自己常用的游戏目录。地图、建筑和角色都在这个文件里，无需安装 Godot。GitHub 自动提供的 Source code 是源码包。
2. 双击游戏，选择 **开始漫游**。按 **M → J → Enter** 到北门。向金色感叹号走几步，按 **E** 找林老师领学生证。
3. 按 **J** 看学期手册，跟着右侧目标去宿舍街办入住。想先赚金币，就找头顶有青色感叹号的同学接委托。

**进度只保留在本轮游戏里。** 暂停、地图传送和回到校训石会保留进度。确认返回首页或关闭游戏会结束这一轮，画面和声音设置会保留。

![北门的林老师与右上角的学期目标](docs/hubu/semester/arrival.png)

## 让 AI 帮我安装

在 Windows x64 电脑上，复制下面整段，发给能联网并操作本机桌面的 Agent。游戏是单文件免安装版，无需提前下载仓库或安装 Godot。

```text
请现在就在我这台 Windows x64 电脑上下载并启动《湖北大学·武昌校区漫游》v0.7.0。我授权你下载下方官方玩家版、校验文件并打开游戏。请直接执行，不要只回复下载链接、命令或教程。

游戏直链（约 828 MiB）
https://github.com/shihao-lao/Campus-Obstacle-Course/releases/download/v0.7.0/HUBU-Explore-v0.7.0-Windows-x64.exe
SHA-256
ed2348f256fbc6b80e0ecabc4205e60ab493fe00f0b1c652467d2936d71f7eef

1. 在当前用户的 %LOCALAPPDATA%\HUBU-Explore\v0.7.0 目录保存游戏，目录不存在就创建。已有同名文件且 SHA-256 正确就复用。无需查版本、下载源码或安装引擎。
2. 需要下载时，使用上面的 GitHub 直链，允许重定向，先保存为临时文件。等待下载完成，网络中断时尝试续传。确认大小为 868332384 字节，再用 PowerShell 的 Get-FileHash 核对 SHA-256。两项都一致后才保存为 HUBU-Explore-v0.7.0-Windows-x64.exe，不覆盖其他文件。
3. 校验通过后，立即以普通用户身份在我的桌面打开游戏，显示窗口并保持运行。若同一游戏已经打开，就切换到现有窗口。不要重复启动，也不要等我退出才回复。
4. 等待游戏加载，确认进程仍在运行、窗口已出现且能响应。能查看屏幕时确认主菜单显示“开始漫游”。最后告诉我游戏保存路径和下次如何打开。如果没有本机桌面权限、校验失败或系统拦截，请停止并说明原因，保留安全防护设置，准确报告是否已启动。
```

## 玩一个学期

| 章节 | 关键任务 | 累计学分 |
| --- | --- | ---: |
| 报到 | 北门领证，宿舍入住，食堂吃新生餐 | 2 |
| 熟悉校园 | 领课表、办借书证、跑完体测，解锁个人调车 | 6 |
| 赚第一桶金 | 找学长兼职，问同学线索，找回宿管阿姨的钥匙 | 12 |
| 校园运动会 | 选跑步组或篮球组，和阿凯竞速 | 20 |
| 期末 | 追回资料、参加考试，回林老师处登记 | 30 |

校园里有 **18 个地图落点、98 辆可骑的公共车**。每轮新加入 9 位同学，其中 6 位会发委托。支线能赚金币，不会改变主线学分。学期结束时，金币结余、篮球表现和竞速成绩会影响评价。

[查看任务地点、兼职报酬和结局条件](docs/hubu/semester/README.md)

## 常用按键

| 操作 | 按键 |
| --- | --- |
| 走路、冲刺、跳跃、蹲下 | WASD、按住 Shift、空格、Ctrl |
| 转动视角、缩放、聚焦 | 移动鼠标、滚轮、按住右键 |
| 对话、接单、交付、拾取、开门 | 靠近后按 E，数字键直选，Esc 离开 |
| 学期手册、调车、喝饮料 | J 打开手册，Q 喝饮料 |
| 地图导航 | M 打开，J 选主线，K 切换委托，Tab 换页，Enter 前往 |
| 上下车、骑行 | 面向车侧按 F，W / S 加减速，A / D 转向，空格刹车 |
| 一期篮球场 | B 自由练习，V 进入 3V3，比赛中 H 查看操作，Q 传球，F 切镜头 |
| 返回校训石、暂停、全屏 | R、Esc、F11 |

耐力耗尽后先走一会儿，恢复到白线就能继续冲刺。骑车也能恢复耐力。**下车后才能接任务。** 限时还书途中不能传送或按 R 返回。

## 常见问题

- **找不到建筑入口？** 主要玩法在室外。图书馆移门可以互动，多数宿舍、教学楼和商铺只做了外观。任务人物和公告栏都在室外。
- **画面卡顿？** 按 Esc 进入设置，降低画质和分辨率。游戏使用 Godot 4.8 的 Forward+ 渲染器。
- **想自己校验下载文件？** 在下载目录打开 PowerShell，运行 `Get-FileHash .\HUBU-Explore-v0.7.0-Windows-x64.exe -Algorithm SHA256`，与同版本的 SHA256SUMS.txt 对照。

## 开发与致谢

用 Godot 4.8 标准版导入 [project.godot](project.godot)，等待资源导入完成后按 F5。主场景为 [hubu.tscn](scenes/maps/hubu.tscn)。耐力、物价、奖励、NPC 和章节数据集中在 [semester_config.gd](scripts/semester/semester_config.gd)。

[Windows 构建与测试](tests/check_windows.ps1)　·　[人物资源说明](CHARACTER.md)　·　[学期流程测试](tests/semester.gd)

校园模型与平面图由项目方提供。角色和动作使用 MakeHuman、Quaternius、CMU Graphics Lab 动捕及 Bruce Hahne 的转换资料。配乐与林间环境声由 OpenAI Sound 生成。引擎使用 [Godot Engine](https://godotengine.org/license/)，另见[第三方组件声明](https://github.com/godotengine/godot/blob/4.8-stable/COPYRIGHT.txt)。
