extends RefCounted

# Campus stamina is in points and seconds. Vehicle and player speeds stay in campus_config.
const MAX_STAMINA := 100.
const RESUME_RATIO := .30
const SPRINT_COST := 5.
const TRACK_COST := .75
const CARRY_COST := 2.4
const COURT_COST := 2.2
const MATCH_COST := .85
const SHOT_COST := 4.
const REST_REGEN := 17.
const WALK_REGEN := 14.
const RIDE_REGEN := 14.
const DRINK_RESTORE := 55.
const MEAL_RESTORE := 30.

const START_COINS := 24
const START_CREDITS := 0
const PRICES := {"meal":6,"drink":3,"bike":12,"electric":36,"access":2}
const REWARDS := {"lap":6,"shoot":8,"match":14,"bonus":16,"duel":20,"keys":8}
const JOBS := {
    "parcel":{"name":"派送快递","target":"dorm","task":"把包裹交给宿管阿姨","lift":14.,"cost":8.,"pay":28},
    "books":{"name":"图书馆理书","target":"library","task":"帮管理员把书籍归架","lift":6.,"cost":22.,"pay":23},
    "kitchen":{"name":"食堂帮厨","target":"food","task":"找张阿姨搬运餐盘","lift":8.,"cost":18.,"pay":25}
}
const WIN_SHOTS := 3
const HONORS_COINS := 60
const FAST_TIME := 29.
# Athlete and rider use the same stadium axes as the timed lap. The rider
# cuts across the turf instead of following the outside of the bend.
const RACE_SPEED := 5.2
const RUN_ROUTE := [Vector2(12.,40.77),Vector2(62.,29.),Vector2(74.,3.),Vector2(63.,-25.),Vector2(27.,-40.77)]
const SHORTCUT := [Vector2(-42.,37.),Vector2(10.,37.),Vector2(42.,34.),Vector2(54.,18.),
    Vector2(53.,-12.),Vector2(43.,-31.),Vector2(27.,-40.77)]
# Two surveyed escape legs. Wait at each stop until the player catches up.
const ESCAPE_SPEED := 9.4
const APPROACH := 5.4
const CHASE := [
    [3,[Vector2(74.2,-143.6)]],
    [5,[Vector2(43.,-116.),Vector2(38.,-113.)]],
    [16,[Vector2(38.,-109.),Vector2(43.,-99.5),Vector2(44.,-97.),Vector2(42.5,-92.5),
        Vector2(41.5,-87.),Vector2(59.,-56.),Vector2(64.,-52.5),Vector2(69.,-42.8)]]
]
const PASS_MARK := 2
const EXAM := [
    ["新生应当找谁登记本学期的学分？",["体育老师","林老师","学生会学长"],1],
    ["冲刺耗尽耐力后，怎样尽快恢复？",["喝饮料或休息","继续冲刺","反复跳跃"],0],
    ["在一号体育场参加体测，怎样才算完赛？",["横穿草坪","骑车绕圈","按顺序跑过全部金圈"],2]
]

# Atlas indices are zero based. Only use outdoor pedestrian plazas and paths.
# The last two columns of a role are the preferred ground offset and shirt colour.
const CAST := {
    "lin":["辅导员林老师",11,Vector2(-3.8,3.6),"29476d"],
    "dorm":["宿管阿姨",15,Vector2(-4.8,2.8),"90435c"],
    "food":["食堂张阿姨",13,Vector2(-4.,-3.),"d98235"],
    "coach":["体育老师",6,Vector2(-4.7,2.5),"1d4faf"],
    "library":["图书馆管理员",3,Vector2(1.5,5.2),"47664c"],
    "senior":["学生会学长",5,Vector2(-6.,0.),"236b82"],
    "kai":["阿凯",6,Vector2(6.4,-2.8),"bb3430"]
}
const PROPS := {
    "board":["教学楼公告栏",7,Vector2(0.,-5.5)],
    "keyring":["门禁钥匙",4,Vector2(-3.6,-3.7)],
    "wallet":["蓝色卡包",10,Vector2(4.5,4.2)]
}
const VISITORS := 9
const GIVERS := 6
const COOLDOWN := 90.
const EXPRESS_MIN := 65.
const EXPRESS_PACE := 2.6
const ERRANDS := {
    "lunch":{"name":"趁热送达","task":"把饭送给宿管阿姨","target":"dorm","pay":12,"carry":true},
    "wallet":{"name":"遗失的卡包","task":"到湖大林下找蓝色卡包，再送回来","target":"wallet","pay":18},
    "express":{"name":"限时还书","task":"限时把书交给图书馆管理员","target":"library","pay":24,"carry":true,"timed":true},
    "club":{"name":"社团报名表","task":"去求索广场找学生会学长","target":"senior","pay":10},
    "relay":{"name":"接力棒交接","task":"把接力棒交给体育老师","target":"coach","pay":14},
    "menu":{"name":"晚餐预订","task":"找食堂张阿姨报晚餐人数","target":"food","pay":12},
    "letter":{"name":"新生来信","task":"到北门找林老师交信","target":"lin","pay":15}
}
const NAMES := ["小麦","苏晓","程澈","小柯","阿南","夏阳","木木","于飞","晓雨","圆圆","江月","大可"]
const SHIRTS := ["218271","7460ac","3c75a3","c5613a","b78332","497657"]
const SITES := [
    [9,Vector2(1.3,6.4)],[0,Vector2(-.4,6.4)],[1,Vector2(-6.,2.)],
    [3,Vector2(5.,5.)],[4,Vector2(4.,-5.8)],[5,Vector2(-4.,-6.)],
    [7,Vector2(1.,-7.)],[8,Vector2(6.,2.)],[10,Vector2(-7.,-3.)],
    [11,Vector2(6.,-5.)],[12,Vector2(6.,-3.)],[13,Vector2(6.,2.)],
    [14,Vector2(4.,5.)],[15,Vector2(5.,-5.)],[16,Vector2(-6.,4.)],
    [17,Vector2(6.,-3.)]
]
const CHAPTERS := [
    {"title":"报到","goal":2,"last":"meal"},
    {"title":"熟悉校园","goal":6,"last":"meet"},
    {"title":"赚第一桶金","goal":12,"last":"keys"},
    {"title":"校园运动会","goal":20,"last":"duel"},
    {"title":"期末","goal":30,"last":"register"}
]
# In order. Each row is [step, target, instruction, credit award].
const STORY := [
    ["enrol","lin","找林老师领学生证和地图",0],
    ["dorm","dorm","找宿管阿姨办理入住",1],
    ["meal","food","找张阿姨买一份新生餐",1],
    ["brief","lin","回北门找林老师领安排",0],
    ["schedule","board","去三号教学楼拿课表",1],
    ["card","library","找管理员办借书证",1],
    ["fitness","coach","向体育老师报到",0],
    ["lap","track","找小林计时，沿金圈跑一圈",1],
    ["meet","kai","和阿凯约定运动会见",1],
    ["work","senior","找学长接一份校园兼职",3],
    ["lost","dorm","找宿管阿姨打听失物",0],
    ["clue","friend","向小禾等同学问路，打听钥匙",0],
    ["find","keyring","在校史馆外找门禁钥匙",0],
    ["keys","dorm","把钥匙交还宿管阿姨",3],
    ["signup","coach","找体育老师报名运动会",2],
    ["duel","kai","找阿凯参加校园竞速",6],
    ["materials","library","去图书馆查期末资料",0],
    ["pursuit","kai","追上阿凯，拿回复习资料",2],
    ["exam","board","去三号教学楼参加期末考试",4],
    ["register","lin","回北门找林老师登记学分",4]
]
