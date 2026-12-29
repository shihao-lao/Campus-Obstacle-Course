extends RefCounted

const GROUPS := [
    ["基础移动",["WASD","走路"],["按住 Shift","跑步"],["空格","跳跃"],["Ctrl","蹲下 / 蹲走"],["←  →","原地转身"],["Q","喝饮料补耐力"]],
    ["角色动作",["G","跳舞 / 停止"],["T","交谈手势"],["F","上车 / 刹停下车"],["W / S","前进 / 减速倒推"],["A / D","转向"],["空格","骑车刹车"]],
    ["鼠标与交互",["移动鼠标","转动视角"],["滚轮","调节距离"],["按住右键","聚焦"],["右键 + A/D/S","侧移 / 后退"],["E","拾取 / 开门 / 交谈"],["V / B","三号场比赛 / 练习"]],
    ["地图与系统",["M","校园地图"],["R","回出生点"],["Esc","暂停菜单"],["F3","显示帧率"],["H","隐藏提示"],["F11","全屏"]],
]

static func controls(ui) -> void:
    ui.heading("操作指南","CONTROLS")
    for i in GROUPS.size():
        var x:=190.+i*232.
        var group: Array=GROUPS[i]
        ui.section(Vector2(x,218),group[0])
        for j in range(1,group.size()):
            var key: String=group[j][0]
            var y:=220.+j*46.
            var w:=maxf(46,ui.bold.get_string_size(key,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x+16.)
            ui.panel(Rect2(x,y-18,w,32),Color("55746d"),6)
            ui.panel(Rect2(x,y-18,w,29),ui.PAPER,6)
            ui.label(Vector2(x+w*.5,y+1),key,13,ui.INK,true,true)
            ui.label(Vector2(x+w+11,y+2),group[j][1],14,ui.PAPER)
    ui.label(Vector2(190,553),"J  学期手册和调车      E  接任务      金色标记找主线人物，青色感叹号接同学委托。",15,ui.MINT)
    ui.label(Vector2(190,585),"地图按 J 选主线、K 选委托、Tab 换页、↑ ↓ 选点，Enter 前往。1 – 9 选择常用地点，0 选择校训石。",15,ui.MINT)

static func about(ui) -> void:
    ui.heading("关于游戏","ABOUT")
    ui.label(Vector2(195,222),ProjectSettings.get_setting("application/config/name"),28,ui.PAPER,true)
    ui.label(Vector2(195,270),"从校训石出发，穿过彩林，沿着台阶走进图书馆。",18,ui.PAPER)
    ui.label(Vector2(195,302),"在这个第三人称校园漫游游戏里，按自己的步调，重走一段大学时光。",18,ui.PAPER)
    var credits:=[
        ["早期开发","shihao-lao"],
        ["校园","hubu_L_v019_park.blend   ·   武昌校区平面图"],
        ["人物","Kai   /   MakeHuman 角色资源   ·   Quaternius 动作   ·   CMU Graphics Lab 动捕 / B. Hahne 转换"],
        ["声音","《课后》钢琴与林间环境声   /   OpenAI Sound 生成   ·   球场和菜单音效由程序合成"],
        ["引擎","Godot Engine   /   "+Engine.get_version_info().string]]
    for i in credits.size():
        var y:=367.+i*34.
        ui.label(Vector2(195,y),credits[i][0],15,ui.MINT,true)
        ui.label(Vector2(300,y),credits[i][1],15,ui.PAPER)
    ui.label(Vector2(195,584),"HUBU    /    v"+str(ProjectSettings.get_setting("application/config/version")),14,ui.MINT)
