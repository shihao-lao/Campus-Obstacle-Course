extends "ride_contacts.gd"

# Every vertex actually indexed by a wheel must be within its tyre.
# The source arrays are shared with the frame, so its AABB is too broad.
func check_wheels(parts, kind: String):
    for i in 2:
        var mesh: Mesh=parts.wheels[i].mesh
        var radius:=0.
        for s in mesh.get_surface_count():
            var arrays:=mesh.surface_get_arrays(s)
            for j in arrays[Mesh.ARRAY_INDEX]:
                var d: Vector3=arrays[Mesh.ARRAY_VERTEX][j]-parts.hubs[i]
                radius=maxf(radius,Vector2(d.y,d.z).length())
        check(absf(radius-parts.radius)<.018,kind+" wheel "+str(i)+" radius "+str(radius))

func run():
    var cine := Camera3D.new()
    if DisplayServer.get_name()!="headless":
        root.unfocusable=true
        root.position=Vector2i(-5100,-4200)
        for arg in OS.get_cmdline_user_args():
            if arg.begins_with("shots="):
                shots=arg.trim_prefix("shots=")
                DirAccess.make_dir_recursive_absolute(shots)
    await boot()
    game.hud.help_time=0.
    player.add_child(cine)
    cine.position=Vector3(0.,1.24,3.5)
    cine.look_at(player.global_position+Vector3.UP*.88)
    cine.fov=38.
    var rig: Skeleton3D=player.model.skeleton
    var parts=rides.parts
    for kind in ["C","I15","K17","L18"]:
        bike=rides.fleet.filter(func(b):return b.rideable and parts.profile(b)==kind)[0]
        rides.detach(bike)
        rides.index(bike)
        await restart()
        check_wheels(parts,kind)
        cine.make_current()
        await frames(12)
        await photo(kind+"-stop")
        var hand_error:=0.
        var foot_error:=0.
        var stationary:=0.
        for tick in 114:
            if tick==8: key(KEY_W,true)
            if tick==85: await photo(kind+"-ride")
            await physics_frame
            for i in 2:
                var hand=rides.hands[i]
                var palm:=rig.to_global(rig.get_bone_global_pose(hand.wrist)*Vector3(.016,-.087,-.017))
                var grip: Vector3=parts.to_global(parts.steering*(parts.grip*Vector3(1. if i else -1.,1.,1.)))
                var leg=player.model.motion.feet.legs[i]
                var ankle:=rig.to_global(rig.get_bone_global_pose(leg.foot).origin)
                var error:=ankle.distance_to(rig.to_global(leg.target))
                if tick<8: stationary=maxf(stationary,maxf(palm.distance_to(grip),error))
                if tick>36:
                    hand_error=maxf(hand_error,palm.distance_to(grip))
                    foot_error=maxf(foot_error,error)
        key(KEY_W,false)
        print(kind," STOP ",stationary," HAND ",hand_error," FOOT ",foot_error," SPEED ",rides.speed)
        check(rides.current==bike and rides.speed>3.,kind+" moving")
        check(parts.is_physics_interpolated() and player.is_physics_interpolated(),"matching interpolation")
        check(hand_error<.035 and foot_error<.02 and stationary<.04,kind+" contact")
        key(KEY_D,true)
        await frames(18)
        key(KEY_D,false)
        check(absf(rides.lean)>.04 and rides.current==bike,kind+" turn")
        key(KEY_SPACE,true)
        await frames(75)
        key(KEY_SPACE,false)
        check(rides.speed==0. and rides.balance.foot>.95,kind+" support after braking")
        player.camera.make_current()
        player.recover()
        place(bike,bike.initial,bike.initial_yaw)
        await frames(5)
    print("ALIGNMENT ",checks," failed=",failures)
    quit(int(failures>0))
