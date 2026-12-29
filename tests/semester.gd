extends "ride_layout.gd"

# Input and scene integration, using the same Explorer and key events as the ride checks.
func run() -> void:
    await boot()
    await stamina_on_track()
    var term = player.actions.semester
    await check_cast(term)
    await enrol(term)
    await commissions(term)
    await campus_work(term)
    await transport(term)
    await sports_day(term)
    await match_rewards(term)
    await finals(term)
    print("SEMESTER ",checks," failed=",failures)
    quit(int(failures>0))

func stamina_on_track() -> void:
    await arrive(6)
    tap(KEY_E)
    await frames(4)
    tap(KEY_2)
    var meter = player.stamina
    var full: float = meter.value
    key(KEY_W,true)
    key(KEY_SHIFT,true)
    for i in 1500:
        var delta: Vector2 = sports.points[sports.next]-game.hud.point()
        player.yaw = atan2(-delta.x,-delta.y)
        await physics_frame
        if i==60: check(meter.value<full and absf(player.speed-7.6)<.06,"sprint drains at existing pace")
        if meter.exhausted: break
    check(meter.exhausted and meter.value==0.,"sprinting to exhaustion")
    await frames(24)
    check(meter.exhausted and meter.value>0. and absf(player.speed-1.65)<.06,"walk even with Shift held until recovered")
    key(KEY_W,false)
    await frames(135)
    check(not meter.exhausted and meter.value>=full*.3,"rest restores sprint")
    key(KEY_W,true)
    await frames(25)
    check(absf(player.speed-7.6)<.06,"sprint resumes")
    key(KEY_W,false)
    key(KEY_SHIFT,false)
    tap(KEY_ESCAPE)
    await frames(20)

func check_cast(term) -> void:
    var cast = term.cast
    check(cast.members.size()==16,"7 fixed, 9 random")
    check(cast.things.has_all(["board","keyring","wallet"]),"all interactive objects reachable")
    for id in cast.members:
        var q = cast.members[id]
        var here: Vector3 = q.home
        var floor_point: Vector3 = people.ground.floor_at(here)
        check(floor_point.is_finite() and floor_point.distance_to(here)<.04 and people.ground.can_stand(here),"on pavement "+id)
        check(game.Atlas.inside(Vector2(here.x,here.z)),"in bounds "+id)
        check(not people.occupied(here,1.,q),"other actors clear "+id)
        for b in rides.fleet:
            if b.rideable and b.at.distance_to(here)<2.35: check(false,"blocks a rack "+id)
    check(not cast.members.kai.enabled,"rival waits until first meeting")
    print("CAST ",cast.members.size()," props ",cast.things.size())

func walk_from_map(term,id: String,shortcut: Key) -> void:
    tap(KEY_M)
    tap(shortcut)
    check(game.guide.guided_id==id and game.guide.selected==term.stop_for(id),"map selection "+id)
    tap(KEY_ENTER)
    await frames(22)
    var target: Vector3 = term.position_of(id)
    key(KEY_W,true)
    for tick in 440:
        if player.position.distance_to(target)<1.7: break
        await physics_frame
    key(KEY_W,false)
    await frames(8)
    check(player.position.distance_to(target)<2.4,"can walk to "+id+" without changing the guided heading")

func visit(term,id: String) -> void:
    var pos: Vector3 = term.position_of(id)
    var origin: Vector3 = game.Atlas.STOPS[term.stop_for(id)][2]
    var delta := (origin-pos).slide(Vector3.UP).normalized()
    var spot: Vector3 = people.ground.floor_at(pos+delta*1.45,.3,.4)
    check(spot.is_finite() and people.ground.can_stand(spot),"clear approach to "+id)
    if not spot.is_finite(): return
    if not term.errands.timed() and term.main_goal()[0]==id:
        await walk_from_map(term,id,KEY_J)
    elif not term.errands.timed() and term.errands.has_target(id):
        await walk_from_map(term,id,KEY_K)
    else:
        await approach(spot,atan2(delta.x,delta.z))
    check(player.actions.prompt!="","prompt for "+id)
    tap(KEY_E)
    await frames(4)
    check(term.subject==id,"E opens "+id)

func choose(code: Key = KEY_1) -> void:
    tap(code)
    await frames(12)

func enrol(term) -> void:
    var state = term.progress
    await visit(term,"lin")
    await choose(KEY_ESCAPE)
    check(state.step=="enrol","leaving does not accept")
    await visit(term,"lin")
    await choose()
    check(state.step=="dorm","student ID and map")
    player.recover()
    await frames(15)
    check(state.step=="dorm","R preserves progress")
    await visit(term,"dorm")
    await choose()
    await visit(term,"food")
    await choose()
    check(state.chapter==2 and state.coins==18 and state.drinks==1,"paid meal and free drink")
    player.stamina.spend(100.)
    await choose(KEY_Q)
    check(state.drinks==0 and player.stamina.value>=55. and not player.stamina.exhausted,"Q drinks")
    for id in ["lin","board","library","coach"]:
        await visit(term,id)
        await choose()
    check(state.step=="lap" and state.credits==4,"real landmarks to fitness test")

func commissions(term) -> void:
    var board = term.errands
    var old: int = term.progress.credits
    var initial: int = term.progress.coins
    check(board.tasks.size()==6,"6 givers")
    for id in term.cast.visitors:
        if not board.tasks.has(id):
            var q = term.cast.members[id]
            check(not q.data.interactable,"passerby only")
            continue
        await visit(term,id)
        check(term.dialog.choices[0][1]=="接受" and "金币" in term.dialog.detail,"offer has reward")
        await choose(KEY_ESCAPE)
        check(board.tasks[id].status==board.Status.OPEN,"declining keeps offer")
        await visit(term,id)
        await choose()
        check(board.tasks[id].status==board.Status.ACTIVE,"accepted "+id)
        var task = board.tasks[id]
        var target_id: String = board.target(id)
        if task.limit>0.:
            var remain: float = task.remaining
            var before: Vector3 = player.position
            tap(KEY_M)
            await frames(25)
            check(task.remaining==remain,"map freezes countdown")
            tap(KEY_4)
            tap(KEY_ENTER)
            check(game.page==game.Page.MAP,"no fast travel during timed delivery")
            tap(KEY_M)
            tap(KEY_R)
            await frames(3)
            check(player.position.distance_to(before)<.05,"no R shortcut during delivery")
        var gold: int = term.progress.coins
        await visit(term,target_id)
        await choose(KEY_ESCAPE)
        if target_id=="wallet":
            check(board.target(id)==id and gold==term.progress.coins,"lost item requires return")
            await visit(term,id)
            await choose(KEY_ESCAPE)
        check(task.status==board.Status.DONE and term.progress.coins>gold,"correct hand-in "+id)
        check(not board.accept(id) and term.progress.credits==old,"no free credits or repeat")
    check(term.progress.coins>initial and board.history.size()==6,"all six paid")

func run_course(limit: int, supply := false) -> void:
    key(KEY_W,true)
    key(KEY_SHIFT,true)
    for i in limit:
        if not sports.racing(): break
        var delta: Vector2 = sports.points[sports.next]-game.hud.point()
        player.yaw = atan2(-delta.x,-delta.y)
        if supply and player.stamina.value<30. and player.actions.semester.progress.drinks>0: tap(KEY_Q)
        await physics_frame
    key(KEY_W,false)
    key(KEY_SHIFT,false)
    check(sports.phase==sports.Phase.RESULT and sports.next==sports.points.size(),"complete all rings")
    print("RESULT ",sports.line)
    tap(KEY_E)
    await frames(15)

func campus_work(term) -> void:
    var s = term.progress
    tap(KEY_M)
    tap(KEY_J)
    check(game.guide.selected==6,"map selects current main goal")
    await choose(KEY_ENTER)
    await frames(12)
    await choose(KEY_E)
    await choose(KEY_2)
    await run_course(4500)
    check(s.step=="meet" and s.lap_time>0. and term.cast.members.kai.enabled,"rival appears after lap")
    await visit(term,"kai")
    await choose()
    check(s.credits==6 and s.chapter==3,"unlock chapter 3")
    await visit(term,"senior")
    await choose()
    check(s.job=="parcel" and term.carrying(),"pick up at union")
    await visit(term,"dorm")
    var money: int = s.coins
    await choose()
    check(s.coins==money+28 and s.step=="lost" and s.credits==9,"earn wages")
    await visit(term,"dorm")
    await choose()
    var q = people.crowd[0]
    await walk_from_map(term,"friend",KEY_J)
    await choose(KEY_E)
    await choose(KEY_2)
    check(people.speaker==q and s.step=="find","the existing directions option offers a clue")
    await choose(KEY_ESCAPE)
    await visit(term,"keyring")
    await choose()
    await visit(term,"dorm")
    await choose()
    check(s.credits==12 and s.chapter==4,"return key")

func transport(term) -> void:
    var s = term.progress
    var cash: int = s.coins
    for kind in ["bike","electric"]:
        await approach(Vector3(277.,.025,-94. if kind=="bike" else -86.),0.)
        await choose(KEY_J)
        await choose(KEY_1 if kind=="bike" else KEY_2)
        check(rides.personal.has(kind),"delivery to open ground "+kind)
        if not rides.personal.has(kind): continue
        var b = rides.personal[kind]
        check(b==rides.candidate and b.rideable,"normal F prompt")
        tap(KEY_F)
        await frames(124)
        check(rides.current==b and rides.phase==rides.Phase.RIDE,"ride personal "+kind)
        player.stamina.spend(100.)
        for code in [KEY_E,KEY_J,KEY_B,KEY_V]: tap(code)
        await frames(60)
        check(not term.is_open() and not people.speaker and not sports.active(),"no quest while riding")
        check(player.stamina.value>0.,"riding regenerates")
        tap(KEY_F)
        await frames(90)
        check(not rides.current and not b.box.disabled,"normal dismount")
    check(s.coins==cash-36 and rides.fleet.size()==487,"free first bike and paid electric")
    await approach(Vector3(277.,.025,-82.),0.)
    await choose(KEY_J)
    await choose(KEY_2)
    check(s.coins==cash-36 and rides.fleet.size()==487 and rides.candidate==rides.personal.electric,"recall without duplicating")
    await approach(Vector3(277.,.025,-78.),0.)
    await choose(KEY_J)
    await choose(KEY_1)
    check(s.coins==cash-48 and "bike" in s.owned and rides.fleet.size()==487,"bike purchase reuses trial vehicle")
    await approach(Vector3(277.,.025,-74.),0.)
    await choose(KEY_J)
    await choose(KEY_1)
    check(s.coins==cash-48 and rides.candidate==rides.personal.bike,"owned bike costs nothing to recall")
    player.recover()
    await frames(55)

func sports_day(term) -> void:
    var s = term.progress
    await visit(term,"coach")
    await choose(KEY_2)
    check(not s.can_race() and term.main_goal()[0]=="hoops","basketball entry")
    game.arrive(2)
    await frames(30)
    await choose(KEY_E)
    await choose(KEY_2)
    var balance: int = s.coins
    for i in 990:
        if sports.phase!=sports.Phase.SHOOT: break
        if absf(sports.cursor()-.5)<.02 and sports.elapsed-sports.last_shot>.5 and sports.made<4:
            tap(KEY_SPACE)
        await physics_frame
    check(s.bonus and s.coins==balance+24 and s.can_race(),"basketball win and one sports day bonus")
    await choose(KEY_E)
    await visit(term,"kai")
    await choose()
    check(sports.duel and term.cast.members.kai.riding,"rival on bike")
    var pos: Vector3 = term.position_of("kai")
    await frames(90)
    check(term.position_of("kai").distance_to(pos)>5.,"rival moves")
    tap(KEY_ESCAPE)
    await frames(20)
    check(not sports.active() and not term.cast.members.kai.riding and s.step=="duel","cancel and retry")
    await visit(term,"kai")
    await choose()
    for i in 2150:
        if not sports.racing(): break
        await physics_frame
    check(sports.phase==sports.Phase.RESULT and s.step=="duel" and s.credits==14,"loss cannot grant win")
    await choose(KEY_E)
    await visit(term,"food")
    await choose(KEY_2)
    await visit(term,"kai")
    await choose()
    await run_course(2250,true)
    check(s.chapter==5 and s.credits==20 and s.duel_time>0.,"win using course and drink")

func match_rewards(term) -> void:
    await arrive(2)
    var league = player.actions.court.league
    var state = term.progress
    var start: int = state.coins
    for win in [false,true]:
        await choose(KEY_V)
        await choose(KEY_ENTER)
        await frames(78)
        var sim = league.game
        check(league.active and sim.phase==sim.Phase.LIVE,"3v3 from campus")
        var energy: float = player.stamina.value
        await frames(20)
        check(player.stamina.value<energy,"3v3 uses campus stamina")
        # Stage the last dead ball only. The real phase change handles payout.
        sim.score[0 if win else 1] = sim.rules.target
        sim.phase = sim.Phase.DEAD
        sim.left = .01
        await frames(35)
        var award: int = term.Rules.REWARDS.match if win else 0
        check(sim.phase==sim.Phase.FINAL and state.coins==start+award,"single payout on game over")
        check(league.get("prize")==award,"final scoreboard reports the prize")
        await choose(KEY_ESCAPE)
        check(not league.active and state.credits==20,"3v3 exit preserves chapter")

func finals(term) -> void:
    var s = term.progress
    await visit(term,"library")
    await choose()
    check(s.step=="pursuit","library record")
    for i in 2:
        var start: Vector3 = term.position_of("kai")
        if term.rival.leg==i:
            tap(KEY_M)
            tap(KEY_J)
            tap(KEY_ENTER)
            await frames(22)
            key(KEY_W,true)
            for tick in 150:
                if term.rival.leg>i: break
                await physics_frame
            key(KEY_W,false)
        check(term.cast.members.kai.riding and term.rival.leg==i+1,"rider flees "+str(i))
        for j in 700:
            if term.rival.route.is_empty(): break
            await physics_frame
        check(start.distance_to(term.position_of("kai"))>35.,"second campus site "+str(i))
    await visit(term,"kai")
    await choose()
    check(s.step=="exam","get notes")
    await visit(term,"board")
    await choose()
    for i in 3: await choose(KEY_1)
    check(s.step=="exam" and s.credits==22,"fail and retry")
    await visit(term,"board")
    await choose()
    for answer in [KEY_2,KEY_1,KEY_3]: await choose(answer)
    check(s.step=="register" and s.credits==26,"pass exam")
    await visit(term,"lin")
    await choose()
    check(s.credits==30 and term.subject=="ending" and s.verdict=="优秀学生","semester completed")
    await choose(KEY_ESCAPE)
    await visit(term,"lin")
    await choose()
    check(s.credits==30 and s.completed.size()==20,"view result without duplicating credits")
    await choose(KEY_ESCAPE)
    game.handle_title("end")
    await frames(8)
    check(term.progress.credits==0 and term.progress.coins==24 and rides.fleet.size()==485,"home clears semester inventory")
    game.handle_title("start")
    await frames(24)
    check(term.cast.members.size()==16 and people.roster.size()==32 and term.errands.history.is_empty(),"fresh semester")
