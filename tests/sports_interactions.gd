extends SceneTree

var game
var player
var sports
var checks := 0
var failures := 0
var shots := ""

func _initialize() -> void:
    call_deferred("run")


func check(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        printerr("FAIL ",what)


func key(code: Key, pressed: bool) -> void:
    var event := InputEventKey.new()
    event.keycode = code
    event.physical_keycode = code
    event.pressed = pressed
    Input.parse_input_event(event)
    Input.flush_buffered_events()


func tap(code: Key) -> void:
    key(code,true)
    key(code,false)


func frames(count: int) -> void:
    for i in count: await physics_frame


func photo(label: String) -> void:
    if shots.is_empty(): return
    await RenderingServer.frame_post_draw
    check(root.get_texture().get_image().save_png(shots+"/"+label+".png")==OK,label)


func arrive(index: int) -> void:
    tap(KEY_M)
    tap(KEY_1+index)
    tap(KEY_ENTER)
    await frames(24)
    var npc = sports.students[sports.nearby_student()]
    print("Landing ",index," player=",player.position," npc=",npc.position)
    check(player.actions.prompt.contains("交谈"),"approach prompt")
    check(npc.skeleton!=player.model.skeleton and npc.motion!=player.model.motion,"independent Kai rig")
    check(absf(player.position.y-npc.position.y)<.065,"ground height")
    await photo("arrival-"+str(index))


func talk() -> void:
    tap(KEY_E)
    await frames(30)
    check(sports.phase==sports.Phase.MENU and player.actions.prompt=="","only dialogue visible")
    if not sports.active(): return
    var student = sports.students[sports.venue]
    var dir: Vector3 = player.position-student.position
    check(dir.normalized().dot(-student.global_basis.z.normalized())>.98,"turn to player")
    tap(KEY_1)
    check(sports.line in sports.STUDENTS[sports.venue].lines,"campus line")
    var previous: String = sports.line
    tap(KEY_1)
    check(sports.line!=previous,"fresh line on repeat")
    check(player.model.motion.emote==&"","player gesture unaffected")


func check_exit() -> void:
    check(not sports.active() and sports.elapsed==0. and sports.made==0 and sports.attempts==0,"reset game")
    check(not sports.marker and sports.points.is_empty() and sports.next==0,"clear course")
    check(not player.frozen and not is_finite(player.face_override) and not player.jump_queued,"release controls")
    check(game.page==game.Page.WALK,"no pause menu")


func run() -> void:
    if not "campus-qa" in OS.get_cmdline_user_args():
        quit(2)
        return
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("shots="):
            shots = arg.trim_prefix("shots=")
            root.unfocusable = true
            root.position = Vector2i(-5100,-4200)
            DirAccess.make_dir_recursive_absolute(shots)
    game = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
    root.add_child(game)
    current_scene = game
    player = game.player
    sports = player.actions.sports
    await frames(25)
    check(sports.students.size()==2 and player.actions.prompt=="","local students only")
    await arrive(2)
    await talk()
    await photo("dialogue")
    var start: Vector3 = player.position
    key(KEY_W,true)
    for code in [KEY_E,KEY_G,KEY_SPACE,KEY_Z,KEY_M,KEY_R]: tap(code)
    await frames(14)
    key(KEY_W,false)
    check(start.distance_to(player.position)<.01 and game.page==game.Page.WALK,"dialogue input isolation")
    tap(KEY_3)
    check_exit()
    await talk()
    tap(KEY_2)
    tap(KEY_SPACE)
    check(sports.attempts==1 and sports.made==0 and not player.jump_queued,"early miss without jumping")
    tap(KEY_ESCAPE)
    check_exit()
    await talk()
    tap(KEY_2)
    await frames(32)
    tap(KEY_SPACE)
    tap(KEY_SPACE)
    await frames(2)
    check(sports.made==1 and sports.attempts==1 and player.is_on_floor(),"one timed hit")
    await photo("shoot")
    game.on_focus(false)
    var paused_at: float = sports.elapsed
    await frames(8)
    check(sports.elapsed==paused_at,"focus suspends timer")
    game.on_focus(true)
    if shots!="": sports.elapsed = sports.SHOT_SECONDS-.1
    await frames(12 if shots!="" else 880)
    check(sports.phase==sports.Phase.RESULT and sports.line.contains("2 分"),"score")
    await photo("score")
    if shots!="": sports.elapsed = sports.RESULT_SECONDS-.1
    await frames(12 if shots!="" else 185)
    check_exit()
    key(KEY_S,true)
    # Cover the same three metres at the current walking speed.
    await frames(ceili(3.0 * Engine.physics_ticks_per_second / player.walk_speed) + 5)
    key(KEY_S,false)
    check(player.actions.prompt=="" and player.position.distance_to(start)>2.,"walk away, hide prompt")
    await arrive(6)
    await talk()
    tap(KEY_2)
    await frames(4)
    check(sports.racing() and sports.marker and sports.next==0,"start lap")
    var direction: Vector2 = sports.points[0]-game.hud.point()
    check(direction.rotated(player.yaw).normalized().dot(Vector2.UP)>.99,"camera faces first ring")
    for target in sports.points:
        # Measured on the two J16 goal mouths and the painted inner/outer kerbs.
        var local: Vector2 = (target-Vector2(294.38747,-91.43025)).rotated(0.427)
        var radius := Vector2(maxf(absf(local.x)-42.195,0.),local.y).length()
        check(radius>40.15 and radius<41.39,"checkpoint in lane four")
    check(sports.points.back().distance_to(game.Atlas.stop_point(6))<.02,"closed lap")
    await photo("lap")
    var later: Vector2 = sports.points[2]
    player.position = Vector3(later.x,.02,later.y)
    await frames(2)
    check(sports.next==0,"cannot skip checkpoints")
    tap(KEY_ESCAPE)
    check_exit()
    await arrive(6)
    await talk()
    tap(KEY_2)
    var count: int = sports.points.size()
    check(count>5 and sports.next==0 and sports.get_child_count()==3,"fresh course")
    for code in [KEY_M,KEY_R,KEY_SPACE,KEY_E,KEY_Z,KEY_G]: tap(code)
    check(sports.racing() and not player.jump_queued,"race input isolation")
    if shots!="":
        for target in sports.points:
            player.position = Vector3(target.x,.02,target.y)
            await frames(2)
    else:
        # Steer the actual player through the course using normal sprint and collision.
        key(KEY_W,true)
        key(KEY_SHIFT,true)
        for i in 4200:
            if not sports.racing(): break
            var delta: Vector2 = sports.points[sports.next]-game.hud.point()
            player.yaw = atan2(-delta.x,-delta.y)
            await physics_frame
        key(KEY_SHIFT,false)
        key(KEY_W,false)
    print("Lap ",sports.next,"/",count," ",sports.line," at ",player.position)
    check(sports.phase==sports.Phase.RESULT and sports.next==count and not sports.marker,"finish lap")
    tap(KEY_E)
    check_exit()
    await arrive(6)
    await talk()
    tap(KEY_2)
    player.position = Vector3(250.,.03,12.)
    await frames(3)
    check_exit()
    await arrive(6)
    await talk()
    tap(KEY_2)
    player.recover()
    await frames(5)
    check_exit()
    check(player.actions.prompt=="" and sports.get_child_count()==2,"relocation cleanup")
    tap(KEY_ESCAPE)
    check(game.page==game.Page.PAUSE,"normal Esc restored")
    print("HUBU SPORTS checks: ",checks," failed: ",failures)
    quit(int(failures>0))
