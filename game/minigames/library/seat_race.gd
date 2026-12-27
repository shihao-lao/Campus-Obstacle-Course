extends RefCounted

const TYPES := ["靠窗","安静","插座","双人","门口"]
const PERKS := ["心情 +5","学习 +3","课程 +6","社交 +4","精力 +5"]
const GAINS := [{"mood":5},{"study":3},{"course":6},{"social":4},{"energy":5}]
const LAYOUT := [0,1,2,0,3,3,1,4]
const BOOKS := ["统计学","程序设计","校园摄影"]
const LIMIT := 25.0
const HOLD := 6.0
const WINDOW := 2.25
enum Stage { FIND, STUDY, SHELF, FINISH }
var stage := Stage.FIND
var elapsed := 0.0
var opens := []
var seat := -1
var book := 0
var reserved := 0.0
var notes := 0
var progress := 0.0
var center := .5
var noise := 0
var feedback := ""
var flash := 0.0
var rng := RandomNumberGenerator.new()

func _init(seed_value := -1) -> void:
    if seed_value>=0: rng.seed=seed_value
    var order := range(8)
    for i in 8:
        var slot: int=order.pop_at(rng.randi_range(0,order.size()-1))
        opens.append(.45+slot*.82)
    book=rng.randi_range(0,BOOKS.size()-1)

func available(index: int) -> bool:
    return index in range(8) and elapsed>=opens[index] and elapsed<opens[index]+WINDOW

func feedback_for(line: String) -> void:
    feedback=line
    flash=1.2

func claim(index: int) -> void:
    if stage!=Stage.FIND or index not in range(8): return
    if not available(index):
        feedback_for("这张桌子还坐着人，等绿色空位亮起。")
        return
    seat=index
    stage=Stage.STUDY
    flash=0
    reset_cursor()

func reset_cursor() -> void:
    progress=0.0
    center=rng.randf_range(.27,.73)

func cursor() -> float:
    return 1.0-absf(fmod(progress,2.0)-1.0)

func half_width() -> float:
    return .18 if LAYOUT[seat]==1 else .13

func write_note() -> void:
    if stage!=Stage.STUDY: return
    if absf(cursor()-center)>half_width():
        noise+=1
        feedback_for("翻页太响了！等笔尖进入绿色区域。")
        if noise>=3: stage=Stage.FINISH
        reset_cursor()
        return
    notes+=1
    flash=0
    reset_cursor()
    if notes==1:
        stage=Stage.SHELF
        reserved=HOLD
    elif notes>=3:
        stage=Stage.FINISH

func fetch(index: int) -> void:
    if stage!=Stage.SHELF or index not in range(3): return
    if book!=index:
        reserved=maxf(0,reserved-1.5)
        feedback_for("拿错书了，少了 1.5 秒。")
        if reserved<=0: lose_seat()
        return
    stage=Stage.STUDY
    flash=0

func lose_seat() -> void:
    stage=Stage.FIND
    notes=0
    seat=-1
    feedback_for("离座超时，书包已收回。再找空位！")

func tick(dt: float) -> void:
    if stage==Stage.FINISH or dt<=0: return
    elapsed=minf(LIMIT,elapsed+dt)
    flash=maxf(0,flash-dt)
    if elapsed>=LIMIT:
        stage=Stage.FINISH
        return
    if stage==Stage.FIND:
        for i in 8:
            while elapsed>=opens[i]+WINDOW:
                opens[i]+=6.56
    elif stage==Stage.SHELF:
        reserved=maxf(0,reserved-dt)
        if reserved<=0: lose_seat()
    else:
        progress+=dt*(.67+.13*notes)

func passed() -> bool:
    return stage==Stage.FINISH and notes==3 and noise<3

func reason() -> String:
    if passed(): return TYPES[LAYOUT[seat]]+"座自习完成   ·   "+PERKS[LAYOUT[seat]]
    if noise>=3: return "三次打扰同学。试试绿色区域更宽的安静座。"
    return "闭馆时间到了。下次先抢亮起的绿色空位。"

func result() -> Dictionary:
    return {"passed":passed(),"extra":GAINS[LAYOUT[seat]] if passed() else {},"line":reason()}
