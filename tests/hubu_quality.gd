extends SceneTree

# Exercise the live pause menu using the renderer and real button events.
# godot --resolution 1920x1080 -s tests/hubu_quality.gd -- campus-qa
func _initialize() -> void:
    call_deferred("run")


func run() -> void:
    if DisplayServer.get_name()=="headless" or not "campus-qa" in OS.get_cmdline_user_args():
        quit(2)
        return
    root.unfocusable=true
    root.position=Vector2i(-5100,-4200)
    var app = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
    root.add_child(app)
    current_scene=app
    for i in 40: await RenderingServer.frame_post_draw
    app.show_page(app.Page.PAUSE)
    var at: Vector2 = app.hud.menu_box(app.hud.Action.QUALITY).get_center()
    var forward := RenderingServer.get_current_rendering_method()=="forward_plus"
    for i in 12:
        var expected := (i+2)%3
        for pressed in [true,false]:
            var input := InputEventMouseButton.new()
            input.button_index=MOUSE_BUTTON_LEFT
            input.position=at
            input.global_position=at
            input.pressed=pressed
            root.push_input(input,true)
        var delay := 60 if i<6 else 4
        for j in delay: await RenderingServer.frame_post_draw
        var valid: bool = app.page==app.Page.PAUSE and app.hud.quality==expected
        var splits:=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if expected==0 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
        valid = valid and app.sun.directional_shadow_mode==splits
        valid = valid and is_equal_approx(app.sun.directional_shadow_max_distance,[40.,69.,155.][expected])
        if forward:
            valid = valid and app.env.sdfgi_enabled==(expected==2) and app.env.ssr_enabled==(expected==2)
            valid = valid and app.env.ssao_enabled==(expected!=0) and app.env.ssil_enabled==(expected!=0)
        if not valid:
            push_error("Quality button did not apply setting %s on pass %s"%[expected,i+1])
            quit(1)
            return
        print("Render switch ",i+1," level=",expected," frames=",delay)
    app.show_page(app.Page.WALK)
    for j in 30: await RenderingServer.frame_post_draw
    if app.player.frozen or app.hud.quality!=1:
        push_error("Cannot resume walk after quality switches")
        quit(1)
        return
    print("HUBU QUALITY 12 switches and resume passed")
    quit()
