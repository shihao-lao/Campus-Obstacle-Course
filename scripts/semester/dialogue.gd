extends RefCounted

const Rules = preload("semester_config.gd")

# The same choices drive number keys, Enter, and the menu shown on screen.
static func build(term, id: String) -> Dictionary:
    var s = term.progress
    var step: String = s.step
    var choices := []
    var line := ""
    var title: String = term.title_for(id)
    var tag := "校园生活"
    var detail := ""
    if term.errands.tasks.has(id):
        var entry: Dictionary = term.errands.tasks[id]
        var info: Dictionary = Rules.ERRANDS[entry.kind]
        tag = "同学委托   /   "+title
        title = info.name
        line = term.errands.description(id)
        detail = "奖励 %d 金币    ·    靠近目标后按 E 交付"%info.pay
        if entry.limit>0.: detail = "奖励 %d 金币    ·    限时 %d 秒，途中不可传送"%[info.pay,entry.limit]
        match entry.status:
            term.Errands.Status.OPEN: choices.append(["accept","接受"])
            term.Errands.Status.ACTIVE: choices.append(["abandon","放弃委托"])
            term.Errands.Status.DONE:
                line = "谢谢！下次见。"
                detail = "委托已完成，过一会儿再来吧。"
    match id:
        "lin":
            if step=="enrol":
                line = "欢迎入学！这是你的学生证和校园地图。"
                detail = "本学期修满 %d 学分就能过关。按 M 找宿舍街。"%Rules.CHAPTERS.back().goal
                choices.append(["enrol","领取学生证和校园地图"])
            elif step=="brief":
                line = "先去三号教学楼拿课表，再去图书馆办证。"
                detail = "路远可以借公共自行车，走路和骑车都能恢复耐力。"
                choices.append(["brief","领取课程安排"])
            elif step=="register":
                line = "期末过了！把成绩单给我，登记最后几分吧。"
                choices.append(["register","登记学分，查看学期评价"])
            elif step=="end":
                line = "恭喜你通过这学期！假期也欢迎回来看看。"
                choices.append(["ending","回顾学期成绩"])
            else:
                line = "接下来，"+term.main_goal()[1]+"。"
                detail = "已登记 %d 学分，当前章节目标 %d 学分。"%[s.credits,Rules.CHAPTERS[s.chapter-1].goal]
        "dorm":
            if step=="dorm":
                line = "床位给你留好了，学生证刷一下就能开门。"
                detail = "按住 Shift 冲刺。耐力用光后，走到恢复线再跑。"
                choices.append(["dorm","登记入住，开通门禁"])
            elif step=="lost":
                line = "哎呀，门禁钥匙不见了！你能帮我找找吗？"
                detail = "问问校训石旁的小禾，其他能问路的同学也行。"
                choices.append(["lost","帮忙寻找钥匙"])
            elif step=="clue":
                line = "问路时顺便打听钥匙，也可以付费查门禁记录。"
                choices.append(["access","查门禁记录    %d 金币"%Rules.PRICES.access])
            elif step=="find": line = "听说有人在校史馆外看到钥匙了，去看看吧。"
            elif step=="keys":
                line = "就是这一串，还挂着橙色的牌子呢！"
                choices.append(["keys","归还门禁钥匙    +%d 金币"%Rules.REWARDS.keys])
            elif "keys" in s.completed: line = "新配了条挂绳，这回可不会再弄丢钥匙了。"
            else: line = "先去北门找林老师领证吧。" if step=="enrol" else "门禁已经开通。晚归记得和室友说一声。"
        "food":
            line = "新生餐送一瓶饮料，带在身上按 Q 喝。" if step=="meal" else "热饭出锅了！饮料可以带到运动场再喝。"
            var dish := "新生餐（赠饮料）" if step=="meal" else "今日套餐"
            detail = "吃饭恢复 %d 耐力，喝饮料恢复 %d 耐力。"%[Rules.MEAL_RESTORE,Rules.DRINK_RESTORE]
            choices.append(["meal","%s    %d 金币"%[dish,Rules.PRICES.meal]])
            choices.append(["drink","买一瓶饮料    %d 金币"%Rules.PRICES.drink])
            if s.drinks>0: choices.append(["use","喝一瓶随身饮料"])
        "board":
            if step=="schedule":
                line = "新生课表贴出来了。下一站，图书馆正门。"
                choices.append(["schedule","领取本学期课表"])
            elif step=="exam":
                line = "期末考试开放。答对 %d 题即可通过，可补考。"%Rules.PASS_MARK
                choices.append(["exam","出示复习资料，开始答题"])
            else: line = "期末考试地点就在这里。" if "schedule" in s.completed else "新生先到北门找辅导员报到。"
        "library":
            if step=="card":
                line = "课表带来了？办好借书证，记得去参加体测。"
                choices.append(["card","办理借书证"])
            elif step=="materials":
                line = "最后一本复习资料刚被阿凯借走了！"
                detail = "他还在馆前，快追上去。骑车追也行，下车再交谈。"
                choices.append(["materials","查借阅记录，去找阿凯"])
            elif step=="pursuit": line = "沿着求索广场到林荫大道找，他骑着电动车。"
            elif "pursuit" in s.completed: line = "复习资料拿到了吧？考试在三号教学楼。"
            elif "card" in s.completed: line = "借书证有效，期末可以来我这里查复习资料。"
            else: line = "等你拿到课表，我就帮你办借书证。"
        "coach":
            if step=="fitness":
                line = "体测跑一整圈。找小林按 2，跟着金圈跑。"
                detail = "留意耐力恢复线，途中也能按 Q 喝饮料。"
                choices.append(["fitness","参加新生体测"])
            elif step=="signup":
                line = "选个项目吧！最后还有一场和阿凯的竞速。"
                detail = "篮球组选手先赢投篮或 3V3。跑步组也可拿篮球奖金。"
                choices.append(["run","报名跑步组"])
                choices.append(["basketball","报名篮球组"])
            elif step=="duel":
                line = "阿凯爱走捷径。备好饮料，等耐力满了再开跑。"
                detail = "投进 %d 球或赢一场三对三，运动会奖金 %d 金币。"%[Rules.WIN_SHOTS,Rules.REWARDS.bonus]
            elif "duel" in s.completed: line = "这场竞速跑了 %.2f 秒，下次再来挑战！"%s.duel_time
            else: line = "跑道上找小林计时，篮球场找阿泽挑战投篮。"
        "kai":
            if step=="meet":
                line = "一圈 %.2f 秒？运动会上，咱俩比个高低！"%s.lap_time
                detail = "确认约赛后解锁自行车，按 J 可以免费调车一次。"
                choices.append(["meet","一言为定，解锁自行车"])
            elif s.can_race():
                line = "你跑过金圈，我骑车走内场。看谁先到！"
                detail = "按 Q 补给，Esc 退出可重试。准备好再出发。"
                choices.append(["race","开始竞速"])
            elif step=="pursuit":
                line = "行啦，我认输。资料给你，三号教学楼见！"
                choices.append(["pursuit","取回复习资料"])
            elif step=="duel": line = "先拿下篮球项目，再来跟我较量。"
            elif "duel" in s.completed: line = "你挑的路线不错。下回我可要认真了。"
            else: line = "我这辆电动车可快了，运动会上见。"
        "senior":
            line = "社团活动缺人手，选一份兼职试试。" if s.job=="" else "先去交这份工吧。"+Rules.JOBS[s.job].task+"。"
            if s.job=="":
                for job in Rules.JOBS:
                    var info: Dictionary = Rules.JOBS[job]
                    choices.append([job,"%s    +%d 金币  ·  %d 耐力"%[info.name,info.pay,info.lift+info.cost]])
            detail = "送达后按 E 交工。修满 %d 学分后按 J 可购买或调取车辆。"%Rules.CHAPTERS[1].goal
        "keyring":
            line = "橙色钥匙牌上印着宿舍楼号。"
            choices.append(["find","拾起门禁钥匙"])
        "wallet":
            tag = "同学委托  /  遗失的卡包"
            line = "找到了！按原路回去，把卡包交给失主吧。"
            detail = "地图按 K 选中委托目标。"
        "exam":
            var question: Array = Rules.EXAM[term.question]
            title = "期末考试    %d / %d"%[term.question+1,Rules.EXAM.size()]
            line = question[0]
            detail = "答对 %d 题通过，离开后可重新答题。"%Rules.PASS_MARK
            for i in question[1].size(): choices.append(["answer%d"%i,question[1][i]])
        "ending":
            tag = "学期结算  /  林老师"
            title = s.verdict
            line = "你修满了 %d 学分，顺利通过这一学期！"%s.credits
            detail = "结余 %d 金币   ·   竞速 %.2f 秒   ·   篮球%s"%[s.final_coins,s.duel_time,"获胜" if s.bonus else "未获奖"]
        "journal":
            title = "学期手册"
            line = term.main_goal()[1]
            detail = "看金色标记找主线人物，按 M → J → Enter 到主线地点。"
            if "meet" in s.completed:
                detail = "空地调车，面向车辆按 F 骑行。购车后可反复免费调取。"
                for kind in ["bike","electric"]:
                    var label := "自行车" if kind=="bike" else "电动车"
                    if kind in s.owned: label = "调取我的"+label
                    elif kind=="bike" and s.bike_trial: label = "调取自行车    首次免费"
                    else: label = "购买%s    %d 金币"%[label,s.price(kind)]
                    choices.append([kind,label])
            if term.errands.timed(): choices.append(["stop_timer","放弃限时委托"])
            if not term.errands.active().is_empty(): choices.append(["orders","查看委托清单"])
        "orders":
            title = "委托清单"
            line = "选择一份委托，在右侧优先显示它的进度。"
            detail = "到达后按 E 交付，地图上按 K 可轮流选中目标。"
            for giver in term.errands.active():
                var job: Dictionary = term.errands.tasks[giver]
                var text := "%s   ·   %s   +%d 金币"%[term.title_for(giver),Rules.ERRANDS[job.kind].name,Rules.ERRANDS[job.kind].pay]
                choices.append(["track/"+giver,text])
    if s.job!="" and Rules.JOBS[s.job].target==id:
        var job: Dictionary = Rules.JOBS[s.job]
        choices.push_front(["finish_job","%s    +%d 金币"%[job.task,job.pay]])
        detail = "完成这份工作还需要 %d 耐力。"%job.cost
    choices.append(["leave","继续漫游" if id=="ending" else "离开"])
    return {"title":title,"tag":tag,"line":line,"detail":detail,"choices":choices}
