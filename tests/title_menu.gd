extends SceneTree

# Exercise the default startup (without campus-qa), including input and session reset.
var app
var menu
var count:=0
var fails:=0
var shots:=""
var config:=""
var rendered:=false
var verify_saved:=false
var sizes:=false

func _initialize() -> void:
    call_deferred("run")

func check(ok: bool, what: String) -> void:
    count+=1
    if not ok:
        printerr("FAIL ",what)
        fails+=1

func frames(n: int) -> void:
    for i in n: await process_frame

func key(code: Key) -> void:
    for down in [true,false]:
        var event:=InputEventKey.new()
        event.physical_keycode=code
        event.keycode=code
        event.pressed=down
        root.push_input(event,true)

func click(box: Rect2, button:=MOUSE_BUTTON_LEFT) -> void:
    for down in [true,false]:
        var e:=InputEventMouseButton.new()
        e.button_index=button
        e.position=box.get_center()
        e.global_position=e.position
        e.pressed=down
        root.push_input(e,true)

func photo(id: String) -> void:
    if shots=="" or not rendered: return
    await frames(26)
    await RenderingServer.frame_post_draw
    var image:=root.get_texture().get_image()
    check(image.save_png(shots+"/"+id+".png")==OK,"write "+id)
    print(id," ",image.get_size())

func home() -> bool:
    return app.page==app.Page.HOME and menu.visible and menu.screen==menu.Screen.TITLE and app.camera.current and app.player.frozen and not app.hud.visible

func test_background_audio() -> void:
    var sound=app.sound
    check(not sound.wind.playing and is_zero_approx(sound.wind.volume_linear),"ambience off by default")
    click(menu.home_box(7))
    check(menu.screen==menu.Screen.SETTINGS,"shortcut")
    click(menu.options.box(8))
    click(menu.options.box(11))
    key(KEY_ESCAPE)
    check(is_equal_approx(sound.wind.volume_linear,.20),"optional ambience")
    if rendered: check(sound.wind.playing,"ambience starts")
    click(menu.home_box(6))
    check(app.prefs.values.enabled==0 and not sound.music.playing and not sound.wind.playing,"music switch stops both loops")
    check(is_zero_approx(sound.wind.volume_linear) and is_equal_approx(sound.effects.volume_linear,.48),"mute preserves effects")
    var saved=app.Preferences.new()
    saved.path=config
    saved.read()
    check(saved.values.enabled==0 and saved.values.ambient==25,"save mute without losing ambience level")
    click(menu.home_box(6))
    check(is_equal_approx(sound.wind.volume_linear,.20),"unmute restores ambience level")
    if rendered: check(sound.music.playing and sound.wind.playing,"unmute restarts both loops")
    click(menu.home_box(7))
    var slider: Rect2=menu.options.box(6)
    click(Rect2(slider.position,Vector2(10,10)))
    click(menu.options.box(11))
    check(app.prefs.values.music==0 and is_zero_approx(sound.wind.volume_linear) and not sound.wind.playing,"zero music stops ambience")
    click(menu.options.box(12))
    click(menu.options.box(11))
    key(KEY_ESCAPE)
    check(not sound.wind.playing and is_zero_approx(sound.wind.volume_linear),"reset stops ambience")

func test_settings() -> void:
    click(menu.home_box(3))
    check(menu.screen==menu.Screen.SETTINGS,"settings")
    await photo("settings")
    key(KEY_LEFT)
    click(menu.options.box(10))
    click(menu.options.box(9))
    key(KEY_RIGHT)
    click(menu.options.box(7))
    click(menu.options.box(11))
    check(app.hud.quality==0 and app.player.invert_y,"quality and inversion")
    check(app.prefs.values.fx==25 and app.prefs.values.sensitivity==65,"slider and keyboard")
    check(is_equal_approx(app.player.look_sensitivity,.00143),"live mouse sensitivity")
    check(is_equal_approx(app.sound.effects.volume_linear,.20),"live effect volume")
    var other=app.Preferences.new()
    other.path=config
    other.read()
    check(other.values==app.prefs.values and other.saved,"disk settings")
    click(menu.options.box(12))
    check(menu.options.draft==other.DEFAULT,"reset defaults")
    click(menu.options.box(13))
    check(home() and app.player.invert_y,"return discards unapplied edits")

func test_size() -> void:
    for pixels in app.prefs.SIZES:
        root.size=pixels
        await frames(12)
        var design:=Vector2(1280,720)
        check(menu.size.is_equal_approx(design),"logical canvas at "+str(pixels))
        check(menu.get_rect().encloses(menu.home_box(9)),"controls visible at "+str(pixels))
        print("Window ",root.size," design ",menu.size)
        if rendered:
            await RenderingServer.frame_post_draw
            check(root.get_texture().get_image().get_size()==pixels,"rendered size "+str(pixels))
    root.size=Vector2i(1280,720)
    if rendered:
        key(KEY_F11)
        await frames(15)
        check(root.mode==Window.MODE_FULLSCREEN and home(),"F11 enter")
        key(KEY_F11)
        await frames(15)
        check(root.mode==Window.MODE_WINDOWED and home(),"F11 return")
        root.position=Vector2i(-5100,-4200)

func round_trip(n: int) -> void:
    if n==4: click(menu.home_box(6))
    if n==0:
        click(menu.home_box(1))
        key(KEY_4)
        check(app.guide.selected==3 and app.player.frozen,"choose library")
        await photo("tour")
        click(app.guide.travel_button())
    elif n==1:
        key(KEY_ENTER)
    else: click(menu.home_box(0))
    check(app.switching and app.player.frozen,"transition locked")
    key(KEY_M)
    key(KEY_ESCAPE)
    click(menu.home_box(2))
    await frames(78)
    check(app.page==app.Page.WALK and app.player.camera.current and not app.camera.current and app.hud.visible,"walk camera")
    check(not app.sound.music.playing and not app.sound.wind.playing,"no background loops during walk")
    if not rendered: check(not app.player.frozen,"release movement")
    var destination: int=3 if n==0 else app.Atlas.START
    check(app.hud.point().distance_to(app.Atlas.stop_point(destination))<.15,"correct landing")
    key(KEY_M)
    key(KEY_ESCAPE)
    check(app.page==app.Page.WALK,"walk map returns to game")
    var acts=app.player.actions
    acts.cups[0].hide()
    acts.cups[0].position+=Vector3.UP
    acts.picked=1
    acts.doors[1].closed=1.
    acts.doors[1].goal=1.
    app.hud.target=Vector2(20,20)
    key(KEY_ESCAPE)
    check(app.page==app.Page.PAUSE,"pause")
    if n==0:
        await photo("pause")
        click(app.hud.menu_box(app.hud.Action.SETTINGS))
        check(menu.visible and menu.screen==menu.Screen.SETTINGS,"settings from pause")
        key(KEY_ESCAPE)
        check(app.hud.visible and app.hud.paused,"settings returns to pause")
        click(app.hud.menu_box(app.hud.Action.HOME))
        key(KEY_ENTER)
        check(app.page==app.Page.PAUSE and not menu.visible,"cancel return")
    click(app.hud.menu_box(app.hud.Action.HOME))
    check(menu.screen==menu.Screen.LEAVE and menu.chosen==0,"return confirmation")
    key(KEY_RIGHT)
    key(KEY_ENTER)
    await frames(80)
    check(home() and not app.switching,"returned to title")
    if n==4:
        check(not app.sound.music.playing and not app.sound.wind.playing,"return to title stays muted")
        click(menu.home_box(6))
    check(acts.picked==0 and acts.cups[0].visible and acts.cups[0].transform==acts.origins[0],"restore cups")
    check(acts.doors[1].closed==0. and not app.hud.target.is_finite(),"restore doors and markers")
    check(app.hud.help_time==9. and app.player.position==app.player.home,"restore spawn and hint")
    print("Round trip ",n+1," failures=",fails)

func run() -> void:
    rendered=DisplayServer.get_name()!="headless"
    if rendered:
        root.unfocusable=true
        root.position=Vector2i(-5100,-4200)
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("shots="): shots=arg.trim_prefix("shots=")
        if arg.begins_with("config="): config=arg.trim_prefix("config=")
        if arg=="verify": verify_saved=true
        if arg=="sizes": sizes=true
    if shots!="": DirAccess.make_dir_recursive_absolute(shots)
    if config=="": config="user://title-test-%d.cfg"%OS.get_process_id()
    app=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
    app.prefs.path=config
    root.add_child(app)
    current_scene=app
    menu=app.menu
    await frames(50)
    check(home() and not app.qa,"standard boot")
    if rendered:
        check(Input.mouse_mode==Input.MOUSE_MODE_VISIBLE and app.sound.music.playing,"cursor and title music")
    if verify_saved:
        check(app.hud.quality==0 and app.player.invert_y and app.prefs.values.fx==25,"relaunch with changes")
    else:
        await photo("home")
        for code in [KEY_M,KEY_R,KEY_H,KEY_F3,KEY_SPACE,KEY_E,KEY_G,KEY_T,KEY_Z]: key(code)
        app.on_focus(false)
        app.on_focus(true)
        check(home() and app.hud.help_time==9. and not app.hud.minimal and not app.hud.show_fps,"blocked shortcuts and focus")
        check(not app.player.actions.requested and not app.player.jump_queued,"blocked player")
        if rendered: app.on_focus(root.has_focus())
        key(KEY_S)
        key(KEY_ENTER)
        check(app.page==app.Page.TOUR,"keyboard tour")
        click(app.guide.tool(0))
        check(app.guide.zoom>1.,"tour zoom")
        key(KEY_ESCAPE)
        check(home(),"tour escape")
        click(menu.home_box(1))
        click(app.guide.close_button())
        check(home(),"tour close button")
        click(menu.home_box(2))
        check(menu.screen==menu.Screen.CONTROLS,"controls")
        await photo("controls")
        click(menu.BACK)
        click(menu.home_box(4))
        check(menu.screen==menu.Screen.ABOUT,"about")
        await photo("about")
        key(KEY_ESCAPE)
        click(menu.home_box(5))
        check(menu.screen==menu.Screen.QUIT and menu.chosen==0,"quit defaults to cancel")
        key(KEY_ENTER)
        check(home(),"cancel exit")
        test_background_audio()
        click(menu.home_box(9))
        await frames(73)
        check(app.camera.index==1,"next camera")
        await photo("library")
        key(KEY_LEFT)
        await frames(73)
        check(app.camera.index==0,"previous camera")
        app.camera.elapsed=15.95
        await frames(7)
        check(app.camera.index==1,"automatic camera")
        if sizes: await test_size()
        await test_settings()
        for n in 5: await round_trip(n)
    key(KEY_ESCAPE)
    check(menu.screen==menu.Screen.QUIT and menu.chosen==0,"escape confirmation")
    print("HUBU TITLE checks: ",count," failed: ",fails)
    if fails:
        app.sound.stop_all()
        await frames(32)
        quit(1)
        return
    click(menu.confirm_box(1))
    await frames(100)
    printerr("FAIL exit confirmation")
    quit(1)
