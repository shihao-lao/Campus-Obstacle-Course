extends RefCounted

# Draw inside the existing exploration HUD, with its fonts, palette and helpers.
static func draw(hud, game) -> void:
    var center: float = hud.size.x*.5
    var origin := Vector2(center-292.,hud.size.y-194.)
    var student: Dictionary = game.STUDENTS[game.venue]
    if game.racing():
        var offset: Vector2 = game.points[game.next]-hud.point()
        var top := Vector2(center-211.,23.)
        hud.panel(Rect2(top,Vector2(422,83)),Color("0b231fee"),14)
        hud.arrow(top+Vector2(33,31),offset.rotated(hud.player.yaw),15.,hud.GOLD)
        hud.label(top+Vector2(61,38),"检查点  %02d / %02d    ·    %d m" % [game.next+1,game.points.size(),ceili(offset.length())],18,Color.WHITE,true)
        hud.label(top+Vector2(351,38),"%.2f s" % game.elapsed,20,hud.MINT,true,true)
        var hint := "跑进金圈      Shift  冲刺      Q  喝饮料      Esc  退出"
        if game.duel:
            var left: float = game.get_parent().semester.rival.remaining
            hint = "阿凯距终点 %d m     Shift  冲刺     Q  补给     Esc  退出"%ceili(left)
        hud.label(top+Vector2(211,66),hint,14,hud.PAPER,false,true)
        return

    if game.phase==game.Phase.MENU:
        var court: bool = game.venue==game.Venue.COURT
        var rules = game.SemesterRules
        var reward := "跑完一圈  +%d 金币"%rules.REWARDS.lap
        if court:
            reward = "投进 %d 球  +%d 金币    ·    3V3 获胜  +%d 金币"%[rules.WIN_SHOTS,rules.REWARDS.shoot,rules.REWARDS.match]
        dialogue(hud,game,student,Color("08756c") if court else Color("205282"),reward)
        return
    hud.panel(Rect2(origin,Vector2(584,164)),Color("0b231ff5"),16,Color("c0fbd657"))
    var title: String = student.challenge+"    /    "+student.place
    hud.label(origin+Vector2(24,34),title,16,hud.MINT,true)
    match game.phase:
        game.Phase.SHOOT:
            hud.label(origin+Vector2(373,34),"%04.1f 秒     %d / %d 球" % [game.SHOT_SECONDS-game.elapsed,game.made,game.attempts],17,Color.WHITE,true)
            var bar := origin+Vector2(24,65)
            hud.panel(Rect2(bar,Vector2(536,21)),Color("385751"),8)
            hud.panel(Rect2(bar+Vector2(536*(.5-game.HIT_HALF_WIDTH),0),Vector2(1072*game.HIT_HALF_WIDTH,21)),hud.MINT,4)
            hud.panel(Rect2(bar+Vector2(536*game.cursor()-4,-8),Vector2(8,37)),hud.GOLD,4)
            hud.label(origin+Vector2(24,132),"指针进入绿区时按空格投篮    ·    每球 2 分",16,hud.PAPER)
            hud.label(origin+Vector2(492,132),"Esc  退出",15,hud.MINT,true)
            if game.elapsed-game.last_shot < game.SHOT_COOLDOWN:
                hud.label(origin+Vector2(408,132),game.line,17,hud.GOLD,true,true)
        game.Phase.RESULT:
            hud.label(origin+Vector2(292,86),game.line,27,Color.WHITE,true,true)
            hud.label(origin+Vector2(292,133),"按 E 返回漫游    ·    %d 秒后自动关闭" % ceili(game.RESULT_SECONDS-game.elapsed),15,hud.MINT,false,true)

# Leave the characters in view while the selection moves in the corner.
static func dialogue(hud, game, student: Dictionary, accent: Color, reward := "") -> void:
    var ease := 1.-pow(1.-clampf(game.elapsed/.205,0.,1.),3.)
    var pos := Vector2(28.-(1.-ease)*360.,29.)
    var dark := Color("080d14e8")
    var highlight := Color("e1ff77")
    var keys: Array = game.dialogue_keys()
    var actions := {KEY_B:"自由练习",KEY_V:"3V3  半场赛",KEY_1:"闲聊",KEY_2:student.challenge,KEY_3:"离开"}
    hud.draw_rect(Rect2(pos,Vector2(309,72)),accent)
    hud.draw_rect(Rect2(pos+Vector2(0,72),Vector2(309,34)),dark)
    hud.label(pos+Vector2(15,48),student.name,30,Color.WHITE,true)
    hud.label(pos+Vector2(161,44),student.place,16,Color.WHITE,true)
    hud.label(pos+Vector2(15,95),"互动选项",14,highlight,true)
    hud.label(pos+Vector2(262,95),"%d / %d"%[game.selected+1,keys.size()],14,Color.WHITE,true)
    for i in keys.size():
        var at := pos+Vector2(0,106+i*40)
        var on: bool = i==game.selected
        var ink := dark if on else Color.WHITE
        hud.draw_rect(Rect2(at,Vector2(309,40)),Color("f6f7f9") if on else dark)
        if on: hud.draw_rect(Rect2(at,Vector2(5,40)),accent)
        hud.label(at+Vector2(15,26),actions[keys[i]],17,ink,true)
        hud.draw_rect(Rect2(at+Vector2(266,9),Vector2(26,22)),accent if on else Color("ffffff35"))
        hud.label(at+Vector2(279,25),OS.get_keycode_string(keys[i]),14,Color.WHITE,true,true)
    var footer := pos+Vector2(0,109+keys.size()*40)
    hud.draw_rect(Rect2(footer,Vector2(309,33)),dark)
    hud.label(footer+Vector2(15,22),"↑ ↓  选择         Enter  确认         Esc  离开",14,Color.WHITE,true)
    if reward!="":
        hud.draw_rect(Rect2(footer+Vector2(0,34),Vector2(309,35)),dark)
        hud.label(footer+Vector2(15,58),reward,14,hud.GOLD,true)
    var width: float = hud.bold.get_string_size(game.line,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x+111.
    var offset := Vector2((hud.size.x-width)*.5,hud.size.y-99.+(1.-ease)*88.)
    hud.draw_rect(Rect2(offset,Vector2(width,48)),dark)
    hud.label(offset+Vector2(20,32),student.name,20,highlight,true)
    hud.draw_line(offset+Vector2(72,13),offset+Vector2(72,35),Color("ffffff77"),1.)
    hud.label(offset+Vector2(91,32),game.line,20,Color.WHITE,true)
