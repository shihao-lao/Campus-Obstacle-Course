extends SceneTree

# Two short rendered demonstrations in the launch scene. Establish each
# location with the player camera. The cutaway camera reveals wrist contact.
var game
var actor
var actions
var detail:=Camera3D.new()
var folder:=""
var output_frame:=0
var all_frames:=false
var failed:=false
const PICKS:=[2,38,87,124,149,168,181,204,240,278,319,345,393,411,423,440,464,480,510,535,561,588]

func _initialize() -> void:
    call_deferred("run")

func key(code: Key, pressed: bool) -> void:
    var event:=InputEventKey.new()
    event.physical_keycode=code
    event.keycode=code
    event.pressed=pressed
    Input.parse_input_event(event)
    Input.flush_buffered_events()

func frame() -> void:
    await RenderingServer.frame_post_draw
    if all_frames or output_frame in PICKS:
        var image:=root.get_texture().get_image()
        if image.save_jpg(folder+"/%04d.jpg"%output_frame,.973)!=OK:
            failed=true
    output_frame+=1

func shot(door:bool) -> void:
    var object:Node3D=actions.doors[0] if door else actions.cups[0]
    var location:=object.global_position
    var normal:=object.global_basis.z
    var lateral:=Vector3.UP.cross(normal)
    var approach:=normal if door else (normal*.076+lateral).normalized()
    var start:=location+normal*3.84 if door else location+normal*1.02+lateral*3.72
    start.y=4.69 if door else .26
    actor.relocate(start,atan2(approach.x,approach.z),-.125 if door else -.17)
    actor.camera.current=true
    game.hud.help_time=0.
    game.hud.toast_time=0.
    for i in 36: await RenderingServer.frame_post_draw
    print("Start ",output_frame," at ",actor.position)
    var walking:=true
    var performed:=false
    var prompt:=false
    var total:=330 if door else 270
    for i in total:
        if i==9:key(KEY_W,true)
        if walking and (actor.position-location).dot(approach)<(1.36 if door else 1.11):
            key(KEY_W,false)
            walking=false
        if i==96:
            prompt=actions.focus==object and actions.prompt!=""
            print("Prompt ",output_frame," ",actions.prompt," standing ",actor.position)
        if i==108:
            detail.current=true
        if i>=108 and i<total:
            var focus:=location+normal*(.28 if door else .49)
            focus.y+=1.19 if door else .118
            var t:=smoothstep(108.,total,i)
            var offset:=3.08-t*.70 if door else 2.80-t*.20
            var behind:=2.11+t*.8 if door else .34+t*.32
            if door:
                focus-=normal*.75*smoothstep(226.,300.,i)
            detail.fov=43. if door else 42.
            detail.global_position=focus-lateral*offset+normal*behind+Vector3.UP*.56
            detail.look_at(focus)
        if i==123:
            key(KEY_E,true)
            key(KEY_E,false)
        if actions.step==2 and not performed and actor.model.motion.state==(&"reach" if door else &"collect"):
            print("Action ",output_frame," ",actor.model.motion.state)
            performed=true
        if door:
            if i==236:key(KEY_W,true)
            if i==280:key(KEY_W,false)
        await frame()
    var done:=false
    if door:
        done=object.closed<.01 and object.to_local(actor.position).z<-.7
    else:
        done=actions.picked==1 and not object.visible
    print("Finish ",output_frame," at ",actor.position," action=",performed," completed=",done)
    failed=failed or not done or not prompt or not performed or actions.step!=0
    key(KEY_W,false)

func run() -> void:
    var args:=OS.get_cmdline_user_args()
    for arg in args:
        if arg.begins_with("shots="):folder=arg.trim_prefix("shots=")
    if folder=="" or not "campus-qa" in args or DisplayServer.get_name()=="headless":
        quit(2)
        return
    all_frames="full" in args
    DirAccess.make_dir_recursive_absolute(folder)
    root.unfocusable=true
    root.position=Vector2i(-5100,-4200)
    game=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
    root.add_child(game)
    current_scene=game
    actor=game.player
    actions=actor.actions
    game.add_child(detail)
    detail.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
    await shot(false)
    await shot(true)
    print("HUBU INTERACTION REPLAY ",output_frame," frames failed=",failed)
    quit(int(failed))
