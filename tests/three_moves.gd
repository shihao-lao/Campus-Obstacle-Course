extends "sports_interactions.gd"

# Controlled starts for repeatable movement and contact measurements. All
# frames after the setup use the real controls, pose layer and ball physics.
var view
var sim
var detail := Camera3D.new()
var max_hand := 0.
var max_foot := 0.
var peak_travel := 0.
const SETUPS := [
    ["inside",Vector2(1.3,11.25),0],
    ["layup",Vector2(-1.05,8.44),KEY_W],
    ["layup",Vector2(1.05,8.44),KEY_W],
    ["mid",Vector2(-2.,8.1),0],
    ["pullup",Vector2(-3.,7.8),KEY_D],
    ["three",Vector2(.2,4.68),0]
]

func start_case(row,ordinal: int) -> void:
    if sim.training: sim.reset()
    else: sim.begin()
    sim.rng.seed = 185+ordinal
    sim.phase = sim.Phase.LIVE
    var p = sim.roster[0]
    p.pos = row[1]
    p.face = (sim.RIM-p.pos).normalized()
    sim.claim(0,"check")
    if not sim.training: sim.roster[3].pos = Vector2(-5.65,2.6)
    sim.ball.position = sim.world(p.pos+p.face*.28,1.)
    for q in sim.roster:
        var actor = view.actors[q.id]
        actor.motion.reset()
        actor.position = sim.world(q.pos)
        actor.rotation.y = atan2(q.face.x,-q.face.y)
        actor.reset_physics_interpolation()
    view.camera_center = p.pos
    view.follow(1.)
    view.camera.reset_physics_interpolation()
    sim.event_left = 0.
    await frames(8)
    start_camera(ordinal)
    if row[2]!=0: key(row[2],true)
    await frames(19)
    if row[2]!=0: key(row[2],false)
    key(KEY_SPACE,true)
    check(str(p.shot.kind)==row[0],"class "+row[0]+" got "+str(p.shot.kind))
    if row[0]=="layup": check(signf(p.pos.x)==p.hand,"finishing hand")
    var height := 0.
    var frame_release := -1
    var plant: Vector2 = p.pos
    var carry := 0.
    var knee_lead := 0.
    var last: Vector3 = sim.ball.position
    var palm_gap := 0.
    var sole := 0.
    var max_step := 0.
    var prev_hip: float = view.actors[0].motion.hip_position.y
    for i in 88:
        if i==roundi(p.shot.ideal*60.): key(KEY_SPACE,false)
        await physics_frame
        if p.height>height: height = p.height
        if frame_release<0 and sim.ball.owner_id!=0:
            frame_release = i
        var layer = view.actors[0].motion
        if row[0]=="layup":
            if p.height==0. and frame_release<0: plant = p.pos
            if p.height>.01:
                carry = maxf(carry,p.pos.distance_to(plant))
                var right: float = layer.rig.get_bone_global_pose(layer.feet.legs[1].shin).origin.y
                var left: float = layer.rig.get_bone_global_pose(layer.feet.legs[0].shin).origin.y
                knee_lead = maxf(knee_lead,(right-left)*p.hand)
        var hip: float = layer.hip_position.y
        max_step = maxf(max_step,absf(hip-prev_hip))
        prev_hip = hip
        if sim.ball.owner_id==0 and p.move==&"shoot":
            peak_travel = maxf(peak_travel,sim.ball.position.distance_to(last))
            if p.age>=p.shot.ideal-.086:
                var nearest := INF
                for arm in view.arms[0]:
                    var palm: Vector3 = arm.rig.global_transform*(arm.rig.get_bone_global_pose(arm.wrist)*Vector3(.016,-.087,-.017))
                    nearest = minf(nearest,palm.distance_to(sim.ball.global_position))
                palm_gap = maxf(palm_gap,nearest)
        last = sim.ball.position
        var foot: float = minf(layer.sole_bottom(layer.soles[0]),layer.sole_bottom(layer.soles[1]))
        sole = minf(sole,foot*view.actors[0].scale.y+p.height)
        if shots!="":
            if i==roundi(p.shot.ideal*60.)-3: await photo("timing-%d"%ordinal)
            if i in [4,roundi(p.shot.load*60.)-3,roundi(p.shot.ideal*60.)-1,roundi(p.shot.ideal*60.)+5,roundi((p.shot.load+p.shot.air)*60.)+4]:
                await close_frame("%d-%02d"%[ordinal,i])
    stop_camera()
    check(frame_release>=0 and absi(frame_release-roundi(p.shot.ideal*60.))<=2,"button timing")
    check(height>.09 and p.height==0.,"flight and landing")
    max_hand = maxf(max_hand,palm_gap)
    max_foot = minf(max_foot,sole)
    print(row[0]," hand %.3f, sole %.3f, max hip step %.3f, apex %.3f, release frame %d"%[palm_gap,sole,max_step,height,frame_release])
    if row[0]=="layup":
        print("Layup carry %.3f m, same-side knee lead %.3f"%[carry,knee_lead])
        check(carry>.6 and carry<1.82,"preserve momentum in the air")
        check(knee_lead>.18,"drive the shooting-side knee")
    check(palm_gap>.055 and palm_gap<.18,"palm at release")
    check(max_step<.061,"pelvis continuity")
    check(sole>-.003,"shoe contact")
    check(peak_travel<.195,"no dribble snap")

# Recording hooks used by three_reel.gd. The contact test stays headless.
func start_camera(_ordinal: int) -> void:
    pass

func stop_camera() -> void:
    pass

func close_frame(tag: String) -> void:
    var actor = view.actors[0]
    var center: Vector3 = actor.global_position+Vector3.UP*1.02
    detail.global_position = center+actor.global_basis.orthonormalized()*Vector3(1.92,0.,-2.06)
    detail.look_at(center)
    detail.make_current()
    game.hud.hide()
    await photo("contact-"+tag)
    view.camera.make_current()
    game.hud.show()

func run() -> void:
    var args := OS.get_cmdline_user_args()
    if not "campus-qa" in args:
        quit(2)
        return
    root.unfocusable = true
    root.position = Vector2i(-5100,-4200)
    for arg in args:
        if arg.begins_with("shots="):
            shots = arg.trim_prefix("shots=")
            DirAccess.make_dir_recursive_absolute(shots)
    game = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
    root.add_child(game)
    current_scene = game
    game.add_child(detail)
    detail.fov = 45.
    player = game.player
    sports = player.actions.sports
    view = player.actions.court.league
    sim = view.game
    await frames(25)
    await arrive(2)
    var practice := "practice" in args
    tap(KEY_B if practice else KEY_V)
    await frames(10)
    check(view.active and sim.training==practice,"correct court mode")
    for n in SETUPS.size(): await start_case(SETUPS[n],n)
    print("MOVES ",checks," checks failed=",failures," worst contact ",max_hand," sole ",max_foot," max held step ",peak_travel)
    quit(int(failures>0))
