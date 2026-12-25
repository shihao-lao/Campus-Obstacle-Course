extends RefCounted

# Electives belong to a student, not to the room. Only the shared presentation
# is gated on other players. These short challenges can be played in any order.
const Places = preload("res://game/places.gd")
const RECORDS = {
    "lesson":"小组展示","meal":"食堂观察","books":"自习笔记","stage":"课堂答辩",
    "exam":"期末测验","track":"校园跑圈","club":"摄影社采风","record":"综测整理",
    "seats":"图书馆抢座","patrol":"课堂躲巡视"
}
const EXAM = [
    ["抽样", "想知道午餐时哪个窗口最快，哪种方案更可信？",["同一时段，多次计时","听室友说哪个快","只挑队伍最短的一天"],0,"同一时段多次记录，能减少偶然波动。"],
    ["读表", "甲窗口平均每 15 秒出一份，前面有 4 个人。按这个速度，轮到你前大约要等多久？",["15 秒","60 秒","4 分钟"],1,"4 × 15 秒 = 60 秒。"],
    ["结论", "一周里有四天 B 窗口更快，你的报告应该怎么写？",["以后永远选 B","两边完全一样","本周样本中，B 更常快一些"],2,"结论需要给出调查范围。"]
]
var obtained := {}
var interval_a := 35
var interval_b := 15
var meal_chosen := ""
var fed := false
var notebook := []
var page_order := []
var library_step := 0
var exam_index := 0
var exam_score := 0
var exam_best := -1
var quiz_review := ""
var club_joined := false
var photo_taken := false
var active_gate := -1
var lap_time := 0.0
var best_time := INF
var record_pick := []
var saved_entries := []
var entries := []
var ui
signal achievement(id: String)
signal joined_club

func _init(view) -> void:
    ui = view

func award(key: String) -> void:
    obtained[key] = true
    achievement.emit(key)

func clear_lesson_badge() -> void:
    obtained.erase("lesson")

func tick(dt: float, location: Vector2) -> String:
    if active_gate < 1:
        return ""
    lap_time += dt
    if location.distance_to(Places.ROUTE[active_gate])<=3.1:
        active_gate += 1
        if active_gate >= Places.ROUTE.size():
            active_gate = -1
            best_time = minf(lap_time,best_time)
            award("track")
            return "finish"
        return "gate"
    return ""

func open(key: String) -> void:
    match key:
        "books":
            notebook = ["先定下要比较的两个窗口","同一时段，记录排队人数和出餐间隔","比较等待时间，写出结论"]
            library_step = 0
            page_order = [0,1,2]
            page_order.shuffle()
            book()
        "exam":
            exam_index = 0
            exam_score = 0
            quiz_review = ""
            test_question()
        "club":
            if club_joined:
                ui.card(key,"求索广场   /   摄影社","今天去哪里采风？",
                    "给夜市小摊留一张合影吧。去后街的绿色拍照点，按 E 选择镜头。",
                    [["nav:market","去后街夜市",1],["back","先逛逛"]])
            else:
                ui.card(key,"求索广场   /   摄影社","让路过的人看到招牌",
                    "同学主要从北面的校道走来。摊位前有一棵树，你准备怎么摆招牌？",
                    [["act:club:tree","靠着树干，放在树后"],["act:club:road","朝向校道，挪到树旁空地"],["act:club:inside","贴在摊位里面，朝向社员"]])
        "record":
            entries = []
            record_pick.clear()
            for id in obtained:
                if id!="record":
                    entries.append(RECORDS[id])
            for fallback in ["新生见面会","校园导览"]:
                if entries.size()<3 or fallback in saved_entries:
                    entries.append(fallback)
            for item in saved_entries:
                if item in entries:
                    record_pick.append(entries.find(item))
            record()
        "track":
            var best := "还没有跑圈记录" if not is_finite(best_time) else "本次最佳  %.2f 秒" % best_time
            ui.card(key,"2 号体育场   /   个人计时","沿着跑道跑一圈",
                "向东出发，逆时针绕场一圈，依次经过 10 个金色标记。\n按住 Shift 冲刺，松开恢复体力。\n只比自己的最好成绩。", [["act:track:start","开始计时",1],["back","暂时不跑"]],best)

func record() -> void:
    var options := []
    for i in entries.size():
        options.append(["act:record:"+str(i),("已选   " if i in record_pick else "选择   ")+entries[i],
            1 if i in record_pick else 0])
    options.append(["act:record:save","保存我的综测记录",2])
    ui.card("record","宿舍 7 栋   /   学期档案","挑两项经历放进档案",
        "已完成的活动都在这里。点一下选中，再点一次取消。\n当前选中 %d / 2 项。" % record_pick.size(),options,
        "单人记录会自动存到本机。",true)

func book() -> void:
    var choices := []
    for i in page_order:
        choices.append(["act:books:"+str(i),notebook[i]])
    var steps := ["先明确要观察什么。","接着收集可比较的证据。","最后用数据说明你的发现。"]
    ui.card("books","图书馆   /   第 %d 张便签，共 3 张" % (library_step+1),"把调查笔记排好顺序",
        steps[library_step]+"\n选择最适合现在这一步的便签。",choices,"完成后，答辩时能查看自己的笔记。")

func test_question() -> void:
    var q: Array = EXAM[exam_index]
    var choices := []
    for i in q[2].size():
        choices.append(["act:exam:"+str(i),q[2][i]])
    ui.card("exam","5 号教学楼   /   独立作答 %d / 3" % (exam_index+1),q[0],q[1],choices,
        quiz_review if quiz_review!="" else "每题只能选一次，交卷后可以重做。")

func lap_result() -> void:
    ui.card("result","体测   /   一圈完成","用时 %.2f 秒" % lap_time,
        "个人最佳成绩  %.2f 秒\n跑圈记录已加入个人档案。" % best_time,
        [["act:track:start","再跑一次",1],["back","继续逛校园"]])

func respond(kind: String, choice: String) -> String:
    match kind:
        "books":
            var n := int(choice)
            if n!=library_step:
                ui.toast("顺序有点问题 · 看看这一步缺什么")
                return "retry"
            library_step += 1
            page_order.erase(n)
            if library_step<3:
                book()
            else:
                award("books")
                ui.card("result","图书馆   /   笔记已整理","先记录，再比较",
                    "等待时间 ≈ 前面人数 × 出餐间隔。\n把这张便签带到课堂或考场试试。",
                    [["nav:exam","去 5 号楼测验",1],["nav:stage","去 3 号楼答辩"],["back","留在自习区"]])
        "club":
            if choice!="road":
                ui.toast("同学经过时看不到海报，再换个位置试试")
                return "retry"
            club_joined = true
            joined_club.emit()
            ui.card("result","摄影社   /   已报名","来了一群新同学",
                "下一件事是去后街给社员取景。\n在绿色拍照点选择拍照，完成采风。", [["nav:market","带我去后街",1],["back","晚点再去"]])
        "track":
            active_gate = 1
            lap_time = 0
            return "run"
        "exam":
            var q: Array = EXAM[exam_index]
            var ok := int(choice)==int(q[3])
            quiz_review = ("答对了 · " if ok else "上一题 · ") + q[4]
            if ok:
                exam_score += 1
            exam_index += 1
            if exam_index < EXAM.size():
                test_question()
            else:
                award("exam")
                exam_best = maxi(exam_best,exam_score)
                ui.card("result","5 号楼   /   已交卷","答对 %d / 3 题" % exam_score,
                    quiz_review+"\n个人最好成绩 %d / 3。" % exam_best,
                    [["back","完成测验",1],["nav:books","回图书馆复习"]])
        "record":
            if choice=="save":
                if record_pick.size()!=2:
                    ui.toast("请选两项不同的经历")
                    return "retry"
                saved_entries = [entries[record_pick[0]],entries[record_pick[1]]]
                award("record")
                ui.card("result","个人综测   /   本次校园","档案已经整理好",
                    "入选经历\n  01    "+entries[record_pick[0]]+"\n  02    "+entries[record_pick[1]],
                    [["back","收好档案",1]])
            else:
                var i := int(choice)
                if i in record_pick:
                    record_pick.erase(i)
                elif record_pick.size()<2:
                    record_pick.append(i)
                else:
                    ui.toast("先取消一项，再换一项经历")
                record()
    return "ok"
