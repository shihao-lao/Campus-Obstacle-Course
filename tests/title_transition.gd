extends "title_menu.gd"

# The window is off-screen, but a captured cursor still receives desktop
# mouse movement. Keep the view stationary only during the frame comparison.
class StaticView extends Node:
    func _input(event: InputEvent) -> void:
        if event is InputEventMouseMotion: get_viewport().set_input_as_handled()

# Sample the displayed viewport across a real press and release. Use the
# normal title sequence, not campus-qa (which skips the title altogether).
func brightness(frame: Image) -> float:
    var total := 0.
    for x in 32:
        for y in 18:
            var c := frame.get_pixel(int((x+.5)*frame.get_width()/32.),int((y+.5)*frame.get_height()/18.))
            total += c.get_luminance()
    return total/(32.*18.)

func move_pointer(box: Rect2) -> void:
    var e:=InputEventMouseMotion.new()
    e.position=box.get_center()
    e.global_position=e.position
    root.push_input(e,true)

func test_focus() -> void:
    move_pointer(menu.home_box(4))
    await frames(3)
    var row: float=menu.focus_motion.row
    check(menu.chosen==4 and row>0. and row<4.,"pointer selects immediately, marker follows")
    key(KEY_UP)
    check(menu.chosen==3 and menu.focus_motion.row==row,"keyboard retargets without jumping")
    for i in [5,0,2,1,4,3]:
        move_pointer(menu.home_box(i))
        await frames(2)
    key(KEY_ENTER)
    check(menu.screen==menu.Screen.SETTINGS,"confirm actual target during motion")
    key(KEY_DOWN)
    await frames(3)
    check(menu.focus_motion.row>0. and menu.focus_motion.row<1.,"settings blend")
    key(KEY_ESCAPE)
    move_pointer(menu.home_box(0))
    await frames(42)
    check(menu.chosen==0 and menu.focus_motion.row==0.,"focus settles")

func scene_difference(a: Image,b: Image) -> float:
    # Ignore HUD margins. A late switch away from the origin camera can
    # produce a large visual cut even when the two frames are equally bright.
    var error:=0.
    for x in range(3,29):
        for y in range(3,15):
            var u:=int((x+.5)*a.get_width()/32.)
            var v:=int((y+.5)*a.get_height()/18.)
            error+=absf(a.get_pixel(u,v).get_luminance()-b.get_pixel(u,v).get_luminance())
    return error/(26.*12.)

func run() -> void:
    if DisplayServer.get_name()=="headless":
        quit(2)
        return
    root.unfocusable=true
    root.position=Vector2i(-5100,-4200)
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("shots="): shots=arg.trim_prefix("shots=")
    if shots!="": DirAccess.make_dir_recursive_absolute(shots)
    app=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
    app.prefs.path="user://transition-test-%d.cfg"%OS.get_process_id()
    root.add_child(app)
    current_scene=app
    menu=app.menu
    await frames(60)
    app.on_focus(true)
    check(home(),"title ready")
    await test_focus()
    await RenderingServer.frame_post_draw
    var first:=brightness(root.get_texture().get_image())
    click(menu.home_box(0))
    check(app.switching,"start accepted")
    var static_view := StaticView.new()
    root.add_child(static_view)
    var low:=first
    var last:=first
    var jump:=0.
    var revealed: Image
    var final_frame: Image
    var heading: float = app.player.yaw
    var pitch: float = app.player.pitch
    for i in 82:
        await RenderingServer.frame_post_draw
        var frame:=root.get_texture().get_image()
        var light:=brightness(frame)
        low=minf(low,light)
        jump=maxf(jump,absf(light-last))
        last=light
        if app.switching and app.player.camera.current and app.curtain.modulate.a<.1:
            revealed=frame
        final_frame=frame
        if shots!="" and i in [0,12,23,31,45,69,81]:
            frame.save_png(shots+"/frame-%02d.png"%i)
    static_view.free()
    check(is_equal_approx(app.player.yaw,heading) and is_equal_approx(app.player.pitch,pitch),"stable heading without look input")
    print("LIGHT start=%.3f min=%.3f end=%.3f max_step=%.3f"%[first,low,last,jump])
    check(low>minf(first,last)*.82,"no dark flash")
    check(jump<.07,"no abrupt change")
    if revealed:
        var error:=scene_difference(revealed,final_frame)
        print("SCENE mean difference after unlock ",error)
        check(error<.055,"no late camera cut")
    else:
        check(false,"captured handoff")
    check(not app.switching and app.player.camera.current and not app.player.frozen,"walk ready")
    check(app.hud.visible and not app.curtain.visible,"single walk HUD")
    check(app.curtain.texture==null,"snapshot released")
    key(KEY_ESCAPE)
    move_pointer(app.hud.menu_box(3))
    await frames(3)
    check(app.hud.hover==3 and app.hud.pause_focus.row>0. and app.hud.pause_focus.row<3.,"pause blend")
    key(KEY_ESCAPE)
    check(not app.player.frozen,"resume")
    print("TRANSITION ",count," failed=",fails)
    app.sound.stop_all()
    await frames(22)
    quit(int(fails>0))
