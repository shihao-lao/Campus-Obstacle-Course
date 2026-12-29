extends "ride_layout.gd"

# Visit every fixed departure bay. Walking/boarding, the first metres and
# the detached geometry all use the normal physics and input path.
func run():
    await boot()
    var tested := 0
    var profiles := {}
    var fleet: Array=rides.fleet.filter(func(b):return b.rideable)
    for b in fleet:
        var axis:=Basis(Vector3.UP,b.heading)
        var mounted:=false
        var start: Vector3=b.at
        for offset in [axis.x*.78,-axis.x*.78,axis.x*.93,-axis.x*.93]:
            var p: Vector3=rides.ground.floor_at(start+offset,.19,.26)
            if not p.is_finite() or not rides.ground.can_stand(p): continue
            await approach(p,atan2(offset.x,offset.z))
            if rides.candidate!=b: continue
            tap(KEY_F)
            await frames(4)
            if rides.current!=b: continue
            await frames(99)
            if rides.phase!=rides.Phase.RIDE: continue
            var kind: String=rides.parts.profile(b)
            profiles[kind]=profiles.get(kind,0)+1
            for component in [rides.parts.frame,rides.parts.bars]+rides.parts.wheels:
                check(component.mesh.get_surface_count()>0,"mesh "+kind)
            key(KEY_W,true)
            await frames(39)
            key(KEY_W,false)
            mounted=true
            tested+=1
            check(start.distance_to(b.at)>.55,"departure "+b.id)
            check(absf(rides.parts.spin)>.001,"wheel travel")
            break
        check(mounted,"unreachable "+b.id+" at "+str(b.at))
        player.recover()
        await frames(2)
        if b.visual:
            rides.bins[rides.cell(b.at)].erase(b)
            b.at=b.initial
            b.heading=b.initial_yaw
            b.roll=0.
            b.park()
            rides.index(b)
        if tested%20==0: print("visited ",tested)
    print("RACKS ",tested,"/",fleet.size()," ",profiles," checks=",checks," failed=",failures)
    quit(int(failures>0))
