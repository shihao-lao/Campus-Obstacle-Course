extends "title_menu.gd"

func run() -> void:
    rendered = DisplayServer.get_name()!="headless"
    if rendered:
        root.unfocusable = true
        root.position = Vector2i(-5100,-4200)
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("shots="): shots=arg.trim_prefix("shots=")
    if shots!="": DirAccess.make_dir_recursive_absolute(shots)
    app = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
    app.prefs.path = "user://three-test-%d.cfg"%OS.get_process_id()
    root.add_child(app)
    current_scene = app
    menu = app.menu
    var session = app.player.actions.court.league
    await frames(65)
    check(home(),"title")
    await photo("home")
    for attempt in 2:
        app.on_focus(true)
        if attempt==0: click(menu.home_box(10))
        else: key(KEY_V)
        await frames(88)
        app.on_focus(true)
        check(session.active and session.is_visible_in_tree() and session.camera.current,"visible direct entry")
        check(session.game.phase==session.game.Phase.READY and app.hud.visible,"ready")
        if attempt==0:
            if rendered: check(Input.mouse_mode==Input.MOUSE_MODE_VISIBLE,"lobby cursor")
            var base: Vector2 = session.Scoreboard.lobby_origin(app.hud)
            click(Rect2(base+Vector2(211,128),Vector2(16,30)))
            check(session.game.rules.target==7,"click fewer points")
            click(Rect2(base+Vector2(305,128),Vector2(16,30)))
            check(session.game.rules.target==11,"click more points")
            click(Rect2(base+Vector2(270,308),Vector2(15,15)))
            check(session.help,"help via mouse")
            click(Rect2(base,Vector2(12,12)))
            check(not session.help,"exit help by mouse")
            click(Rect2(base+Vector2(18,342),Vector2(214,48)))
        else: key(KEY_ENTER)
        await frames(60)
        check(session.game.phase==session.game.Phase.LIVE,"live")
        key(KEY_ESCAPE)
        await frames(10)
        check(app.player.camera.current and not session.active and app.player.model.visible,"return")
        check(app.player.actions.court.available,"court position")
        key(KEY_ESCAPE)
        click(app.hud.menu_box(app.hud.Action.HOME))
        key(KEY_RIGHT)
        key(KEY_ENTER)
        await frames(84)
        check(home(),"back to title")
    app.sound.stop_all()
    await frames(12)
    print("DIRECT ENTRY ",count," checks failed=",fails)
    quit(int(fails>0))
