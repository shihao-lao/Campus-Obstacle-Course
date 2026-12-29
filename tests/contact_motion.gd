extends "ride_contacts.gd"

func run():
    await boot()
    bike=rides.fleet.filter(func(x):return x.extra and x.electric)[0]
    wall = StaticBody3D.new()
    var shape := CollisionShape3D.new()
    shape.shape = BoxShape3D.new()
    shape.shape.size = Vector3(.045,2.7,16.)
    wall.add_child(shape)
    game.add_child(wall)
    await on_foot()
    await crowd()
    await confined()
    await bicycle()
    await vehicle()
    wall.queue_free()
    await frames(3)
    print("MOTION ",checks," failed=",failures)
    quit(int(failures>0))

func forward(wanted: bool, sprint := true) -> void:
    if sprint: key(KEY_SHIFT,wanted)
    key(KEY_W,wanted)

func wait_for_foot_hit(limit := 105) -> void:
    var total: int = player.contacts.impacts
    for i in limit:
        await physics_frame
        if player.contacts.impacts!=total: return
    check(false,"foot contact expected")

func on_foot() -> void:
    var c = player.contacts
    wall.position = lane+Vector3(3.,1.,0.)
    await approach(lane,-PI*.5)
    var total: int = c.impacts
    forward(true,false)
    await frames(168)
    forward(false,false)
    check(c.impacts==total+1 and c.last_hit==&"wall","single touch while holding W")
    check(player.position.x<wall.position.x-.22 and c.brace==0.,"walk stops at surface")
    await approach(lane,-PI*.5)
    forward(true)
    await wait_for_foot_hit()
    var origin: Vector3 = player.position
    var yaw: float = player.model.rotation.y
    check(c.brace>0. and c.recovery>0. and player.model.motion.contact.force>.79,"speed drives bracing")
    await frames(6)
    print("BRACE retreat=",origin.x-player.position.x," dip=",c.camera_dip," weight=",player.model.motion.contact.force)
    check(player.position.x<origin.x-.049 and c.camera_dip>.012,"recoil spread across ticks")
    check(absf(angle_difference(yaw,player.model.rotation.y))<.18,"no instant turnaround")
    tap(KEY_ESCAPE)
    var left: float = c.recovery
    await frames(10)
    check(is_equal_approx(c.recovery,left),"pause freezes recovery")
    tap(KEY_ESCAPE)
    await frames(60)
    forward(false)
    check(c.recovery<=0. and player.model.motion.contact.duration<=0.,"release control")
    await approach(lane,-PI*.25)
    forward(true)
    await wait_for_foot_hit()
    var along: float = player.position.z
    await frames(15)
    forward(false)
    check(player.position.z<along-.71 and player.position.x<wall.position.x,"glancing movement")
    wall.position = lane+Vector3(20.,1.,0.)
    await approach(lane,-PI*.5)
    tap(KEY_SPACE)
    total = c.impacts
    await frames(71)
    check(c.impacts==total and player.is_on_floor(),"normal jump is not a hard fall")
    player.relocate(lane+Vector3.UP*3.2,-PI*.5)
    await wait_for_foot_hit()
    check(c.last_hit==&"land" and player.is_on_floor(),"high drop")
    await frames(9)
    check(player.model.motion.contact.dip>.04,"hard landing loads both legs")
    await approach(lane,-PI*.5)
    check(c.recovery==0. and c.camera_dip==0. and player.model.motion.contact.duration<=0.,"relocation clears response")

func crowd() -> void:
    var q = people.crowd[0]
    var original: Vector3 = q.actor.position
    var site := lane+Vector3.RIGHT*4.9
    q.actor.position = site
    q.yaw = PI*.5
    var total: int = rides.reactions.person_hits
    forward(true)
    var nearest := INF
    var sideways := 0.
    for i in 74:
        await physics_frame
        nearest = minf(nearest,player.position.distance_to(q.actor.position))
        sideways = maxf(sideways,absf(q.actor.position.z-site.z))
    forward(false)
    print("EVADE clearance=",nearest," lateral=",sideways)
    check(rides.reactions.person_hits==total and sideways>.6 and nearest>.52,"visible approach gives time to dodge")
    await frames(112)
    check(not q.actor.has_meta("yielding") and q.actor.position.distance_to(site)<.05,"return on foot")
    await approach(lane,-PI*.5)
    site = lane+Vector3.RIGHT*1.53
    q.actor.position = site
    forward(true)
    await wait_for_foot_hit(35)
    forward(false)
    check(player.contacts.last_hit==&"person" and q.actor.has_meta("yielding"),"short notice collision")
    check(rides.reactions.person_hits==total+1,"single pedestrian event")
    await frames(154)
    check(not q.actor.has_meta("yielding") and people.nearby()==q,"conversation available again")
    tap(KEY_E)
    await frames(10)
    check(people.speaker==q,"dialogue can start")
    tap(KEY_ESCAPE)
    await frames(10)
    q.actor.position = original
    q.yaw = q.data.yaw
    rides.reactions.returning.erase(q.actor)

func confined() -> void:
    var host = sports.students[1]
    var original: Vector3 = host.position
    var at := lane+Vector3.RIGHT*1.5
    var sides := []
    for s in [-1.,1.]:
        var barrier := StaticBody3D.new()
        var collider := CollisionShape3D.new()
        collider.shape = BoxShape3D.new()
        collider.shape.size = Vector3(2.2,2.,.06)
        barrier.add_child(collider)
        game.add_child(barrier)
        barrier.position = at+Vector3(0.,1.,.40*s)
        sides.append(barrier)
    host.position = at
    await approach(lane,-PI*.5)
    var hits: int = rides.reactions.person_hits
    forward(true)
    await frames(132)
    forward(false)
    check(host.position.distance_to(at)<.02 and at.x-player.position.x>.50,"no sideways teleport through barriers")
    check(rides.reactions.person_hits==hits+1,"no repeated shock against a trapped student")
    check(not host.has_meta("yielding") and sports.nearby_student()==1,"host recovers while blocked")
    for barrier in sides: barrier.queue_free()
    await frames(3)
    rides.reactions.person_hit(rides,host,Vector3.RIGHT,10.)
    rides.reactions.person_hit(rides,host,Vector3.RIGHT,10.)
    await frames(52)
    check(rides.reactions.person_hits==hits+2 and host.motion.hip_position.y<.32,"second hit uses a single fall")
    player.actions.reset_session()
    await frames(2)
    check(not host.has_meta("yielding") and host.position.distance_to(at)<.02 and host.motion.hip_position.y>.75,"reset during fall")
    host.position = original
    await frames(3)

func bicycle() -> void:
    var cycle = rides.fleet.filter(func(x):return x.extra and not x.electric)[0]
    await approach(lane,-PI*.5)
    place(cycle,lane+Vector3.RIGHT*3.5,0.)
    var start: Vector3 = cycle.at
    forward(true)
    await wait_for_foot_hit()
    forward(false)
    check(player.contacts.last_hit==&"bike" and rides.reactions.knocked.has(cycle),"sprint into a parked bike")
    await frames(93)
    check(cycle.at.distance_to(start)>.11 and absf(cycle.roll)>.8 and not cycle.box.disabled,"bike settles")
    check(rides.bins[rides.cell(cycle.at)].count(cycle)==1,"reindex exactly once")
    place(cycle,cycle.initial,cycle.initial_yaw)

func vehicle() -> void:
    await restart()
    wall.position = lane+Vector3(2.45,1.,0.)
    key(KEY_W,true)
    var hits: int = rides.impacts
    await hit(4.)
    print("MEDIUM ",rides.last_hit," closing speed=",rides.previous_force)
    check(rides.phase==rides.Phase.STAGGER,"balance state")
    var at: Vector3 = bike.at
    var foot: float = rides.balance.foot
    await frames(7)
    print("STEADY drift=",at.distance_to(bike.at)," foot=",foot," -> ",rides.balance.foot)
    check(at.distance_to(bike.at)>.049 and at.distance_to(bike.at)<.21,"progressive recoil")
    check(foot<rides.balance.foot and rides.balance.foot<1.,"progressive foot plant")
    await frames(75)
    check(rides.impacts==hits+1 and rides.phase==rides.Phase.RIDE,"throttle does not retrigger impact")
    key(KEY_W,false)
    key(KEY_S,true)
    await frames(41)
    key(KEY_S,false)
    check(rides.speed<-.9 and bike.at.x<at.x-.45,"reverse available")
    wall.position = lane+Vector3(20.,1.,0.)
    # The reversed bike now covers the test spawn. Remove its own box
    # before the next floor ray, as the fleet does during a real pickup.
    player.recover()
    bike.box.disabled = true
    await restart()
    var actor = sports.students[0]
    var home: Vector3 = actor.position
    actor.position = lane+Vector3.RIGHT*2.5
    await hit(12.)
    await frames(49)
    check(rides.reactions.startled.has(actor) and rides.reactions.startled[actor].knocked_down and actor.motion.hip_position.y<.32,"sports host can fall")
    check(player.position.distance_to(actor.position)>.92 and player.model.motion.hip_position.y<.32,"independent safe landing")
    var t: float = rides.fall_age
    tap(KEY_ESCAPE)
    await frames(12)
    check(is_equal_approx(t,rides.fall_age),"tumble does not run while paused")
    tap(KEY_ESCAPE)
    await frames(109)
    check(not rides.current and not actor.has_meta("yielding") and player.is_on_floor(),"both recover")
    actor.position = home
    rides.reactions.returning.erase(actor)
