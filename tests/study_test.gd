extends SceneTree

const Watch = preload("res://game/minigames/patrol/watch.gd")
const Race = preload("res://game/minigames/library/seat_race.gd")
const Lesson = preload("res://game/lesson.gd")
const Places = preload("res://game/places.gd")
const Day = preload("res://game/core/campus_day.gd")
const Session = preload("res://game/session.gd")
var count := 0
var errors := 0

func expect(ok: bool, label: String) -> void:
    count+=1
    if not ok:
        push_error("FAIL "+label)
        errors+=1

func morning() -> void:
    var sample=Lesson.new().incident
    sample.restore({"index":1,"variant":1,"tried":7})
    expect(sample.selectable(1) and not sample.selectable(2),"preserve valid answer")
    sample.restore({"index":"bad"})
    expect(not sample.pending(),"invalid incident cannot trap a player")
    var desk := Places.xyz(Places.POINTS.usb[0])
    var pc := Places.xyz(Places.POINTS.console[0])
    var stage := Places.xyz(Places.POINTS.stage[0])
    for kind in 3:
        for variant in 3:
            var l := Lesson.new()
            l.incident.restore({"index":kind,"variant":variant})
            var pos := {1:desk,7:desk}
            var right := "pick"+str(variant)
            var wrong := "pick"+str((variant+1)%3)
            l.command(7,right,pos)
            expect(l.incident.pending(),"must register")
            l.command(1,"join",pos)
            l.command(7,"join",pos)
            for step in [["take",desk],["insert",pc],["power",pc],["hdmi",pc],["present",stage]]:
                pos={1:step[1],7:step[1]}
                var action: String=step[0]
                if not l.incident.blocks(action):
                    l.command(1,action,pos)
                    continue
                var before := l.snapshot()
                l.command(1,action,pos)
                expect(before==l.snapshot(),"cannot skip incident")
                l.command(7,right,{7:Vector3.ZERO})
                expect(l.incident.pending(),"cannot solve remotely")
                l.command(7,wrong,pos)
                expect(l.incident.pending() and l.incident.tried!=0,"wrong answer recorded")
                var replica := Lesson.new()
                replica.restore(l.snapshot())
                expect(replica.snapshot()==l.snapshot(),"replicate progress")
                l=replica
                l.command(1,right,pos)
                expect(l.incident.solved,"teammate can resolve")
                var after := l.snapshot()
                l.command(7,right,pos)
                expect(l.snapshot()==after,"late reply ignored")
            expect(l.completed and l.drive==-1 and l.hdmi,"lesson complete")
            l.restart()
            expect(l.incident.pending() and l.incident.index!=kind and not l.incident.tried,
                "new draw")

func watch_class() -> void:
    var partner := Watch.new(10)
    partner.choose(3)
    partner.knock()
    expect(partner.action==3,"no interruption during board work")
    while not partner.warning(): partner.tick(.05)
    partner.knock()
    expect(partner.action==0 and partner.exposure==0,"timely desk knock")
    for seed_value in 16:
        var w := Watch.new(seed_value)
        for i in 510:
            if w.done(): break
            w.choose(0 if w.calling() or w.warning() or w.watching() else 3)
            w.tick(.05)
        expect(w.passed() and w.strikes==0 and w.answered,"win by watching")
        expect(w.result().extra.course==8,"bounded bonus and roll call")
    var sleepy := Watch.new(2)
    for i in 500:
        sleepy.choose(2)
        sleepy.tick(.05)
    expect(sleepy.strikes==2 and not sleepy.passed() and sleepy.result().extra.is_empty(),
        "caught twice")
    var idle := Watch.new(4)
    for i in 500: idle.tick(.05)
    expect(idle.missed and not idle.passed() and idle.strikes==1,"idle player misses roll call")

func library() -> void:
    for slot in 8:
        var r := Race.new(slot)
        r.claim(slot)
        expect(r.seat==-1,"occupied seat")
        r.tick(r.opens[slot])
        r.claim(slot)
        r.claim((slot+1)%8)
        expect(r.seat==slot,"seat locked")
        for page in 3:
            while r.stage==Race.Stage.STUDY and absf(r.cursor()-r.center)>.05: r.tick(.02)
            r.write_note()
            if page==0:
                r.fetch((r.book+1)%3)
                expect(r.reserved==Race.HOLD-1.5,"wrong book costs time")
                r.fetch(r.book)
        expect(r.passed() and r.result().extra==Race.GAINS[Race.LAYOUT[slot]],"seat bonus")
    var late := Race.new(4)
    late.tick(late.opens[1]+Race.WINDOW)
    late.claim(1)
    expect(late.seat==-1,"seat already taken")
    late.tick(late.opens[1]-late.elapsed)
    late.claim(1)
    while late.stage==Race.Stage.STUDY and late.cursor()<late.center-.05: late.tick(.02)
    late.write_note()
    expect(late.stage==Race.Stage.SHELF,"reservation active")
    late.tick(Race.HOLD)
    expect(late.stage==Race.Stage.FIND and late.seat==-1 and late.notes==0,"reservation expires")
    late.tick(Race.LIMIT)
    expect(not late.passed() and late.result().extra.is_empty(),"library closes")
    var noisy := Race.new(1)
    noisy.tick(noisy.opens[0])
    noisy.claim(0)
    for i in 3: noisy.write_note()
    expect(noisy.noise==3 and noisy.stage==Race.Stage.FINISH and not noisy.passed(),"noise limit")

func rewards() -> void:
    var room := Session.new()
    var day := Day.new(room,null,null)
    for key in ["patrol","seats"]:
        var ticket: int=day.quests.begin(key)
        day.complete_challenge(key,ticket,{"passed":false})
        expect(day.ledger.is_empty() and day.quests.can_start(key),"no payment for failure")
        var retry: int=day.quests.begin(key)
        var success := {"passed":true,"line":"ok","extra":{"mood":1}}
        day.complete_challenge(key,ticket,success)
        expect(day.ledger.is_empty(),"stale ticket")
        day.complete_challenge(key,retry,success)
        day.complete_challenge(key,retry,success)
        day.complete_challenge(key,0,success)
        expect(day.ledger.size()==1 and day.life.obtained.has(key),"one daily reward")
        var saved := day.snapshot()
        day.restore(saved)
        expect(not day.quests.can_start(key),"claim persists")
        day.clock.sleep()
        day.update_clock()
        expect(day.quests.can_start(key),"available tomorrow")
        day.ledger.clear()
    room.free()

func _initialize() -> void:
    morning()
    watch_class()
    library()
    rewards()
    print("STUDY ",count," / failed: ",errors)
    quit(1 if errors else 0)
