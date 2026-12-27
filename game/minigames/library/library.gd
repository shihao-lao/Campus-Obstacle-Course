extends "res://game/minigames/study_challenge.gd"

const Race = preload("res://game/minigames/library/seat_race.gd")
const LEAF = Color("d0edce")
const OAK = Color("e6b87e")
const COVERS = [Color("a9402c"),Color("345c82"),GREEN]
const WRITE = Rect2(376,568,528,68)
var race

func start_round(data: Dictionary) -> void:
    practice=data.get("practice",false)
    race=Race.new(data.get("seed",-1))

func advance(dt: float) -> void:
    if started and outcome.is_empty():
        race.tick(dt)
        if race.stage==Race.Stage.FINISH: outcome=race.result()

func play_key(code: Key) -> void:
    var index := int(code)-KEY_1
    match race.stage:
        Race.Stage.FIND: race.claim(index)
        Race.Stage.SHELF: race.fetch(index)
        Race.Stage.STUDY:
            if code in [KEY_SPACE,KEY_E,KEY_ENTER]: race.write_note()

func seat_rect(i: int) -> Rect2:
    return Rect2(80+i%4*188,166+int(i/4.0)*168,178,154)

func shelf_rect(i: int) -> Rect2:
    return Rect2(122+i*232,204,191,235)

func play_click(at: Vector2) -> void:
    match race.stage:
        Race.Stage.FIND:
            for i in 8:
                if seat_rect(i).has_point(at): race.claim(i)
        Race.Stage.SHELF:
            for i in 3:
                if shelf_rect(i).has_point(at): race.fetch(i)
        Race.Stage.STUDY:
            if WRITE.has_point(at): race.write_note()

func hall() -> void:
    box(60,111,784,403,Color("f2dbad"),20)
    label("北窗    /    阅览室 A",86,126,273,17,INK,true)
    label("抢到座位后自动放下书包",560,126,256,16,MUTED,true,true)
    for i in 8:
        var tile := seat_rect(i)
        var x := tile.position.x
        var y := tile.position.y
        var free: bool=race.available(i)
        var remaining: float=race.opens[i]-race.elapsed
        var soon: bool=remaining<1.0 and remaining>=0
        if tile.has_point(hover): box(x-3,y-3,184,160,GOLD,12)
        box(x,y,178,154,LEAF if free else PAPER,10)
        box(x+10,y+10,28,27,GREEN if free else INK,7)
        label(str(i+1),x+10,y+11,28,17,PAPER,true,true)
        label(Race.TYPES[Race.LAYOUT[i]]+"座",x+44,y+11,121,18,INK,true)
        box(x+27,y+51,124,51,Color("b67d4b"),6)
        box(x+27,y+48,124,50,OAK,6)
        book(x+37,y+53,29,36,COVERS[i%3])
        box(x+114,y+69,25,18,INK,6)
        draw_line(Vector2(x+126,y+77),Vector2(x+121,y+58),GREEN,4,true)
        oval(Vector2(x+120,y+58),Vector2(20,10),GREEN)
        if not free:
            oval(Vector2(x+89,y+99),Vector2(33,15),COVERS[(i+1)%3])
            draw_circle(Vector2(x+89,y+82),21,Color("273c46"),true,-1,true)
        else:
            box(x+64,y+95,50,15,GREEN,6)
        var status := "使用中"
        if free: status="空座  %.1f 秒" % (remaining+Race.WINDOW)
        elif soon: status="正在收书…"
        label(status,x+7,y+117,164,17,GREEN if free else (ORANGE if soon else MUTED),true,true)
        if free: box(x+10,y+144,maxf(5,158*(remaining+Race.WINDOW)/Race.WINDOW),5,GREEN,2)

func shelf() -> void:
    box(60,111,784,403,Color("75503d"),20)
    label("借阅区   /   带回《"+Race.BOOKS[race.book]+"》",84,138,736,25,PAPER,true,true)
    box(71,441,762,23,OAK,5)
    for i in 3:
        var rect := shelf_rect(i)
        var x := rect.position.x
        if rect.has_point(hover): box(x-5,199,201,245,GOLD,8)
        book(x,204,191,235,COVERS[i])
        box(x+14,212,171,18,COVERS[i],3)
        label("0"+str(i+1),x+27,237,130,24,GOLD,true)
        label(Race.BOOKS[i],x+16,300,162,26,WHITE,true,true)
        for line in 3: box(x+33,354+line*9,120-line*16,3,CREAM,1)
    label("按 1 / 2 / 3 或点击书本     ·     选错扣 1.5 秒保留时间",77,470,750,17,WHITE,true,true)

func notebook() -> void:
    box(60,111,784,403,OAK,20)
    box(96,144,712,325,GREEN,10)
    for x in [108,456]:
        box(x,132,342,322,PAPER,9)
        for line in 8:
            draw_line(Vector2(x+16,208+line*30),Vector2(x+325,208+line*30),Color("cddbd5"),1)
    label("自习笔记   /   第 %d 页" % mini(3,race.notes+1),131,154,274,22,INK,true)
    label("轻声翻页",484,154,272,21,MUTED,true)
    for i in 3:
        var written: bool=i<race.notes
        box(133,221+i*45,22,22,GREEN if written else LEAF,5)
        if written: label("✓",133,218+i*45,22,18,PAPER,true,true)
        label(["选择研究主题","摘录资料","核对结论"][i],168,218+i*45,241,19,INK,written)
    book(662,224,98,118,COVERS[race.book])
    label("借阅书目",484,224,164,17,MUTED)
    label("《"+Race.BOOKS[race.book]+"》",481,262,177,19,INK,true)
    label("已借到" if race.notes>=1 else "写完第一页去取书",484,303,172,16,GREEN,true)
    box(144,378,616,44,Color("e4e3d1"),12)
    var x: float=144+616*race.center
    var radius: float=616*race.half_width()
    box(x-radius,378,2*radius,44,GREEN,10)
    var px: float=144+616*race.cursor()
    box(px-6,359,12,62,INK,3)
    box(px-4,361,8,52,GOLD,2)
    var tip := PackedVector2Array([Vector2(px-6,420),Vector2(px+6,420),Vector2(px,433)])
    draw_colored_polygon(tip,INK)

func paint() -> void:
    frame("图书馆抢座","阅览室 A   /   闭馆前的自习",Race.LIMIT-race.elapsed)
    var finding: bool=race.seat<0
    if finding: hall()
    elif race.stage==Race.Stage.SHELF: shelf()
    else: notebook()
    if finding:
        label("等同学收书离座",892,137,304,25,GOLD,true)
        label("空位只留 %.2f 秒，按数字或点击。" % Race.WINDOW,892,186,302,17,WHITE)
        for i in Race.TYPES.size():
            label(Race.TYPES[i]+"座",892,235+i*37,140,18,WHITE,true)
            label(Race.PERKS[i],1050,235+i*37,142,18,MINT,true)
        label("抢座 → 翻页 → 取书 → 再翻两页",892,436,302,16,GOLD,true)
        label("安静座的绿色区域更宽，适合新手。",892,470,302,16,WHITE)
    else:
        var kind: int=Race.LAYOUT[race.seat]
        label("%02d   /   %s座" % [race.seat+1,Race.TYPES[kind]],892,136,300,25,GOLD,true)
        label("座位加成     "+Race.PERKS[kind] if not practice else "练习中，奖励已领取",892,179,300,17,WHITE)
        meter("笔记页数",race.notes,3,232,MINT,true)
        if race.stage==Race.Stage.SHELF:
            meter("书包留座 / 秒",race.reserved,Race.HOLD,308,GOLD)
            label("找对书后自动回座位。",892,399,304,18,WHITE,true)
            label("离座超时需重新抢座，笔记重写。",892,441,304,16,MINT)
        else:
            meter("打扰同学",race.noise,3,308,Color("ff9974"),true)
            label("笔尖到绿色区域时按空格。",892,399,304,18,WHITE,true)
            label("连续完成三页，打扰三次则失败。",892,441,306,16,MINT)
    if started and outcome.is_empty():
        var hint := "按 1–8 或点绿色空座，其他同学也在等位。"
        if race.stage==Race.Stage.SHELF: hint="拿回《"+Race.BOOKS[race.book]+"》，书包只能保留 6 秒。"
        if race.stage==Race.Stage.STUDY:
            action_button(WRITE,"空格   /   轻声翻页")
            hint="看准再按，错过可以等下一次。"
        label(race.feedback if race.flash>0 else hint,82,527,1116,18,
            RED if race.flash>0 else INK,true,true)
        if race.stage!=Race.Stage.STUDY:
            var borrowing: bool=race.stage==Race.Stage.SHELF
            var clock: float=race.reserved if borrowing else Race.LIMIT-race.elapsed
            var text := "保留座位" if borrowing else "距离闭馆"
            label(text+"     %.1f 秒" % clock,80,577,1120,26,INK,true,true)
            box(264,632,752,10,Color("dfd8bd"),5)
            var total := Race.HOLD if borrowing else Race.LIMIT
            box(264,632,maxf(5,752*clock/total),10,GREEN,5)
    footer()
