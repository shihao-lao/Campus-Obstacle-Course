extends "ride_contacts.gd"

# Place temporary collision shapes on the stadium test lane, in metres.
func slab(center: Vector3, size: Vector3, pitch := 0.) -> void:
    var body := StaticBody3D.new()
    var shape := CollisionShape3D.new()
    shape.shape = BoxShape3D.new()
    shape.shape.size = size
    body.add_child(shape)
    game.add_child(body)
    body.global_position = center
    body.rotation.z = pitch

func run():
    await boot()
    lane = rides.ground.floor_at(lane)
    slab(lane+Vector3(4.,.04,0.),Vector3(2.,.12,4.))
    # Rise 14 cm over 2 m and descend on the other side.
    for sign_x in [1.,-1.]:
        slab(lane+Vector3(9.-sign_x,.018,0.),Vector3(2.01,.10,4.),sign_x*.07)
    slab(lane+Vector3(14.,.23,0.),Vector3(.09,.5,4.))
    await frames(3)
    var ridge := lane+Vector3(9.,.14,0.)
    check(rides.wheel_floor(ridge,Vector3.RIGHT).is_finite(),"support over join")
    check(not rides.wheel_floor(ridge+Vector3.UP,Vector3.RIGHT).is_finite(),"reject unsupported drop")
    for electric in [false,true]:
        bike = rides.fleet.filter(func(b):return b.extra and b.electric==electric)[0]
        await restart()
        var bump := 0.
        var rise := 0.
        var pitch_up := 0.
        var pitch_down := 0.
        var contacts: int = rides.impacts
        key(KEY_W,true)
        for i in 220:
            await physics_frame
            var x: float = bike.at.x-lane.x
            var y: float = bike.at.y-lane.y
            if x<6.: bump = maxf(bump,y)
            if x>7. and x<11.:
                rise = maxf(rise,y)
                pitch_up = maxf(pitch_up,rides.grade)
                pitch_down = minf(pitch_down,rides.grade)
            if rides.impacts>contacts: break
        key(KEY_W,false)
        print("TERRAIN ",bike.spec.label," curb=",bump," ramp=",rise," pitch=",pitch_up,"/",pitch_down," stop=",bike.at.x-lane.x)
        check(bump>.09 and bump<.13,"low kerb")
        check(rise>.11 and rise<.17 and pitch_up>.01 and pitch_down<-.01,"slope response")
        check(bike.at.x-lane.x>12. and bike.at.x-lane.x<13.4 and rides.impacts==contacts+1,"high kerb blocks")
        await frames(175)
        check(not rides.current and player.is_on_floor() and absf(bike.at.y-lane.y)<.06,"recover on pavement")
        player.recover()
        place(bike,bike.initial,bike.initial_yaw)
    print("TERRAIN checks=",checks," failed=",failures)
    quit(int(failures>0))
