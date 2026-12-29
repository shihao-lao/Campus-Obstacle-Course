extends SceneTree

const Progress = preload("res://scripts/semester/progress.gd")
const Stamina = preload("res://scripts/semester/stamina.gd")
const Errands = preload("res://scripts/semester/errands.gd")
const Rules = preload("res://scripts/semester/semester_config.gd")

var failures := 0
var checks := 0

func check(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        printerr("FAIL ",what)

func _initialize() -> void:
    var term := Progress.new()
    check(term.credits==0 and term.coins==24 and term.chapter==1,"new semester")
    check(not term.advance("register") and term.credits==0,"no skipping to the ending")
    check(term.advance("enrol") and term.advance("dorm"),"enrolment and check-in")
    check(not term.advance("dorm") and term.credits==1,"no repeat credit")
    var meter := Stamina.new()
    meter.spend(100.)
    check(term.buy("meal",meter) and term.coins==18 and term.chapter==2 and term.credits==2,"first meal and first chapter")
    check(term.buy("drink",meter) and term.coins==15,"pay for a takeaway drink")
    meter.spend(100.)
    check(term.drink(meter) and not meter.exhausted and meter.value==55.,"drink clears exhaustion")
    for i in 5: check(term.buy("drink",meter),"buy with exact change")
    check(not term.buy("drink",meter) and term.coins==0,"no overdraft")
    check(term.credits==2,"shop cannot farm credits")
    semester(term,meter)
    errands(Errands.new(),Progress.new())
    work_and_sports()
    endings()
    print("SEMESTER RULES ",checks," failed=",failures)
    quit(int(failures>0))

func semester(term, meter) -> void:
    for id in ["brief","schedule","card","fitness"]: check(term.advance(id),id)
    term.sports_result("lap",68.)
    check(term.advance("meet") and term.credits==6 and term.chapter==3,"lap and first meeting unlock bikes")
    var balance: int = term.coins
    meter.spend(100.)
    check(not term.start_job("parcel",meter),"rest before taking a heavy job")
    meter.restore(100.)
    check(term.start_job("parcel",meter) and meter.value<100.,"parcel costs stamina")
    check(not term.finish_job("food",meter) and term.coins==balance,"no wrong address")
    check(term.finish_job("dorm",meter) and term.coins>balance and term.credits==9,"delivery pays once")
    check(not term.finish_job("dorm",meter) and term.credits==9,"no duplicate turn-in")
    for id in ["lost","clue","find","keys"]: check(term.advance(id),id)
    check(term.credits==12 and term.chapter==4,"lost key returned")
    term.sign_up("basketball")
    check(not term.can_race(),"qualify at the court when registered for basketball")
    term.sports_result("shoot",0.)
    check(not term.can_race(),"missing all shots does not qualify")
    term.sports_result("shoot",4.)
    check(term.can_race() and term.bonus and term.credits==14,"court win, bonus coins only")
    term.race_result(29.,false)
    check(term.step=="duel","can retry a loss")
    term.race_result(29.,true)
    check(term.chapter==5 and term.credits==20,"rival beaten")
    term.advance("materials")
    term.advance("pursuit")
    check(not term.grade(1) and term.step=="exam","failed exam can be retaken")
    check(term.grade(2) and term.credits==26,"pass, but still have to register")
    check(term.advance("register") and term.step=="end" and term.credits==30,"30 credits only after registration")
    check(not term.advance("register") and term.credits==30,"finale is idempotent")

func errands(board,s) -> void:
    board.offer("a","lunch")
    board.offer("b","wallet")
    board.offer("c","express",70.)
    check(board.accept("a") and not board.accept("a"),"one active task per giver")
    check(board.accept("b") and board.accept("c"),"different students can be helped together")
    check(board.resolve("wrong",s)==0 and s.coins==24,"no remote payout")
    check(board.resolve("dorm",s)>0 and s.credits==0,"deliveries pay coins only")
    check(board.resolve("dorm",s)==0 and not board.accept("a"),"cooldown blocks repeat")
    check(board.resolve("wallet",s)==0 and board.target("b")=="b","bring back the lost item")
    check(board.resolve("b",s)>0,"return it to the owner")
    var balance: int = s.coins
    check(board.tick(71.).size()==1 and board.resolve("library",s)==0 and s.coins==balance,"deadline enforced")
    board.tick(150.)
    check(board.tasks.a.kind!="lunch" and board.accept("a"),"new offer after cooldown")
    check(s.credits==0 and s.step=="enrol","side jobs never affect story")
    board.cancel("a")
    board.offer("a","lunch")
    board.accept("a")
    board.offer("d","relay")
    board.accept("d")
    board.accept("c")
    board.tracked = "a"
    check(board.active().front()=="a","handbook can prioritise any active quest")
    check(board.active()[1]=="c","show countdown directly under the tracked task")
    check(board.timed() and board.carrying(),"timed delivery still counts")
    board.cancel("c")
    check(not board.timed(),"abandoning a timed job restores normal travel")

func work_and_sports() -> void:
    var s := Progress.new()
    var meter := Stamina.new()
    for id in Rules.JOBS:
        var data: Dictionary = Rules.JOBS[id]
        meter.restore(Rules.MAX_STAMINA)
        var before := s.coins
        check(s.start_job(id,meter) and not s.start_job(id,meter),"one job at a time "+id)
        check(s.coins==before and s.finish_job(data.target,meter),"paid only at destination "+id)
        check(s.coins==before+data.pay and s.credits==0,"pay outside chapter 3 "+id)
        check(meter.value==Rules.MAX_STAMINA-data.lift-data.cost,"job stamina "+id)
    meter.restore(Rules.MAX_STAMINA)
    meter.travel(1.,true,false,false,false,true)
    check(meter.value==Rules.MAX_STAMINA-Rules.CARRY_COST,"carrying drains while walking")
    meter.spend(Rules.MAX_STAMINA)
    meter.travel(1.,true,false,false,false,true)
    check(meter.exhausted and meter.value==Rules.WALK_REGEN,"recovery walk even with a parcel")
    meter.restore(Rules.MAX_STAMINA)
    meter.travel(1.,false,false,false,true,false)
    check(meter.value==Rules.MAX_STAMINA-Rules.COURT_COST,"basketball practice costs stamina")
    check(s.sports_result("match",0.)==0 and not s.bonus,"losing a match pays nothing")
    check(s.sports_result("match",1.)==Rules.REWARDS.match and not s.bonus,"regular match pays base reward")
    var low := Progress.new()
    low.advance("enrol")
    low.advance("dorm")
    low.credits = 0
    check(not low.advance("meal") and low.chapter==1 and low.step=="meal","credit gate cannot be bypassed")

func endings() -> void:
    for row in [[true,80,32.,"优秀学生"],[false,25,28.,"校园车神"],[true,25,32.,"运动之星"],
                [false,80,32.,"勤工之星"],[false,25,32.,"合格新生"]]:
        var s := Progress.new()
        for item in Rules.STORY:
            match item[0]:
                "signup":
                    s.sign_up("run")
                    check(s.can_race(),"track entry needs no basketball win")
                    if row[0]:
                        check(s.sports_result("match",1.)==Rules.REWARDS.match+Rules.REWARDS.bonus,"optional bonus")
                        check(s.sports_result("shoot",5.)==Rules.REWARDS.shoot,"no duplicate bonus")
                "duel": s.race_result(row[2],true)
                "register":
                    s.coins = row[1]
                    s.advance("register")
                _: s.advance(item[0])
        s.sports_result("lap",56.)
        check(s.verdict==row[3] and s.final_coins==row[1] and s.credits==30,"fixed ending "+row[3])
