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
        hud.label(top+Vector2(211,66),"跑进金圈      Shift  冲刺      鼠标  转向      Esc  退出",14,hud.PAPER,false,true)
        return

    hud.panel(Rect2(origin,Vector2(584,164)),Color("0b231ff5"),16,Color("c0fbd657"))
    var title: String = student.name+"    /    "+student.place
    if game.phase != game.Phase.MENU: title = student.challenge+"    /    "+student.place
    hud.label(origin+Vector2(24,34),title,16,hud.MINT,true)
    match game.phase:
        game.Phase.MENU:
            hud.label(origin+Vector2(24,77),game.line,19,Color.WHITE,true)
            var options := ["闲聊",student.challenge,"离开"]
            for i in options.size():
                var at := origin+Vector2(24+182*i,101)
                hud.panel(Rect2(at,Vector2(172,42)),Color("1b433b"),9)
                hud.panel(Rect2(at+Vector2(9,8),Vector2(27,26)),hud.MINT,6)
                hud.label(at+Vector2(22,27),str(i+1),16,hud.INK,true,true)
                hud.label(at+Vector2(101,27),options[i],16,Color.WHITE,true,true)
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
