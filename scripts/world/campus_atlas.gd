extends RefCounted

const Anchors = preload("res://scripts/world/plan_anchors.gd")
const Boundary = preload("res://scripts/world/campus_boundary.gd")
const PLAN_SIZE := Vector2(1920,1418)
const ORIGIN := Vector2(707.56,643.05)
const AXIS_X := Vector2(0.95818,0.87912)
const AXIS_Z := Vector2(-0.8719,0.90214)

# Entries are pedestrian landing spots, not the centres of the roofs.
const STOPS = [
    ["香樟街", "一期学生公寓 B 栋", Vector3(410.25,0.08,-282.90), 2.14, -0.134],
    ["风华园", "健身房与球场商街", Vector3(374.82,0.17,-257.60), 0.56, 0.155],
    ["一期篮球场", "三号场中圈", Vector3(352.36,0.08,-229.1), -2.03, -0.105],
    ["图书馆", "广场与正门台阶", Vector3(79.0,0.09,-146.5), -0.71, 0.19],
    ["校史馆", "弧形玻璃幕墙", Vector3(129.24,0.12,-151.68), -0.84, 0.045],
    ["求索广场", "修远路东侧", Vector3(38.,0.07,-110.), -0.82, 0.064],
    ["一号体育场", "田径场西侧", Vector3(191.,0.09,-61.), -1.12, -0.086],
    ["三号教学楼", "西区教学楼群", Vector3(-180.91,0.09,34.2), 1.02, 0.12],
    ["桃李园", "二期学生公寓片区", Vector3(-119.74,0.09,359.64), 0.05, 0.10]
]

# The image is a schematic. Use a least-squares rotation/scale plus the nearby
# landmarks' residuals. No geolocation or correspondence is assumed for the inset.
static func pixel(point: Vector2) -> Vector2:
    var total := 0.0
    var correction := Vector2.ZERO
    for a: Vector4 in Anchors.POINTS:
        var d := point.distance_squared_to(Vector2(a.x,a.y))
        var weight := 1./(maxf(d,0.001)*(1.+d/4400.))
        correction += (Vector2(a.z,a.w)-ORIGIN-AXIS_X*a.x-AXIS_Z*a.y)*weight
        total += weight
    return ORIGIN+AXIS_X*point.x+AXIS_Z*point.y+correction/total


static func world(where: Vector2) -> Vector2:
    var inverse := Transform2D(AXIS_X,AXIS_Z,Vector2.ZERO).affine_inverse()
    var point := inverse*(where-ORIGIN)
    # Invert the local, nonuniform diagram scale too. This runs only on a click.
    for i in 10:
        var p := pixel(point)
        var diff := where-p
        if diff.length_squared()<0.0001: break
        var local := Transform2D(pixel(point+Vector2.RIGHT)-p,pixel(point+Vector2.DOWN)-p,Vector2.ZERO)
        var step := local.affine_inverse()*diff if local.determinant()>.05 else inverse*diff
        if pixel(point+step).distance_squared_to(where)>diff.length_squared():
            step=0.6*(inverse*diff)
        point+=step
    return point


static func inside(point: Vector2) -> bool:
    return Geometry2D.is_point_in_polygon(point,PackedVector2Array(Boundary.POINTS))


static func stop_point(i: int) -> Vector2:
    var p: Vector3 = STOPS[i][2]
    return Vector2(p.x,p.z)


static func nearest(point: Vector2) -> int:
    var best := 0
    for i in range(1,STOPS.size()):
        if point.distance_squared_to(stop_point(i))<point.distance_squared_to(stop_point(best)):
            best=i
    return best


static func location(p: Vector2) -> String:
    if p.distance_to(Vector2(116.78,-189.65))<18: return "图书馆门厅"
    if p.distance_to(Vector2(140,-162))<17: return "校史馆"
    var near := nearest(p)
    if near==2 and p.distance_to(stop_point(near))<43: return "一期篮球场"
    if near==0 and p.distance_to(stop_point(near))<38: return "风华园 · 香樟街"
    if near==1 and p.distance_to(stop_point(near))<38: return "风华园商街"
    if p.distance_to(Vector2(128,-195))<77: return "图书馆广场"
    if p.distance_to(stop_point(5))<62: return "求索广场"
    if p.distance_to(Vector2(246,-66))<83: return "一号体育场"
    if p.distance_to(stop_point(7))<43: return "三号教学楼"
    if p.distance_to(stop_point(8))<44: return "桃李园"
    if p.distance_to(Vector2(166.,-550.7))<60: return "北区球场"
    var map := pixel(p)
    if map.y<432: return "北区 · 教学楼"
    if map.x<387 and map.y>710: return "二期学生公寓"
    if map.x<615 and map.y>661: return "嘉会园片区"
    if map.y>700: return "学生生活区"
    if map.x>1095: return "东区 · 运动场"
    return "教学区"

