extends SceneTree

# 60 Hz replay with the real character controller and animation library.
# The first shot uses the player camera. The rest use a tracking camera for inspection.
var stage
var player
var camera := Camera3D.new()
var label := Label.new()
var output := ""
var full := false
var seen := {}
const PICKS := [26,124,180,250,300,375,410,430,440,450,458,468,485,550,616,693,751,816,892,946,978,1023,1071]


func _initialize() -> void:
    call_deferred("run")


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


func caption(text: String) -> void:
    label.text=text


func setup_label() -> void:
    var layer := CanvasLayer.new()
    layer.layer=12
    stage.add_child(layer)
    var box := StyleBoxFlat.new()
    box.bg_color=Color("0d2926ea")
    box.set_corner_radius_all(12)
    box.set_content_margin_all(16)
    box.content_margin_top=11
    box.content_margin_bottom=11
    label.add_theme_stylebox_override("normal",box)
    label.add_theme_color_override("font_color",Color("dcffed"))
    label.add_theme_font_override("font",stage.hud.bold)
    label.add_theme_font_size_override("font_size",19)
    label.position=Vector2(32,630)
    layer.add_child(label)


func change_shot(index: int) -> void:
    stage.arrive(index)
    stage.hud.minimal=true
    if index==6: player.relocate(Vector3(222,.15,-78.5),-1.48,-.10)
    if index==3: player.relocate(player.position,player.yaw+PI,-.12)
    camera.current=true
    camera.fov=49. if index==6 else 46.
    for i in 24:
        pose_camera(300 if index==6 else (540 if index==2 else 750))
        await RenderingServer.frame_post_draw


func pose_camera(frame: int) -> void:
    if frame<300: return
    var p: Vector3 = player.global_position
    if frame<540:
        var jump := clampf(p.y+.05,0.,1.1)
        var center := Vector3(p.x+.27,1.02+jump*.53,p.z)
        var angle := lerpf(.55,-.42,float(frame-300)/240.)
        camera.position = center+Vector3(sin(angle)*3.68,.49,cos(angle)*3.68)
        camera.look_at(center)
    elif frame<750:
        var center: Vector3 = p+Vector3.UP*(.95-player.camera_drop*.53)
        var angle: float = player.yaw+PI-.67-float(frame-540)*.0042
        camera.position = center+Vector3(sin(angle)*3.25,.42,cos(angle)*3.25)
        camera.look_at(center)
    else:
        var center := p+Vector3.UP*.97
        var angle := -.71+.34-.62*smoothstep(750.,1080.,float(frame))
        camera.position = center+Vector3(sin(angle)*3.25,.29,cos(angle)*3.25)
        camera.look_at(center)


func run() -> void:
    var params := OS.get_cmdline_user_args()
    if not "campus-qa" in params or DisplayServer.get_name()=="headless":
        quit(2)
        return
    root.unfocusable=true
    root.position=Vector2i(-5100,-4200)
    output=ProjectSettings.globalize_path("res://build/motion/preview")
    full = "full" in params
    for arg in params:
        if arg.begins_with("shots="): output=arg.trim_prefix("shots=")
    DirAccess.make_dir_recursive_absolute(output)
    stage=load("res://scenes/maps/hubu.tscn").instantiate()
    root.add_child(stage)
    current_scene=stage
    player=stage.player
    stage.hud.minimal=true
    stage.add_child(camera)
    camera.far=565.
    camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    setup_label()
    for i in 50: await RenderingServer.frame_post_draw
    for frame in 1080:
        match frame:
            0: caption("香樟街    /    自然待机")
            48:
                tap(KEY_Z)
                key(KEY_W,true)
                caption("Z    切换慢走")
            185:
                tap(KEY_Z)
                caption("W    慢跑")
            299: key(KEY_W,false)
            300:
                await change_shot(6)
                key(KEY_W,true)
                caption("一号体育场    /    慢跑")
            370:
                key(KEY_SHIFT,true)
                caption("Shift    冲刺")
            411:
                tap(KEY_SPACE)
                caption("空格    起跳 · 腾空 · 落地")
            501:
                key(KEY_SHIFT,false)
                key(KEY_W,false)
            540:
                await change_shot(2)
                caption("Ctrl    按住蹲下")
            564: key(KEY_CTRL,true)
            614:
                key(KEY_W,true)
                caption("Ctrl  +  W    蹲走")
            698: key(KEY_W,false)
            708:
                key(KEY_CTRL,false)
                caption("松开 Ctrl    起身")
            750:
                await change_shot(3)
                tap(KEY_T)
                caption("T    交谈手势")
            938:
                tap(KEY_G)
                caption("G    跳舞")
            1058: tap(KEY_G)
        pose_camera(frame)
        await RenderingServer.frame_post_draw
        var motion = player.model.motion
        if not seen.has(motion.state):
            seen[motion.state] = frame
            print("Frame ",frame,"  ",motion.state,"  ",player.position)
        if full or frame in PICKS:
            var image := root.get_texture().get_image()
            if image.save_jpg(output+"/%04d.jpg"%frame,.973)!=OK:
                push_error("Frame write failed")
                quit(1)
                return
    print("Motion replay: ",seen.size()," states, 1080 frames")
    for needed in [&"idle",&"walk",&"jog",&"sprint",&"takeoff",&"air",&"land",&"crouch",&"creep",&"talk",&"dance",&"brake"]:
        if not seen.has(needed):
            push_error("Motion replay missed "+str(needed))
            quit(1)
            return
    quit(0)
