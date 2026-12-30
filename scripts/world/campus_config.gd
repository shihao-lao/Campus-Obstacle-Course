extends RefCounted

# Campus units are metres and seconds. Match-specific attributes stay in
# basketball/rules.gd. Campus travel uses walk or held Shift only.
const WALK := 1.65
const SPRINT := 7.60
# Free practice keeps its dribble and drive timing independently of roaming.
const PRACTICE_DRIBBLE := 4.10
const PRACTICE_WALK := 1.72
const PRACTICE_RUN := 6.20
const CROUCH := 1.05
const JUMP := 6.12
const ACCEL := 28.
const BRAKE := 35.8
const REVERSE_ACCEL := 27.
const DECEL := 31.
const WALK_ACCEL := 13.8
const AIR_ACCEL := 12.4
const BACK_AIM := 2.35
const SIDE_AIM := 2.66
const PED_SPEED := 1.24
# Impacts use the speed perpendicular to the surface. Units are metres,
# seconds and m/s. A normal jump should not trigger a heavy landing.
const FOOT_TOUCH := 1.18
const FOOT_BRACE := 3.4
const HARD_LANDING := 7.35
const PERSON_RADIUS := .53
const YIELD_LEAD := .52
const KNOCKDOWN := 8.1
const CONTACT_REARM := .42
const CHAT_RANGE := 2.45
# Keep the highlighted student through a small step. Never carry a buffered
# key across a change of addressee, a wall, a pause or a scene transition.
const CHAT_MARGIN := .25
const CHAT_REACH_Y := 1.05
const CHAT_STICKY := .14
const REPEAT_WINDOW := 14.
const REPLY_GAP := 1.15
const WITNESS_RANGE := 5.6
const APOLOGY_RANGE := 3.
const RESPONSE_RANGE := 14.
const SHOUT_DELAY := .21
const REPLY_PAUSE := .34
const MOUNT_RANGE := 2.10
const BOARD_TIME := .94
const DISMOUNT_TIME := .86
const APPROACH_TIMEOUT := 2.35
const LEAN := .235
const BAR_TURN := .47
const BRAKE_PITCH := .19
const STAGGER_SPEED := 3.15
const FALL_SPEED := 7.35
const SCRAPE_COS := .38
const IMPACT_GAP := .38
const WOBBLE_TIME := .48
const SEPARATE_TIME := .34
const FALL_TIME := .42
const DOWN_TIME := .65
const RISE_TIME := 1.05
const CAMERA_KICK := .068
const CAMERA_LEAD := .33
const NPC_COOLDOWN := 2.4
const BIKE_FRICTION := 4.8
# Acceleration, rolling resistance and braking in m/s². Turn rates in rad/s
# taper from parking speed to maximum speed.
const BICYCLE := {"label":"自行车","top":10.0,"accel":4.9,"coast":1.25,"brake":10.8,
    "reverse":1.55,"turn":2.35,"fast_turn":.94,"seat":.84,"bar":.98}
const EBIKE := {"label":"电动车","top":13.5,"accel":7.8,"coast":2.0,"brake":15.8,
    "reverse":1.85,"turn":1.78,"fast_turn":.63,"seat":.74,"bar":1.04}
# Reassign existing bikes from crowded rows, never add to the fleet.
# Each row is a map stop, preferred offset and road heading.
const ALLOCATIONS := [
    [0,Vector2(.5,4.6),2.14], [15,Vector2(2.,2.),2.33],
    [14,Vector2(-3.,1.),.22], [11,Vector2(3.,2.),-2.38],
    [12,Vector2(4.,-1.),-.10], [16,Vector2(2.,4.),2.30],
    [17,Vector2(-4.,2.),-2.43], [13,Vector2(2.,-3.),-.23],
    [2,Vector2(4.,-8.),-2.64], [10,Vector2(3.,-3.),2.43]
]
const RACK_SPACING := 4.8
const TIGHT_RACKS := [
    # Imported frames overlap neighbouring handlebars, pillars or a rail. Reseat just these in
    # the nearest open bay when loading the district, before anyone mounts.
    Vector2(290.1924,-209.11), Vector2(79.589,-273.443), Vector2(280.306,-172.327),
    Vector2(278.505,-175.696), Vector2(276.704,-179.065)
]
# Extra pairs besides the imported fleet. Atlas stop, offset on ground (x,z),
# heading in radians. The ground and clearance probes resolve the final spot.
const PARKING := [
    [5, Vector2(-4.,-3.), -.82],
    [7, Vector2(4.,-1.), 1.02],
    [8, Vector2(3.,-3.), .05],
    [6, Vector2(-6.,7.), .31]
]
# "interactable" identifies a scripted role or quest. Other students now
# have the same E input, with a separate small-talk and directions menu.
# "stop" is the zero-based Atlas.STOPS index.
# Optional "path" is the walk to a second point, relative to the first.
# Stationary pairs face one another. Add/remove rows to tune density.
const PEOPLE := [
    {"interactable":true,"stop":9,"at":Vector2(-2.6,2.2),"yaw":-.87,"shirt":"267678",
     "name":"小禾","place":"校训石","challenge":"问路","hello":"第一次来？石头这边拍照，能把树也拍进去。",
     "lines":["刚刚有只猫趴在石头后面晒太阳。","秋天来这儿，踩一路的落叶。"],"tip":"去图书馆可以打开 M 地图，按 4 选正门。"},
    {"interactable":true,"stop":3,"at":Vector2(3.4,-2.3),"yaw":2.1,"shirt":"986038",
     "name":"阿宁","place":"图书馆","challenge":"问路","hello":"我在等同学还书，你也要去自习吗？",
     "lines":["靠窗那排，下午的光刚好。","带耳机了吗？我今天又忘了。"],"tip":"上台阶就是正门，靠近门把手可以按 E。"},
    {"interactable":true,"stop":7,"at":Vector2(-3.5,-1.5),"yaw":-2.1,"shirt":"4967a2",
     "name":"程远","place":"三号教学楼","challenge":"问路","hello":"下节课换教室，我差点又走错楼。",
     "lines":["上课前两分钟，楼梯比操场还热闹。","我一般提前十分钟出门。"],"tip":"附近有车，走到车旁按 F 就能骑。"},
    {"interactable":true,"stop":8,"at":Vector2(-2.8,-2.4),"yaw":-2.4,"shirt":"ad6555",
     "name":"余乐","place":"桃李园","challenge":"问路","hello":"刚下课？正好一起想想晚饭吃什么。",
     "lines":["室友说随便，结果每家店都有意见。","今天想吃一碗热干面。"],"tip":"想逛风华园？打开 M 地图，选 2 就到了。"},
    {"interactable":true,"stop":5,"at":Vector2(3.,-2.4),"yaw":2.2,"shirt":"947638",
     "name":"方舟","place":"求索广场","challenge":"问路","hello":"在找球场吗？我们刚好还差一个人。",
     "lines":["想练手感的话，先去三号场热热身。","今天我负责抢篮板！"],"tip":"地图按 3 去篮球场，按 V 就能开三对三。"},
    {"name":"云舟","interactable":false,"stop":16,"at":Vector2(-2.,1.),"path":Vector2(-5.,-5.),"shirt":"355574"},
    {"name":"晚晴","interactable":false,"stop":16,"at":Vector2(3.,-3.),"path":Vector2(5.,5.),"shirt":"9e5341"},
    {"name":"明哲","interactable":false,"stop":7,"at":Vector2(-6.,4.),"yaw":-1.57,"shirt":"538275"},
    {"name":"小满","interactable":false,"stop":7,"at":Vector2(-4.7,4.),"yaw":1.57,"shirt":"6e586a"},
    {"name":"小路","interactable":false,"stop":5,"at":Vector2(-6.,4.),"path":Vector2(10.,2.),"shirt":"4e5962"},
    {"name":"阿哲","interactable":false,"stop":15,"at":Vector2(2.,-3.),"path":Vector2(-5.,-5.),"shirt":"af8751"},
    {"name":"小桃","interactable":false,"stop":8,"at":Vector2(-5.,3.),"path":Vector2(7.,2.),"shirt":"567454"},
    {"name":"阿杰","interactable":false,"stop":17,"at":Vector2(3.,-2.),"path":Vector2(-6.,-2.),"shirt":"aa5e43"},
    {"name":"小雨","interactable":false,"stop":6,"at":Vector2(1.,10.),"path":Vector2(-5.,2.),"shirt":"397e9b"},
    {"name":"子安","interactable":false,"stop":0,"at":Vector2(4.,1.),"path":Vector2(-3.,-6.),"shirt":"5a6389"},
    {"name":"南乔","interactable":false,"stop":9,"at":Vector2(-6.,-3.),"path":Vector2(3.,-4.),"shirt":"7a755b"}
]

const COURT_NAMES := ["向阳","阿卓","嘉嘉","余晨","可欣"]
const FEMALE_VOICES := ["小禾","阿宁","余乐","晚晴","小满","小桃","小雨","南乔","小林","嘉嘉","可欣",
    "辅导员林老师","宿管阿姨","食堂张阿姨","图书馆管理员","小麦","苏晓","木木","晓雨","圆圆","江月"]
const SMALL_TALK := [
    "刚下课，外面可比教室里凉快多了。",
    "想吃碗热干面，结果我室友又要去吃粉。",
    "上次踩着铃声进教室，才发现走错楼了。"
]
const LOCAL_CHAT := {
    0:"从这边去打球挺近的，我回宿舍换双鞋。", 3:"今天靠窗的位置有人了，我准备晚点再去。",
    5:"学长说今天在广场集合，我连个人影都没看到。", 6:"跑完最后半圈，我腿都在打颤。",
    7:"我们俩对了半天课表，原来一个单周一个双周。", 8:"刚买的豆浆还有点烫，先晾一会儿。",
    9:"刚有人站在校训石前面拍毕业照呢。", 15:"等室友下楼的工夫，我都能跑一圈了。",
    16:"大太阳的时候走这条路最舒服，树荫一路连着。", 17:"你也来练球吗？我在等搭档。"
}
const DIRECTIONS := [
    "去图书馆？按 M 打开地图，选 4 就到正门了。",
    "想打球就去一期篮球场。打开地图按 3，进场按 B。",
    "找跑道的话，打开地图按 7，小林就在起点。"
]

# Existing hosts keep their venue indices and challenge logic.
const SPORTS_HOSTS := [
    {
        "name":"阿泽", "place":"一期篮球场", "position":Vector3(354.9,.036,-229.45),
        "radius":3.2, "yaw":.45, "shirt":Color("ee8545"),
        "challenge":"限时投篮", "hello":"人齐了！要不要来一场三对三？也能先练练投篮。",
        "lines":["三号场傍晚最抢手，下课得跑着来占场。","刚才那记空心球，连隔壁场的同学都叫好了！","投完这组就去风华园，你想吃什么？"]
    },
    {
        "name":"小林", "place":"一号体育场", "position":Vector3(272.9929,.008,-39.5848),
        "radius":3.7, "yaw":3.095, "shirt":Color("46c9b5"),
        "challenge":"绕圈计时", "hello":"我来掐表。跟着金色标记跑一圈，怎么样？",
        "lines":["体测那天我起跑太快，最后半圈全靠室友喊加油。","弯道出来就是直道，到那儿再加速。","晚自习前来跑两圈，正好赶得上看日落。"]
    }
]
