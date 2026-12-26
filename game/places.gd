extends RefCounted

const Plan = preload("res://game/data/campus_plan.gd")

# 世界 x 和 z 坐标也供平面地图、导航与房主判定使用。地面一单位为一米。
# 坐标按湖北大学平面示意图的像素位置换算，北为 -Z。
const SPAWN = Vector3(71.01, 0, -36.03)
const STAGE = Vector2(-86.72, -116.62)
const STAGE_RADIUS = 2.20
const CAMPUS_LIMIT = Vector2(228, 188)
const POINTS = {
    "usb": [Vector2(73.11, -46.58), "宿舍公共桌", 2.55],
    "console": [Vector2(-87.62, -116.92), "多媒体台", 2.35],
    "stage": [Vector2(-85.77, -116.72), "课堂展示", 2.4],
    "meal": [Vector2(-83.75, -19.86), "嘉会园打饭窗口", 4.05],
    "pickup": [Vector2(-73.39, -20.71), "嘉会园取餐柜", 2.85],
    "bed": [Vector2(69.22, -36.67), "宿舍床铺", 2.95],
    "roommate": [Vector2(74.99, -36.35), "室友张伟", 2.75],
    "customer": [Vector2(71.03, -80.78), "图书馆 · 林同学", 2.5],
    "dorm_drop": [Vector2(74.03, -44.50), "7 栋 · 孙姨", 2.5],
    "sports_drop": [Vector2(183.82, -90.40), "体育场 · 体育委员", 2.5],
    "books": [Vector2(76.26, -91.16), "图书馆自习区", 3.8],
    "seats": [Vector2(76.26, -86.22), "图书馆抢座", 2.35],
    "patrol": [Vector2(-86.72, -112.72), "101 教室后排", 2.2],
    "exam": [Vector2(-63.36, -148.60), "5 号楼 · 随堂测验", 3.3],
    "club": [Vector2(28.32, -82.32), "求索广场 · 招新", 3.5],
    "track": [Vector2(183.82, -95.81), "2 号体育场", 3.2],
    "market": [Vector2(183.68, 26.24), "后街夜市", 4.2],
    "record": [Vector2(76.27, -41.95), "宿舍 7 栋 · 综测", 3.0]
}
const ROUTE = [
    Vector2(183.82, -95.81), Vector2(186.84, -87.65), Vector2(183.29, -76.60),
    Vector2(174.54, -66.88), Vector2(163.92, -62.20), Vector2(155.48, -64.36),
    Vector2(152.46, -72.52), Vector2(156.00, -83.57), Vector2(164.76, -93.29),
    Vector2(175.38, -97.97), Vector2(183.82, -95.81)
]

# 可自由导航的活动。配送收件人只在接单后标记。
const MAP = [
    ["usb", "早八展示", "宿舍取盘，去 3 号教学楼 101 调投影、上台。"],
    ["meal", "嘉会园打饭", "选一道菜，稳住锅铲。还能带上食堂记录去答辩。"],
    ["books", "图书馆学习", "阅读书摘，整理一条调查思路，带到课堂。"],
    ["stage", "课堂答辩", "到讲台右侧答题，找出能支持结论的证据。"],
    ["exam", "期末测验", "在 5 号教学楼前独立完成三道复习题。"],
    ["track", "体测跑圈", "按顺序穿过光圈，合理分配冲刺体力。"],
    ["club", "社团招新", "帮摄影社选机位，去后街完成采风。"],
    ["record", "综测整理", "回宿舍选取这次游玩的成果，整理一份记录。"],
    ["market", "后街散步", "走到摊位前拍一张校园照片。"],
    ["bed", "回宿舍休息", "躺一会儿、午休，或睡到第二天。"],
    ["roommate", "室友张伟", "和室友聊聊天，问问他要不要带饭。"],
    ["pickup", "校园跑腿", "在手机或取餐柜接单，拿到餐后开始计时。"],
    ["patrol", "课堂躲巡视", "到 101 教室后排坐下。趁老师板书做点小动作，注意转身和点名。"],
    ["seats", "图书馆抢座", "到图书馆前排等空座，放下书包、取书，安静完成三页笔记。"]
]

static func plane(v: Vector3) -> Vector2:
    return Vector2(v.x, v.z)

static func xyz(p: Vector2, h := 0.0) -> Vector3:
    return Vector3(p.x, h, p.y)

static func near(pos: Vector3, key: String, margin := 0.0) -> bool:
    if not POINTS.has(key):
        return false
    var spot: Array = POINTS[key]
    return plane(pos).distance_to(spot[0]) <= spot[2] + margin and absf(pos.y) < 2.4

static func nearest(pos: Vector3) -> String:
    var best := INF
    var chosen := ""
    for key in POINTS:
        var d := plane(pos).distance_to(POINTS[key][0])
        if d < best and near(pos, key):
            best = d
            chosen = key
    return chosen

static func in_stage(pos: Vector3) -> bool:
    return plane(pos).distance_to(STAGE) < STAGE_RADIUS and absf(pos.y) < 2.4

static func spawn(slot: int) -> Vector3:
    var axis := Vector2(cos(deg_to_rad(14.27)), sin(deg_to_rad(14.27)))
    return SPAWN + Vector3(axis.x, 0, axis.y) * slot * 1.4

static func area(pos: Vector2) -> String:
    var best := INF
    var chosen := "校园步道"
    for building in Plan.BUILDINGS:
        var d: float = pos.distance_to(building.c)
        var reach: float = maxf(building.size.x, building.size.y) * 0.55 + 6.0
        if d < best and d <= reach:
            best = d
            chosen = building.name
    for track in Plan.TRACKS:
        var d: float = pos.distance_to(track.c)
        if d < best and d <= maxf(track.size.x, track.size.y) * 0.62:
            best = d
            chosen = track.name
    return chosen
