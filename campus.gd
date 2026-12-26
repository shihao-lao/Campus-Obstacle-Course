extends Node3D

const Places = preload("res://game/places.gd")
const World = preload("res://game/campus_world.gd")
const Session = preload("res://game/session.gd")
const Interface = preload("res://game/interface.gd")
const Route = preload("res://game/route.gd")
const Activities = preload("res://game/activities.gd")
const Sound = preload("res://game/sound.gd")

const Day = preload("res://game/core/campus_day.gd")
const Hud = preload("res://game/ui/hud_controller.gd")
var store := preload("res://game/core/save_manager.gd").new()
var interactions := preload("res://game/player/interaction.gd").new(self)
var phone := preload("res://game/ui/phone.gd").new()
var runner := preload("res://game/minigames/runner.gd").new()
var orbit := preload("res://game/player/orbit.gd").new()
var sim
var restoring := false
var world := World.new()
var session := Session.new()
var ui := Interface.new()
var route := Route.new()
var camera := Camera3D.new()
var audio := Sound.new()
var life
var yaw := 0.0
var pitch := -.296
var arm := 4.45
var desired_arm := 4.45
var time := 0.0
var step_timer := 0.0
var hud_timer := 0.0
var nav := ""
var nav_key := ""
var nav_pos := Vector2.ZERO
var last_round := 1
var showed_result := false
var last_state := ""
var focus := true
var capture_requested := false
var captured_at := -1000
var look_age := 10.0
var focus_zoom := false
var mouse_sensitivity := 5
var pref := ConfigFile.new()
var showing_photo := false
var photo_path := ""
var local_ips: Array = []
var sensitivity := .0022
var guiding := false
var wait_for_release := {}

func _ready() -> void:
    if pref.load("user://controls.cfg")==OK:
        mouse_sensitivity = clampi(pref.get_value("mouse","speed",5),1,10)
    sensitivity = .0022 * pow(1.17, mouse_sensitivity-5)
    add_child(world)
    world.build()
    route.setup(world)
    add_child(camera)
    camera.near = .09
    camera.far = 820
    camera.fov = 65
    camera.current = true
    session.name = "Room"
    session.world = world
    add_child(session)
    add_child(audio)
    add_child(ui)
    ui.clicked.connect(dispatch)
    ui.hover_sound.connect(func(): audio.play("hover"))
    session.entered.connect(on_entered)
    session.left.connect(home)
    session.leaving.connect(save_game)
    session.day_changed.connect(on_day)
    session.message.connect(on_message)
    session.lesson_changed.connect(on_changed)
    session.roster_changed.connect(refresh)
    session.classroom_cue.connect(on_classroom_cue)
    get_window().focus_entered.connect(_focus.bind(true))
    get_window().focus_exited.connect(_focus.bind(false))
    home("")

func refresh_ips() -> void:
    local_ips.clear()
    var virtual := []
    for adapter in IP.get_local_interfaces():
        var label: String = (adapter.name+" "+adapter.friendly).to_lower()
        var candidate := local_ips
        for token in ["virtual","vethernet","vmware","hyper-v","wsl","docker","loopback","tailscale","zerotier","tap-"]:
            if label.contains(token):
                candidate = virtual
                break
        for ip in adapter.addresses:
            if ip.begins_with("192.168.") or ip.begins_with("10.") or (ip.begins_with("172.") and int(ip.get_slice(".",1)) in range(16,32)):
                candidate.append(ip)
    local_ips.append_array(virtual)
    if local_ips.is_empty():
        local_ips.append("127.0.0.1")

func _focus(gained: bool) -> void:
    if DisplayServer.get_name()=="headless":
        return
    focus = gained
    if not gained:
        session.wish = Vector2.ZERO
        session.jump = false
        focus_zoom = false
    if not gained and runner.active: runner.active.set_suspended(true)
    if session.active and session.mode=="solo":
        session.paused = not gained or ui.screen!="" or runner.active!=null
    sync_mouse()

func sync_mouse() -> void:
    if DisplayServer.get_name()=="headless":
        return
    var lock := capture_requested and session.active and focus and get_window().has_focus()
    var mode := Input.MOUSE_MODE_CAPTURED if lock else Input.MOUSE_MODE_VISIBLE
    if Input.mouse_mode!=mode:
        Input.mouse_mode = mode
        if lock:
            captured_at = Time.get_ticks_msec()

func _exit_tree() -> void:
    save_game()
    if DisplayServer.get_name()!="headless":
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func mouse(free: bool) -> void:
    capture_requested = not free
    focus_zoom = false
    sync_mouse()
    if session.active and session.mode=="solo":
        session.paused = free or runner.active!=null or not focus
    if free or runner.active:
        session.run=false
        session.wish = Vector2.ZERO
        session.jump = false

func home(reason: String) -> void:
    runner.close(false)
    mouse(true)
    guiding = false
    nav = ""
    nav_key = ""
    route.clear()
    life = null
    sim = null
    phone=preload("res://game/ui/phone.gd").new()
    world.update_props(session.lesson,-1)
    ui.notice_back.visible = false
    ui.home(reason,store.has_save())
    world.cycle.sync(450)
    camera.fov = 56
    menu_camera()

func menu_camera() -> void:
    camera.position = Vector3(15+sin(time*.12)*5,12.8+sin(time*.11)*1.1,22.6+cos(time*.12)*4.2)
    camera.look_at(Vector3(-25,3.8,-11.4))

func on_entered() -> void:
    if session.mode=="host":
        refresh_ips()
    sim=Day.new(session,ui,store)
    life=sim.life
    sim.reward.connect(on_reward)
    sim.message.connect(on_message)
    if restoring and not sim.load_slot():
        restoring=false
        sim=null
        session.stop("存档无法读取，请检查存档文件或新开游戏。")
        return
    yaw=sim.loaded_yaw
    pitch=sim.loaded_pitch
    arm=4.45
    desired_arm=arm
    camera.fov=65
    nav=sim.loaded_nav
    last_round=session.lesson.round_id
    showed_result=session.lesson.completed
    sim.sync_lesson()
    world.cycle.sync(sim.clock.minute)
    resume()
    follow(0)
    if restoring:
        ui.toast("已从备份恢复进度" if store.recovered else "欢迎回来 · 已恢复上次的进度")
    elif session.mode=="host":
        ui.toast("房间已开 · "+local_ips[0]+"    Esc 查看地址",5)
    else:
        ui.toast("张伟    去嘉会园吗？帮我带份饭呗！   Tab 回复",5)
    restoring=false
    audio.play("notice")

func on_reward(title: String,details: String) -> void:
    ui.show_reward(title,details)
    audio.play("collect")

func save_game() -> void:
    if sim: sim.save(nav,yaw,pitch)

func on_day(slept: bool) -> void:
    if runner.active and runner.key in ["patrol","seats"]:
        runner.cancel()
        ui.toast("新的一天开始了，请重新参加挑战")
    sim.new_day(slept)
    if slept:
        nav=""
        life.active_gate=-1
        if ui.screen=="bed": resume()
    refresh()

func on_classroom_cue(knock: bool) -> void:
    if runner.active and runner.key=="patrol":
        runner.active.receive_cue(knock)
    elif not knock and ui.screen=="" and Places.near(player().position,"patrol"):
        ui.toast("老师要转身了！按 K 敲桌提醒队友",1.5)

func on_message(text: String) -> void:
    ui.toast(text)
    audio.play("notice")

func on_changed() -> void:
    if not session.active or not sim: return
    var l=session.lesson
    if last_round!=l.round_id:
        last_round=l.round_id
        showed_result=false
        if session.actors_reset:
            runner.close(false)
            life.active_gate=-1
            nav=""
            yaw=0
            pitch=-.23
            resume()
    if l.completed and not showed_result:
        showed_result=true
        if session.my_id in l.members:
            life.award("lesson")
            audio.play("finish")
            if nav in ["usb","console","stage"]: nav=""
            var line := "准时到达，准备充分。" if l.on_time() else "虽迟但到，老师让你讲完了。"
            ui.toast(line+"   ·   %d 人到齐   %.1f 秒" % [l.members.size(),l.elapsed])
        else: ui.toast("同学完成了课堂展示")
    sim.sync_lesson()
    if ui.screen=="incident": interactions.event_card()
    refresh()

func resume() -> void:
    if not session.active:
        home("")
        return
    # Do not interpret a held mini-game control as a new walking command.
    for code in [KEY_W,KEY_S,KEY_A,KEY_D,KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN,KEY_R]:
        if Input.is_physical_key_pressed(code): wait_for_release[code]=true
    ui.clear_screen()
    session.paused = false
    mouse(false)
    refresh()

func activity_card() -> void:
    mouse(true)
    var l = session.lesson
    if l.completed:
        ui.card("activity","班群   /   早八已结束","展示已经完成",
            "可以参加其他校园活动，或从菜单重开一次展示。", [["map","浏览校园活动",1],["back","返回校园"]])
    elif session.my_id in l.members:
        var state := "课件在宿舍" if l.drive==0 else ("已插入 U 盘" if l.drive==-1 else ("你拿着课件" if l.drive==session.my_id else "队友拿着课件"))
        var display := "投影已就绪" if l.hdmi else ("请调整信号源" if l.powered else "投影待机")
        ui.card("activity","班群   /   早八进度","换到 3 号楼 101",
            "%s · %s\n参加 %d 人 · 已到讲台 %d 人\n%s" % [state,display,l.members.size(),
                l.participants_here(session.positions()),l.incident.summary()],
            [["cancel_nav","跟随早八路线",1],["map","去别处看看"],["leave","退出本次展示"]])
    else:
        var title := "今天的课换到 3 号楼 101"
        var desc: String="从宿舍公共桌取 U 盘，去教室调好投影。\n到齐后一起上台，迟到也可以完成。\n"+l.incident.summary()
        var bottom := "WASD 移动  ·  按住 R 沿路线走  ·  E 互动  ·  J 补报名"
        if session.mode=="host":
            bottom = "房主地址  " + "  /  ".join(local_ips.slice(0,2)) + "   ·   Esc 查看房间"
        elif session.mode=="guest":
            bottom = "你是同学 B · 可先去 101 教室准备投影"
        ui.card("activity","班群新消息   /   早八 · 小组随堂展示",title,desc,
            [["join_lesson","参加展示   ·   开始导航",1],["back","先自己逛逛"]],bottom)
        ui.shortcut = "join_lesson"

func pause_menu() -> void:
    mouse(true)
    session.paused = session.mode=="solo"
    var room := "单人校园"
    var body := "进度会自动保存到本机。菜单、地图和小游戏期间校园时间暂停。\nTab 打开手机，M 查看地图，J 查看早八。"
    if session.mode=="host":
        room = "双人房 · 你是房主"
        body = "本机 IPv4    " + "  /  ".join(local_ips.slice(0,3))+"\n同机可用 127.0.0.1  ·  UDP %d\n离开将关闭房间，打开菜单仍计时。" % Session.PORT
    elif session.mode=="guest":
        room = "双人房 · 你是同学 B"
        body = "打开菜单仍计时。退出后房主可以继续玩。"
    var opts := [["back","返回校园",1],["help","操作说明"],["settings","鼠标和声音"]]
    if session.mode!="guest":
        opts.append(["restart_confirm","重开早八"])
    opts.append(["exit_confirm","回主菜单"])
    ui.card("pause","下课去哪儿？   /   菜单",room,body,opts)

func settings_panel() -> void:
    ui.card("settings","操作设置   /   自动保存在本机","鼠标灵敏度    %d / 10" % mouse_sensitivity,
        "左右移动鼠标可以连续转身。\n在校园内锁定鼠标，按 Esc 或 M 释放。",[
            ["slower","调慢   −"],["faster","调快   +"],
            ["sound","声音  ·  "+("关" if ui.muted else "开")],["menu_back","返回",1]])

func help_panel() -> void:
    mouse(true)
    ui.card("help","按键指南   /   电脑键鼠","逛校园，做点感兴趣的事",
        "WASD 移动 · 鼠标或方向键转视角 · 滚轮调远近\nShift 跑步 · 空格跳跃 · E 互动 · F 交接 U 盘\nTab 手机 · J 早八 · M 地图 · 右键拉近 · Esc 菜单",
        [["study_help","课堂、抢座与早八事件"],["help_back","知道了",1],["about","关于游戏与开源许可"]],
        "按住 R 跟随路线，松开停下。跑圈需要自己控制。F11 切换全屏。")

func open_map() -> void:
    mouse(true)
    var l = session.lesson
    var enrolled: bool = session.my_id in l.members
    ui.active_nav = nav_key
    ui.map_screen(life.obtained,enrolled,l.completed)
    refresh()

func terminal() -> void:
    mouse(true)
    var l = session.lesson
    var info := "电脑接口  HDMI    /    "
    info += "已插盘" if l.drive==-1 else ("请插盘" if l.drive==session.my_id else ("U 盘还在宿舍" if l.drive==0 else "等待队友插盘"))
    info += "\n投影状态  " + ("已接通 HDMI" if l.hdmi else ("VGA 无信号" if l.powered else "电源关闭"))
    var options := []
    if l.drive==session.my_id:
        options.append(["do:insert","插入小组 U 盘",1])
    if not l.powered:
        options.append(["do:power","打开投影电源",1])
    elif not l.hdmi:
        options.append(["do:vga","切换到 VGA"])
        options.append(["do:hdmi","切换到 HDMI"])
    if l.drive==-1 and l.hdmi:
        options.append(["nav:present","去讲台右侧开始展示",1])
    options.append(["back","离开多媒体台"])
    last_state = "%s-%s-%s" % [l.drive,l.powered,l.hdmi]
    ui.card("console","3 号楼 101   /   讲台左侧","多媒体台",info,options)

func interact() -> void:
    interactions.interact()

func player():
    return session.people[session.my_id]

func dispatch(code: String) -> void:
    audio.play("click")
    if session.active and sim and interactions.command(code): return
    match code:
        "continue":
            restoring=true
            session.start("solo")
        "new_slot":
            ui.card("new_slot","单人校园   /   重新开始","从第一天重新开始？",
                "重新开始会替换本机的单人进度。已拍摄的照片会保留。",[["solo","重新开始",1],["back","保留进度"]])
        "solo","host":
            session.start(code)
        "join_form":
            ui.connect_panel(false)
        "join":
            if ui.address==null:
                return
            ui.ip_text = ui.address.text.strip_edges()
            ui.connect_panel(true)
            session.start("guest",ui.ip_text)
        "disconnect":
            session.stop()
        "quit":
            get_tree().quit()
        "help":
            help_panel()
        "study_help":
            ui.card("study_help","新玩法   /   按 M 选活动，按住 R 跟随路线","到达活动点后按 E",
                "课堂按 1 听课和答到，板书时按 2–5 做小动作。\n抢座按 1–8 选绿色空位，空格翻页，按 1–3 取书。\n早八按 J 报名，到现场根据线索处理突发事件。",
                [["help","返回操作说明",1]],"课堂和抢座每日首次通过有奖励。Esc 暂停，Q 放弃。")
        "settings":
            settings_panel()
        "slower","faster":
            mouse_sensitivity = clampi(mouse_sensitivity+(-1 if code=="slower" else 1),1,10)
            sensitivity = .0022 * pow(1.17, mouse_sensitivity-5)
            pref.set_value("mouse","speed",mouse_sensitivity)
            pref.save("user://controls.cfg")
            settings_panel()
        "menu_back":
            pause_menu()
        "about":
            ui.credits()
        "help_back":
            if session.active:
                pause_menu()
            else:
                home("")
        "sound":
            ui.muted = not ui.muted
            audio.muted = ui.muted
            if ui.screen=="settings":
                settings_panel()
            elif session.active:
                pause_menu()
            else:
                home("")
        "back":
            if session.joining:
                session.stop()
            else:
                resume()
        "map":
            open_map()
        "join_lesson","leave":
            nav = ""
            if code=="join_lesson":
                if life.active_gate>0: interactions.drop("track")
                sim.quests.track("lesson")
            session.perform("join" if code=="join_lesson" else "leave")
            resume()
        "cancel_nav":
            nav = ""
            if life.active_gate>0: interactions.drop("track")
            sim.quests.track("lesson" if ui.screen=="activity" else "")
            resume()
        "restart_confirm":
            ui.card("confirm","早八   /   重来一次","让大家回到宿舍？",
                "会重置报名、U 盘和投影，所有人回到出生点。\n其他活动的记录会保留。", [["restart","确认重开",1],["back","取消"]])
        "restart":
            session.paused = false
            session.perform("restart")
        "album":
            var err := OS.shell_open(photo_path.get_base_dir())
            if err!=OK:
                ui.toast("相册没有打开，可在游戏数据目录查看")
        "exit_confirm":
            ui.card("confirm","本次校园   /   离开","确定回到主菜单？",
                "进度将自动保存到本机。" if session.mode=="solo" else "房主离开会关闭房间，联机进度只在本局保留。", [["disconnect","回主菜单",1],["back","留下来"]])
        _:
            var bits := code.split(":")
            if bits[0]=="do":
                session.perform(bits[1])
            elif bits[0]=="nav":
                if bits[1]=="usb":
                    if session.my_id not in session.lesson.members or session.lesson.completed:
                        activity_card()
                    else:
                        sim.quests.track("lesson")
                        nav=""
                        resume()
                    return
                var target:=bits[1]
                if life.active_gate>=1 and target!="track":
                    interactions.drop("track")
                    ui.toast("已结束本次跑圈")
                nav="" if target=="present" else target
                if target=="present": sim.quests.track("lesson")
                elif target=="stage" and sim.quests.can_start("defense"):
                    sim.quests.begin("defense")
                elif target=="market" and sim.quests.active("club"):
                    sim.quests.track("club")
                resume()
            elif bits[0]=="act":
                var result: String = life.respond(bits[1],bits[2])
                match result:
                    "run":
                        sim.quests.begin("track")
                        nav = "track"
                        resume()
                    "retry":
                        audio.play("miss")
                    _:
                        if ui.screen=="result":
                            audio.play("collect")
                if ui.screen=="result" and nav==bits[1]:
                    nav = ""
            elif bits[0]=="photo":
                capture_photo(bits[1]=="self")

func capture_photo(selfie: bool) -> void:
    if showing_photo:
        return
    showing_photo = true
    ui.base.hide()
    route.clear()
    for p in session.people.values():
        p.tag.hide()
    if selfie:
        var center := Vector3.ZERO
        var students := 0
        for p in session.people.values():
            if Places.near(p.position,"market"):
                center += p.position
                students += 1
                p.model.show()
                p.target_yaw = PI
                p.model.rotation = Vector3(0,PI,0)
        center /= maxf(1,students)
        var eye_distance := 4.0 if students==1 else 6.6
        camera.fov = 58
        camera.position = center+Vector3(0,1.61,eye_distance)
        camera.look_at(center+Vector3(0,1.30,0))
    await RenderingServer.frame_post_draw
    var image := get_viewport().get_texture().get_image()
    var dir := ProjectSettings.globalize_path("user://相册")
    DirAccess.make_dir_recursive_absolute(dir)
    photo_path = dir.path_join("后街_" + Time.get_datetime_string_from_system().replace(":","-") + "_%d.png" % Time.get_ticks_msec())
    var ok := image!=null and image.save_png(photo_path)==OK
    ui.base.show()
    showing_photo = false
    if not session.active:
        return
    for id in session.people:
        session.people[id].tag.visible = id!=session.my_id
    if ok:
        sim.photo_saved()
        audio.play("collect")
        nav = ""
        ui.card("result","校园相册   /   后街夜市","照片已经保存",
            ("摄影社采风完成！" if life.club_joined else "下次去求索广场看看摄影社吧。")+"\n照片保存在本机，退出校园仍可查看。",
            [["album","打开相册目录",1],["back","继续逛校园"]])
    else:
        ui.card("result","校园相册","暂时无法保存","检查磁盘空间或相册目录的写入权限。",[["back","返回"]])

func _input(event: InputEvent) -> void:
    if event is InputEventKey and not event.pressed: wait_for_release.erase(event.physical_keycode)
    if showing_photo:
        return
    if runner.active and not (event is InputEventKey and event.keycode==KEY_F11):
        if focus: runner.active.handle(event)
        get_viewport().set_input_as_handled()
        return
    if event is InputEventMouseButton and capture_requested and event.pressed:
        sync_mouse()
    if event is InputEventKey and event.pressed and not event.echo:
        if event.keycode==KEY_F11:
            var window := get_window()
            window.mode = Window.MODE_WINDOWED if window.mode==Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
            get_viewport().set_input_as_handled()
            return
        if event.keycode==KEY_ESCAPE:
            if ui.screen in ["menu"]:
                return
            if ui.screen=="phone" and phone.page!="home":
                phone.open(self)
            elif session.active and ui.screen=="":
                pause_menu()
            elif ui.screen=="help":
                dispatch("help_back")
            elif ui.screen in ["about","study_help"]:
                help_panel()
            elif ui.screen in ["confirm","settings"]:
                pause_menu()
            else:
                dispatch("back")
            get_viewport().set_input_as_handled()
            return
        if ui.screen!="":
            if ui.screen=="incident" and event.keycode in [KEY_1,KEY_2,KEY_3]:
                var index: int=event.keycode-KEY_1
                if session.lesson.incident.selectable(index): session.perform("pick"+str(index))
                get_viewport().set_input_as_handled()
            elif event.keycode in [KEY_TAB,KEY_P] and ui.screen=="phone":
                resume()
                get_viewport().set_input_as_handled()
            elif event.keycode==KEY_M and ui.screen=="map":
                resume()
            elif event.keycode==KEY_J and ui.screen=="activity":
                resume()
            elif (event.keycode==KEY_ENTER or event.keycode==KEY_KP_ENTER) and ui.shortcut!="" and get_viewport().gui_get_focus_owner()==null:
                dispatch(ui.shortcut)
                get_viewport().set_input_as_handled()
            return
        if not session.active:
            return
        match event.physical_keycode:
            KEY_TAB,KEY_P:
                phone.open(self)
                get_viewport().set_input_as_handled()
            KEY_M: open_map()
            KEY_J: activity_card()
            KEY_E: interact()
            KEY_F: session.perform("pass")
            KEY_K:
                if session.mode!="solo" and Places.near(player().position,"patrol"):
                    session.perform("knock")
            KEY_SPACE:
                session.jump = true
                if player().position.y<.18:
                    audio.play("jump")
    if not session.active or ui.screen!="" or not focus or not capture_requested:
        return
    if event is InputEventMouseMotion:
        var motion: Vector2 = event.screen_relative
        # Ignore the one-off Windows cursor warp on recapture, never absolute X/Y.
        if Time.get_ticks_msec()-captured_at<50 and motion.length()>180:
            return
        if motion.length_squared()>0:
            look_age = 0
            var scale := sensitivity*(.68 if focus_zoom else 1.0)
            yaw = wrapf(yaw-motion.x*scale,-PI,PI)
            pitch = clampf(pitch-motion.y*scale,-1.12,.54)
    elif event is InputEventMouseButton:
        if event.button_index==MOUSE_BUTTON_RIGHT:
            focus_zoom = event.pressed
        elif event.pressed and event.button_index==MOUSE_BUTTON_WHEEL_UP:
            desired_arm = maxf(1.85,desired_arm-.4)
        elif event.pressed and event.button_index==MOUSE_BUTTON_WHEEL_DOWN:
            desired_arm = minf(6.5,desired_arm+.4)

func held(code: Key) -> float:
    if wait_for_release.has(code): return 0.0
    return 1.0 if Input.is_physical_key_pressed(code) else 0.0

func _physics_process(dt: float) -> void:
    if not session.active:
        return
    var exploring: bool=ui.screen=="" and focus and not showing_photo and runner.active==null
    sim.tick(dt,exploring)
    world.cycle.sync(session.clock.minute)
    if sim.dirty or sim.elapsed>=12.0:
        if sim.local(): save_game()
        else:
            sim.dirty=false
            sim.elapsed=0
    if session.paused or not exploring: return
    guiding = false
    if ui.screen=="" and focus and not showing_photo:
        yaw = wrapf(yaw+(held(KEY_LEFT)-held(KEY_RIGHT))*dt*2,-PI,PI)
        pitch = clampf(pitch+(held(KEY_UP)-held(KEY_DOWN))*dt*1.2,-1.12,.54)
        var axes := Vector2(held(KEY_D)-held(KEY_A),held(KEY_S)-held(KEY_W))
        session.wish = axes.rotated(-yaw).limit_length()
        session.run = held(KEY_SHIFT)>0.0
        if held(KEY_R)>0 and axes.is_zero_approx() and nav_key!="" and life.active_gate<1:
            follow_route(dt)
    if life.active_gate>0:
        var result: String = life.tick(dt,Places.plane(player().position))
        if result=="gate":
            audio.play("collect")
        elif result=="finish":
            nav = ""
            audio.play("finish")
            mouse(true)
            life.lap_result()

func follow_route(dt: float) -> void:
    var actor = player()
    var loc := Places.plane(actor.position)
    if Places.nearest(actor.position)==nav_key and Places.near(actor.position,nav_key,-.46):
        return
    route.find(loc,nav_pos)
    var dest := route.next_turn(loc)
    var dir := loc.direction_to(dest)
    guiding = true
    # Keep the controls responsive while easing the camera around corners.
    if look_age>1.0:
        yaw = wrapf(lerp_angle(yaw,atan2(-dir.x,-dir.y),1.0-exp(-dt*4.6)),-PI,PI)
        pitch = lerpf(pitch,-.235,1.0-exp(-dt*2.8))
    var remaining := loc.distance_to(nav_pos)
    session.run = session.run and remaining>5.0
    session.wish = dir

func follow(dt: float) -> void:
    var p = player()
    orbit.update(self,dt)
    var running: bool=p.speed>6
    if p.speed>1.0 and p.position.y < .11:
        step_timer -= dt
        if step_timer<=0:
            audio.play("step")
            step_timer = .259 if running else .375

func refresh() -> void:
    if not session.active or life==null or runner.active: return
    Hud.update(self)

func _process(dt: float) -> void:
    time += dt
    look_age += dt
    sync_mouse()
    if not session.active:
        menu_camera()
        return
    if showing_photo or runner.active:
        return
    follow(dt)
    if ui.screen=="console":
        var l = session.lesson
        if last_state!=("%s-%s-%s" % [l.drive,l.powered,l.hdmi]):
            terminal()
    hud_timer -= dt
    if hud_timer <=0:
        hud_timer = .049
        refresh()
