extends SceneTree

# Isolate the actual Explorer in a flat physics scene. Observe both ankles
# at 60 Hz. A planted tread should move very little in world space. Sampling
# the same tread points across frames avoids treating heel roll as sliding.
var actor
var motion
var table: FileAccess
var failed := false
const STEP := 1./60.
const TREAD := [Vector3(0,-.08,.054),Vector3(0,-.086,-.029),Vector3(0,-.09,-.116),Vector3(0,-.079,-.19)]

func _initialize() -> void:
    call_deferred("run")

func sample(speed: float, low:=false, vector:=Vector2.UP) -> void:
    actor.relocate(Vector3.ZERO,0.,-.1)
    motion.direction=vector
    var last := PackedVector3Array()
    var slips: Array[float] = []
    var planted: Array[float] = []
    var clearance := 0.
    var minimum := 1.
    var hip_step := 0.
    var old_hip := 0.
    var contacts := 0
    for j in 214:
        actor.position+=Vector3(vector.x,0.,vector.y)*speed*STEP
        actor.model.pose(speed,0.,STEP,true,0.,low,0.)
        var checking := j>=34
        var current := PackedVector3Array()
        var frame_min := 100.
        var motion_at_min := 0.
        var prev_height := INF
        for side in 2:
            var idx: int = motion.soles[side]
            var pose: Transform3D=motion.rig.global_transform*motion.rig.get_bone_global_pose(idx)
            var toe: int = motion.rig.find_bone("LeftToes" if side==0 else "RightToes")
            var joint: Transform3D = motion.rig.global_transform*motion.rig.get_bone_global_pose(toe)
            var ref: Transform3D = motion.rig.get_bone_rest(toe).affine_inverse()
            var floor_y := 100.
            for k in 4:
                var mark: Vector3=TREAD[k]
                var point: Vector3 = pose*mark
                if k>=2: point=point.lerp(joint*(ref*mark),.48 if k==2 else 1.)
                var index:=current.size()
                current.append(point)
                if checking and point.y<frame_min:
                    frame_min=point.y
                    prev_height=last[index].y
                    var drift:=point-last[index]
                    motion_at_min=Vector2(drift.x,drift.z).length()
                floor_y=minf(floor_y,point.y)
            if checking and table:
                table.store_csv_line([str(speed), str(vector.x),str(vector.y),str(j),str(side),str(motion.phase),str(pose.origin.x),str(pose.origin.y),str(pose.origin.z),str(floor_y),str(motion.hip_position.y),str(pose.basis.get_euler().x)])
        if checking:
            minimum=minf(minimum,frame_min)
            clearance=maxf(clearance,frame_min)
            hip_step=maxf(hip_step,absf(old_hip-motion.hip_position.y))
            if frame_min<.025:
                contacts+=1
                slips.append(motion_at_min)
            if frame_min<.007 and prev_height<.007: planted.append(motion_at_min)
        old_hip=motion.hip_position.y
        last=current
    slips.sort()
    var mean := 0.
    for dist in slips: mean+=dist
    mean/=maxi(contacts,1)
    var p90 := slips[int(contacts*.9)] if contacts>0 else 1.
    planted.sort()
    var holding := 0.
    for distance in planted: holding+=distance
    holding/=maxi(planted.size(),1)
    print("%s %s %.2f m/s near=%d/180 avg=%.2fmm p90=%.2fmm min=%.1fmm lift=%.1fmm hip=%.1fmm planted=%d avg=%.2fmm"%
        [motion.state,vector,speed,contacts,mean*1000.,p90*1000.,minimum*1000.,clearance*1000.,hip_step*1000.,planted.size(),holding*1000.])
    if minimum<-.018 or contacts<42 or hip_step>.11: failed = true

func run() -> void:
    actor=load("res://scenes/player/explorer.tscn").instantiate()
    root.add_child(actor)
    actor.set_physics_process(false)
    motion=actor.model.motion
    var floor_body := StaticBody3D.new()
    var collision := CollisionShape3D.new()
    var box := BoxShape3D.new()
    box.size=Vector3(100,.1,100)
    collision.shape=box
    floor_body.add_child(collision)
    floor_body.position.y=-.05
    root.add_child(floor_body)
    await physics_frame
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("csv="):
            table=FileAccess.open(arg.trim_prefix("csv="),FileAccess.WRITE)
            table.store_line("speed,dx,dz,frame,side,phase,x,y,z,floor,hip,angle")
    sample(0.)
    const Pace = preload("res://scripts/world/campus_config.gd")
    for v in [.82,Pace.WALK,Pace.PRACTICE_WALK,2.4,Pace.PRACTICE_DRIBBLE,Pace.PRACTICE_RUN,Pace.SPRINT]: sample(v)
    sample(0.,true)
    sample(1.05,true)
    sample(2.35,false,Vector2.DOWN)
    sample(2.66,false,Vector2.RIGHT)
    sample(2.66,false,Vector2.LEFT)
    sample(2.35,false,Vector2(1,1).normalized())
    if table: table.close()
    quit(int(failed))
