extends "ride_contacts.gd"

# A repeatable 60 Hz capture of the real scene. No test geometry is visible,
# no debug camera or recording flag is available from gameplay.
const SHOP := Vector3(406.7628,.134,-289.6411)
const NORMAL := Vector3(.548762,0.,.835978)
var camera := Camera3D.new()
var overlay := Control.new()
var chapter := ""
var count := 0
var capture_on := false
var fixed_point := Vector3.ZERO
var camera_offset := Vector3.ZERO
var follow_weight := 0.
var focus := Vector3.ZERO

func run():
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("shots="): shots = arg.trim_prefix("shots=")
    if not "campus-qa" in OS.get_cmdline_user_args() or shots.is_empty() or DisplayServer.get_name()=="headless":
        quit(2)
        return
    root.unfocusable = true
    root.position = Vector2i(-5100,-4200)
    DirAccess.make_dir_recursive_absolute(shots)
    await boot()
    game.add_child(camera)
    camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    camera.fov = 42.
    game.hud.hide()
    game.hud.get_parent().add_child(overlay)
    overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
    overlay.draw.connect(caption)
    physics_frame.connect(track)
    RenderingServer.frame_post_draw.connect(capture)
    await shop()
    await pedestrian()
    await cycle()
    await rider()
    print("CONTACT PREVIEW ",count," frames, failed=",failures)
    quit(int(failures>0))

func start(title: String, point: Vector3, offset: Vector3, follow: float) -> void:
    chapter = title
    fixed_point = point
    follow_weight = follow
    camera_offset = offset
    focus = fixed_point.lerp(player.position+Vector3.UP*.85,follow_weight)
    capture_on = true
    track()
    camera.make_current()
    camera.reset_physics_interpolation()
    overlay.queue_redraw()
    print(count," ",chapter)

func stop() -> void:
    capture_on = false
    player.camera.make_current()
    print("  ",count," ",player.contacts.last_hit," ",rides.last_hit)

func track() -> void:
    if not capture_on: return
    var anchor: Vector3 = player.position+Vector3.UP*.85
    if rides.current:
        anchor.y += .1
        if rides.phase>=rides.Phase.SEPARATE:
            anchor.y -= .48*smoothstep(.12,.74,rides.fall_age)*(1.-smoothstep(.0,.83,rides.age) if rides.phase==rides.Phase.RISE else 1.)
    focus = focus.lerp(fixed_point.lerp(anchor,follow_weight),.21)
    camera.global_position = focus+camera_offset
    camera.look_at(focus)

func caption() -> void:
    overlay.draw_rect(Rect2(35,35,293,70),Color("0c302aeb"))
    overlay.draw_rect(Rect2(35,35,4,70),Color("90e5bf"))
    overlay.draw_string(game.hud.bold,Vector2(55,59),"湖北大学     /     校园漫游",HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color("93e7c3"))
    overlay.draw_string(game.hud.bold,Vector2(55,91),chapter,HORIZONTAL_ALIGNMENT_LEFT,-1,23,Color.WHITE)

func capture() -> void:
    if not capture_on: return
    var image := root.get_texture().get_image()
    check(image.save_jpg(shots+"/%05d.jpg"%count,.965)==OK,"save frame")
    count += 1

func shop() -> void:
    var axis := Basis(Vector3.UP,atan2(NORMAL.x,NORMAL.z))
    var surface := SHOP+axis.x*1.50
    await approach(surface+NORMAL*3.6,atan2(NORMAL.x,NORMAL.z))
    start("01    冲刺撑墙",surface+NORMAL*.81+Vector3.UP*.87,-axis.x*3.15+NORMAL*1.42+Vector3.UP*.24,.67)
    await frames(12)
    key(KEY_SHIFT,true)
    key(KEY_W,true)
    await frames(49)
    key(KEY_SHIFT,false)
    key(KEY_W,false)
    await frames(42)
    check(player.contacts.last_hit==&"wall","shop front")
    stop()

func pedestrian() -> void:
    var q = people.crowd[0]
    var home: Vector3 = q.actor.position
    var site := lane+Vector3.RIGHT*4.65
    q.actor.position=site
    q.yaw=PI*.5
    await approach(lane,-PI*.5)
    start("02    行人提前让路",site+Vector3.UP*.9,Vector3(2.86,.74,4.65),.36)
    await frames(12)
    key(KEY_SHIFT,true)
    key(KEY_W,true)
    await frames(59)
    key(KEY_SHIFT,false)
    key(KEY_W,false)
    await frames(55)
    stop()
    await frames(60)
    q.actor.position=home
    q.yaw=q.data.yaw

func cycle() -> void:
    bike=rides.fleet.filter(func(x):return x.extra and x.electric)[0]
    var target=rides.fleet.filter(func(x):return x.extra and not x.electric)[0]
    await restart()
    var at := lane+Vector3.RIGHT*5.6
    place(target,at,0.)
    start("03    碰车与失衡",at+Vector3(-.71,.92,0.),Vector3(-1.2,.52,4.2),.71)
    rides.speed=7.1
    await frames(113)
    check(rides.last_hit=="stagger" and absf(target.roll)>.8,"knock over bicycle")
    stop()
    place(target,target.initial,target.initial_yaw)

func rider() -> void:
    var q = people.crowd[0]
    await restart()
    var at := lane+Vector3.RIGHT*8.9
    q.actor.position = at
    q.yaw = PI*.5
    var hits: int = rides.impacts
    start("04    骑行避让",at+Vector3.UP*.9,Vector3(3.35,1.46,4.94),.50)
    rides.speed = 11.
    await frames(84)
    check(rides.impacts==hits,"avoided bike")
    stop()
    await frames(115)
    await restart()
    q.actor.position = lane+Vector3.RIGHT*3.8
    q.yaw = PI*.5
    start("05    失去平衡与起身",lane+Vector3(3.12,.71,.0),Vector3(-3.7,1.32,3.05),.31)
    await frames(12)
    rides.speed = 13.5
    await frames(196)
    check(rides.last_hit=="crash" and not rides.current and not q.actor.has_meta("yielding"),"recover")
    stop()
