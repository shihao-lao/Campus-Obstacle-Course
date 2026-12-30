extends "sports_interactions.gd"

const Config = preload("res://scripts/world/campus_config.gd")
var rides
var people

func approach(pos: Vector3, yaw: float) -> void:
    player.relocate(pos+Vector3.UP*.045,yaw,-.15)
    await frames(18)

func audit_parking() -> void:
    # Probe every parked frame in its own physics tick. Leave the shared
    # renderer untouched and restore the same collision before advancing.
    player.frozen = true
    var found := [0,0]
    var unsafe := 0
    for bike in rides.fleet:
        found[int(bike.electric)] += 1
        check(not bike.box.disabled and rides.bins[rides.cell(bike.at)].count(bike)==1,"single indexed collider")
        if not bike.rideable: continue
        bike.box.disabled = true
        await physics_frame
        rides.current = bike
        var point: Vector3 = rides.boarding_point(bike)
        rides.current = null
        bike.box.disabled = false
        if not point.is_finite():
            unsafe += 1
            print("No boarding point ",bike.at)
    player.frozen = false
    await frames(3)
    print("PARKING ",found," unsafe=",unsafe)
    check(unsafe==0,"free boarding footprint and exit at each rideable rack")

func test_people() -> void:
    var talks := 0
    var walks := 0
    for q in people.crowd:
        var at: Vector3 = q.actor.global_position
        var spot := Vector3.INF
        for i in 12:
            var pos: Vector3 = people.ground.floor_at(at+Vector3.RIGHT.rotated(Vector3.UP,i*PI/6.)*1.25)
            if pos.is_finite() and people.ground.can_stand(pos) and not people.occupied(pos,.65):
                spot = pos
                break
        check(spot.is_finite(),"walkable approach")
        if not spot.is_finite(): continue
        await approach(spot,atan2(spot.x-at.x,spot.z-at.z))
        check(absf(q.actor.global_position.y-people.ground.floor_at(q.actor.global_position).y)<.04,"grounded student")
        if q.data.interactable:
            talks += 1
            check(player.actions.prompt.contains(q.data.name),"prompt "+q.data.name)
            tap(KEY_E)
            await frames(30)
            check(people.speaker==q,"speaker "+q.data.name)
            check((-q.actor.global_basis.z.normalized()).dot((spot-at).normalized())>.95,"faces visitor")
            if talks==1: await photo("chat")
            tap(KEY_2)
            check(people.line==q.data.tip,"directions")
            tap(KEY_ESCAPE)
            await frames(4)
            check(people.speaker==null and not is_finite(player.face_override),"conversation exit")
        else:
            check(people.nearby()==q and player.actions.prompt.contains(q.data.name),"passerby prompt "+q.data.name)
            tap(KEY_E)
            await frames(18)
            check(people.speaker==q and not player.actions.semester.is_open(),"casual greeting without an errand")
            if people.speaker:
                tap(KEY_1)
                check(people.line in people.profile.lines,"local small talk")
                tap(KEY_2)
                check(people.line==people.profile.tip,"directions")
                tap(KEY_ESCAPE)
            await frames(12)
            check(people.speaker==null and player.actions.free_walk(),"back to roaming")
            if q.data.has("path"):
                await frames(280)
                if q.actor.position.distance_to(at)>.25: walks+=1
                else: print("Short route ",q.data.stop," at ",at)
    print("CROWD ",people.crowd.size()," interactive=",talks," moving=",walks)
    check(people.crowd.size()==Config.PEOPLE.size() and talks==5 and walks>=5,"campus population")

func test_lot(bike) -> bool:
    var axis := Basis(Vector3.UP,bike.heading)
    for offset in [axis.x,-axis.x,axis.z*1.46,-axis.z*1.46]:
        var spot: Vector3 = rides.ground.floor_at(bike.at+offset)
        if not spot.is_finite() or not rides.ground.can_stand(spot): continue
        await approach(spot,atan2(offset.x,offset.z))
        if rides.candidate!=bike: continue
        var tag := "electric" if bike.electric else "bicycle"
        if not bike.extra: tag = "rack-"+tag
        await photo(tag+"-prompt")
        tap(KEY_F)
        await frames(135)
        check(rides.current==bike and rides.phase==rides.Phase.RIDE and bike.box.disabled,"mounted "+tag)
        if not rides.current: return false
        tap(KEY_E)
        tap(KEY_V)
        tap(KEY_B)
        await frames(2)
        check(not people.speaker and not sports.active() and not player.actions.court.playing and not player.actions.court.league.active,"riding blocks other inputs")
        player.yaw = bike.heading+1.31
        rides.camera_free = 2.
        await frames(4)
        await photo(tag+"-ride")
        var start: Vector3 = bike.at
        var forward := -1. if offset.dot(axis.z)>.5 else 1.
        var code := KEY_W if forward>0. else KEY_S
        key(code,true)
        await frames(40)
        key(code,false)
        var travel: float = bike.at.distance_to(start)
        print("LOT ",tag," ",start," movement ",travel)
        check(travel>.23,"left parking slot")
        tap(KEY_F)
        await frames(96)
        check(not rides.current and not bike.box.disabled and player.is_on_floor(),"safe dismount "+tag)
        check(bike.box.global_position.distance_to(bike.at)<.9,"collision follows parking")
        player.model.rotation.y=atan2(player.position.x-bike.at.x,player.position.z-bike.at.z)
        player.target_yaw=player.model.rotation.y
        await frames(3)
        tap(KEY_F)
        await frames(122)
        check(rides.current==bike and rides.phase==rides.Phase.RIDE,"remount parked vehicle")
        tap(KEY_R)
        await frames(16)
        check(not rides.current and not bike.box.disabled,"recover parks")
        return true
    return false

func test_drive(bike) -> void:
    # Controlled straight lane on the stadium turf. Cross a thin barrier at
    # maximum input so a skipped sweep would carry the capsule straight through.
    var start: Vector3 = rides.ground.floor_at(Vector3(271.,.03,-96.4 if bike.electric else -91.4))
    check(start.is_finite(),"lane floor")
    if not start.is_finite(): return
    rides.bins[rides.cell(bike.at)].erase(bike)
    bike.at = start
    bike.heading = -PI*.5
    bike.park()
    rides.index(bike)
    var wall := StaticBody3D.new()
    var shape := CollisionShape3D.new()
    shape.shape = BoxShape3D.new()
    shape.shape.size = Vector3(.045,2.7,6.)
    wall.add_child(shape)
    game.add_child(wall)
    wall.global_position = start+Vector3(33.,1.25,0.)
    await approach(start+Vector3.BACK,0.)
    tap(KEY_F)
    await frames(119)
    check(rides.current==bike and rides.phase==rides.Phase.RIDE,"lane mount")
    if not rides.current: return
    key(KEY_W,true)
    await frames(112 if bike.electric else 135)
    var top: float = rides.speed
    check(absf(top-bike.spec.top)<.02,"top speed")
    key(KEY_W,false)
    await frames(8)
    check(rides.speed<top and rides.speed>top-.6,"coast")
    key(KEY_W,true)
    for i in 220:
        if rides.phase==rides.Phase.SEPARATE: break
        await physics_frame
    key(KEY_W,false)
    check(rides.phase==rides.Phase.SEPARATE,"high-speed ejection")
    var advance: float = bike.at.x-start.x
    print("DRIVE ",bike.spec.label," top=",top," advance=",advance," speed=",rides.speed)
    check(advance>31.7 and advance<32.25 and rides.speed==0.,"no tunneling through 45 mm wall")
    await frames(168)
    check(not rides.current and absf(bike.roll)>1. and player.is_on_floor(),"separation and recovery")
    var offset: Vector3=player.position-bike.at
    player.target_yaw=atan2(offset.x,offset.z)
    await frames(32)
    tap(KEY_F)
    await frames(142)
    check(rides.current==bike and rides.phase==rides.Phase.RIDE,"raise fallen bike")
    key(KEY_S,true)
    await frames(55)
    check(rides.speed< -1.,"reverse")
    key(KEY_D,true)
    await frames(14)
    key(KEY_S,false)
    key(KEY_D,false)
    check(absf(bike.heading+PI*.5)>.07,"reverse steering")
    key(KEY_SPACE,true)
    await frames(16)
    key(KEY_SPACE,false)
    check(rides.speed==0. and not player.jump_queued,"brake")
    # Block the preferred side. The rider must walk out on the other side.
    var right := Basis(Vector3.UP,bike.heading).x
    wall.rotation.y = bike.heading
    wall.global_position = bike.at+right*.68+Vector3.UP
    await frames(3)
    tap(KEY_F)
    await frames(72)
    check(not rides.current and player.is_on_floor(),"land after drive")
    check((player.position-bike.at).dot(right)<-.58,"choose free side")
    wall.queue_free()
    await approach(game.Atlas.STOPS[9][2],0.)

func run() -> void:
    if not "campus-qa" in OS.get_cmdline_user_args():
        quit(2)
        return
    root.unfocusable=true
    root.position=Vector2i(-5100,-4200)
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("shots="):
            shots=arg.trim_prefix("shots=")
            DirAccess.make_dir_recursive_absolute(shots)
    game=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
    root.add_child(game)
    current_scene=game
    player=game.player
    sports=player.actions.sports
    rides=player.actions.rides
    people=player.actions.people
    await frames(36)
    var extras: Array = rides.fleet.filter(func(b): return b.extra)
    print("FLEET ",rides.fleet.size()," extras=",extras.size())
    check(rides.fleet.size()-extras.size()==477 and extras.size()==Config.PARKING.size()*2,"imported and added vehicles")
    if not "quick" in OS.get_cmdline_user_args():
        await audit_parking()
        await test_people()
    if extras.size()>=2:
        for bike in extras.slice(0,2):
            check(await test_lot(bike),"available at start")
        for bike in extras.slice(0,2):
            await test_drive(bike)
    var imported: Array = rides.fleet.filter(func(b): return b.batch!=null and b.rideable and b.at.x>350. and not b.electric)
    var taken := false
    for bike in imported:
        if await test_lot(bike):
            taken = true
            break
    check(taken,"detach imported batch")
    print("MOBILITY ",checks," checks failed=",failures)
    quit(int(failures>0))
