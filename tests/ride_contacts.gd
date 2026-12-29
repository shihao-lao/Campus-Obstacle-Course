extends "ride_layout.gd"

var lane := Vector3(277.,.025,-94.)
var bike
var wall: StaticBody3D

func place(b, pos: Vector3, heading: float):
    rides.bins[rides.cell(b.at)].erase(b)
    b.at=rides.ground.floor_at(pos)
    b.heading=heading
    b.roll=0.
    b.checkpoint()
    b.park()
    rides.index(b)

func restart():
    player.recover()
    await frames(3)
    place(bike,lane,-PI*.5)
    await approach(lane+Vector3.BACK,0.)
    tap(KEY_F)
    await frames(115)
    check(rides.phase==rides.Phase.RIDE,"mount")

func hit(speed: float) -> void:
    var start: int=rides.impacts
    rides.speed=speed
    for i in 150:
        await physics_frame
        if rides.impacts>start: return
    check(false,"collision expected")

func barrier(degrees: float, v: float, expected: String) -> void:
    wall.position=lane+Vector3(20.,1.,0.)
    await restart()
    wall.rotation.y=deg_to_rad(degrees)
    wall.position=lane+Vector3(2.35,1.,0.)
    await frames(3)
    await hit(v)
    print("BARRIER ",degrees," ",v," -> ",rides.last_hit," speed=",rides.speed)
    check(rides.last_hit==expected,expected)
    check(wall.to_local(bike.at).x<0.,"near side")
    if expected=="scrape" or expected=="oblique":
        check(rides.speed>0. and rides.speed<v,"tangential travel")
        await frames(30)
        check(wall.to_local(bike.at).x<0.,"no crossing")
    if expected=="crash":
        var before: Vector3=bike.at
        tap(KEY_ESCAPE)
        await frames(20)
        check(rides.phase==rides.Phase.SEPARATE,"paused crash")
        tap(KEY_ESCAPE)
        var lowest := INF
        var rig: Skeleton3D = player.model.skeleton
        var feet = player.model.motion.feet
        for tick in 172:
            await physics_frame
            if tick==61:
                check(rides.phase==rides.Phase.DOWN and player.position.distance_to(bike.at)>.85,"fall")
                check(bike.at.distance_to(before)>.08 and wall.to_local(player.position).x<0.,"slide")
            if not rides.current: continue
            for leg in feet.legs:
                var ankle := rig.global_transform*rig.get_bone_global_pose(leg.foot)
                var knee := rig.to_global(rig.get_bone_global_pose(leg.shin).origin)
                lowest = minf(lowest,minf(knee.y-.062,feet.support(ankle,leg.toe_offset,0.))-lane.y)
        print("LOWEST leg during crash ",lowest)
        check(is_finite(lowest) and lowest>-.012,"knees and soles above ground")
        check(not rides.current and absf(bike.roll)>1. and player.is_on_floor(),"recover")

func run():
    await boot()
    bike=rides.fleet.filter(func(x):return x.extra and x.electric)[0]
    wall=StaticBody3D.new()
    var shape := CollisionShape3D.new()
    shape.shape = BoxShape3D.new()
    shape.shape.size = Vector3(.045,2.7,16.)
    wall.add_child(shape)
    game.add_child(wall)
    await barrier(0.,3.,"tap")
    await barrier(0.,6.,"stagger")
    await barrier(56.,5.,"oblique")
    await barrier(72.,9.,"scrape")
    await barrier(0.,13.5,"crash")
    wall.queue_free()
    await frames(2)
    print("CONTACTS ",checks," failed=",failures)
    quit(int(failures>0))
