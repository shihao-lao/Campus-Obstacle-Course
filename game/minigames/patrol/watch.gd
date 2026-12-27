extends RefCounted

const LENGTH := 24.0
const NOTES := 8.0
const BREAK := 5.0
const MOVES := ["听课","看手机","补觉","赶作业","传纸条"]
const PERKS := ["记笔记","心情","精力","课程","社交"]
const KEYS := ["","mood","energy","course","social"]
const CYCLE := 6.0
const TOLERANCE := .65
var elapsed := 0.0
var action := 0
var seconds := [0.0,0.0,0.0,0.0,0.0]
var diverted := 0.0
var exposure := 0.0
var strikes := 0
var call_at := 0.0
var answered := false
var missed := false
var feedback := ""
var flash := 0.0
var turns := []

func _init(seed_value := -1) -> void:
    var rng := RandomNumberGenerator.new()
    if seed_value>=0: rng.seed=seed_value
    for i in 4: turns.append(rng.randf_range(2.3,3.5))
    call_at=rng.randf_range(12.3,13.1)

func calling() -> bool:
    return not answered and not missed and elapsed>=call_at

# The teacher walks along the board, turns, and sweeps a cone across the room.
func phase() -> float:
    return fmod(elapsed,CYCLE)-turns[mini(3,int(elapsed/CYCLE))]

func watching() -> bool:
    return phase()>=0 and phase()<1.85

func warning() -> bool:
    return phase()>=-.85 and phase()<0

func done() -> bool:
    return strikes>=2 or elapsed>=LENGTH

func passed() -> bool:
    return done() and strikes<2 and seconds[0]>=NOTES and diverted>=BREAK

func choose(index: int) -> void:
    if done() or index not in range(MOVES.size()): return
    action=index
    if index==0 and calling():
        answered=true
        flash=1.1
        feedback="答到！老师点了点头。"

func caught(reason: String) -> void:
    strikes+=1
    action=0
    exposure=0
    feedback=reason+"   ·   已提醒 %d / 2 次" % strikes
    flash=1.4

func knock() -> void:
    if done() or not (warning() or watching()) or action==0: return
    action=0
    exposure=0
    feedback="同桌敲了敲桌子，你及时收心了。"
    flash=1.25

func tick(dt: float) -> void:
    if done() or dt<=0: return
    dt=minf(LENGTH-elapsed,dt)
    elapsed+=dt
    flash=maxf(0,flash-dt)
    if calling() and elapsed>=call_at+2.3:
        missed=true
        caught("点名没答到")
        return
    if action!=0 and watching():
        exposure+=dt*(1.4 if action==2 else 1.0)
        if exposure>=TOLERANCE: caught("被老师发现了")
        return
    exposure=maxf(0,exposure-dt*2)
    seconds[action]+=dt
    if action!=0: diverted+=dt

func reason() -> String:
    if strikes>=2: return "被提醒两次。老师转身时按 1 收心。"
    if seconds[0]<NOTES: return "笔记没记够，留出 8 秒认真听课。"
    if diverted<BREAK: return "趁老师板书，试一试其他活动，累计 5 秒。"
    return "点名答到，额外获得 2 点课程进度。" if answered else "笔记合格，下次记得答到。"

func result() -> Dictionary:
    var extra := {}
    if passed():
        for i in range(1,KEYS.size()):
            if seconds[i]>=1: extra[KEYS[i]]=mini(6,int(seconds[i]))
        if answered: extra.course=extra.get("course",0)+2
    return {"passed":passed(),"line":reason(),"extra":extra}
