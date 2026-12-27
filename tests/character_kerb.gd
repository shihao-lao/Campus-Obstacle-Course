extends SceneTree

# The two successive edges on the street in front of the first coffee cup used
# to stop a slow character. Test 3 approach angles and 3 frame offsets per pace.
const DT:=1./60.
var actor
var cup:Node3D
var direct:Vector3
var failures:=0
var count:=0

func _initialize() -> void:
    call_deferred("run")

func traverse(speed:float, heading:float, phase:float) -> void:
    var axis:=direct.rotated(Vector3.UP,heading)
    var start:=cup.global_position+direct*2.38+axis*(1.50+speed*phase*DT)-Vector3.UP*.80
    actor.relocate(start,atan2(axis.x,axis.z),-.14)
    actor.strolling=speed in [.82,1.32]
    actor.precision=speed in [.82,1.72,6.2]
    for i in 30:actor.travel(Vector2.ZERO,false,false,DT)
    actor.set_crouch(speed==1.05)
    var max_rise:=0.
    var stalled:=0
    var frames:=0
    var peak_speed:=0.
    for i in int(5./speed*60.)+20:
        var old:Vector3=actor.position
        actor.travel(Vector2.UP,speed>=6.2,false,DT)
        peak_speed=maxf(peak_speed,actor.speed)
        max_rise=maxf(max_rise,actor.position.y-old.y)
        if actor.position.distance_to(old)<.0001: stalled+=1
        frames+=1
        if direct.dot(actor.position-cup.global_position)<1.20: break
        if stalled>20: break
    var arrived:=direct.dot(actor.position-cup.global_position)<1.20
    var ok:bool=arrived and actor.position.y>.1 and max_rise<.17 and absf(peak_speed-speed)<.05
    count+=1
    if not ok: failures+=1
    print("%s%.2f rad %.2f m/s phase=%.2f ticks=%d stopped=%d peak_rise=%.3fm final=%.3fm"%[
        "" if ok else "FAIL ",heading,speed,phase,frames,stalled,max_rise,actor.position.y])

func run() -> void:
    if not "campus-qa" in OS.get_cmdline_user_args():
        quit(2)
        return
    var stage=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
    root.add_child(stage)
    actor=stage.player
    cup=actor.actions.cups[0]
    direct=cup.global_basis.z
    actor.frozen=true
    await physics_frame
    for heading in [0.,-.30,.30]:
        for speed in [.82,1.05,1.32,1.72,4.1,6.2,8.4]:
            for phase in [0.,.333,.667]:
                traverse(speed,heading,phase)
                await physics_frame
    print("HUBU KERB checks: %d failed: %d"%[count,failures])
    quit(int(failures>0))
