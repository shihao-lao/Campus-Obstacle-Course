extends "ride_layout.gd"

const Rules = preload("res://scripts/semester/semester_config.gd")
var term
var appearances := {}
var roles := {}

func run() -> void:
    await boot()
    term = player.actions.semester
    for index in 12:
        if index>0:
            seed(3100+index)
            player.recover()
            player.actions.reset_session()
            await frames(8)
        audit()
        if index==0:
            await walk_to("lin",true)
            for id in ["dorm","food","library","coach","senior","board"]: await walk_to(id,false)
            for row in Rules.STORY:
                if row[0]=="meet": break
                term.progress.advance(row[0])
            await frames(2)
            await walk_to("kai",true)
        if index<3:
            for id in term.errands.tasks: await walk_to(id,false)
    check(appearances.size()>Rules.VISITORS,"distribution changes between sessions")
    await priority()
    print("POPULATION ",checks," failed=",failures," sites=",appearances.size())
    quit(int(failures>0))

func audit() -> void:
    var cast = term.cast
    check(cast.members.size()==Rules.CAST.size()+Rules.VISITORS,"whole population")
    check(term.errands.tasks.size()==Rules.GIVERS and term.errands.active().is_empty(),"fresh offers")
    check(people.roster.size()==people.crowd.size()+cast.members.size(),"no stale actors")
    for id in cast.members:
        var q = cast.members[id]
        var point: Vector3 = q.home
        if Rules.CAST.has(id):
            if not roles.has(id): roles[id] = point
            check(roles[id].distance_to(point)<.02,"fixed home "+id)
        else:
            appearances[q.data.stop] = true
            check(q.data.interactable==term.errands.tasks.has(id),"only providers have an errand menu")
        check(game.Atlas.inside(Vector2(point.x,point.z)) and people.ground.can_stand(point),"clear ground "+id)
        check(people.ground.floor_at(point).distance_to(point)<.04 and point.y>-.04,"no step or water "+id)
        check(not people.occupied(point,1.1,q),"no overlap "+id)
        check(not rides.fleet.any(func(b): return b.at.distance_to(point)<2.5),"boarding is clear "+id)
        check(not player.actions.cups.any(func(c): return c.global_position.distance_to(point)<4.5),"coffee table clear "+id)
        check(not player.actions.doors.any(func(d): return d.global_position.distance_to(point)<6.),"library entrance clear "+id)
    for id in term.errands.tasks:
        var dest: Vector3 = term.position_of(term.errands.target(id))
        check(dest.distance_to(term.position_of(id))>=31.,"delivery requires travel")
        for prop in cast.things:
            var gap: float = term.position_of(prop).distance_to(term.position_of(id))
            check(gap>=2.*term.Config.CHAT_RANGE,"separate E zones "+id+" / "+prop)
    for id in Rules.PROPS:
        check(cast.things.has(id) and people.ground.can_stand(term.position_of(id)),"item accessible "+id)

func walk_to(id: String, guided: bool) -> void:
    var target: Vector3 = term.position_of(id)
    if guided:
        tap(KEY_M)
        tap(KEY_J)
        tap(KEY_ENTER)
    else:
        game.arrive(term.stop_for(id))
        var offset: Vector3 = player.position-target
        player.yaw = atan2(offset.x,offset.z)
    await frames(20)
    var initial: float = player.position.distance_to(target)
    key(KEY_W,true)
    for i in 400:
        if player.position.distance_to(target)<2.1: break
        await physics_frame
    key(KEY_W,false)
    await frames(7)
    tap(KEY_E)
    await frames(4)
    var success: bool = term.subject==id
    if not success:
        print("STOP ",term.stop_for(id)," ",id," distance ",initial," blocked at ",player.position," to ",target," hit ",player.contacts.last_hit)
    check(success,"approach from the map "+id)
    if success or people.speaker or sports.active(): tap(KEY_ESCAPE)
    await frames(13)

func priority() -> void:
    var student = people.crowd[0]
    var guest = term.cast.members[term.cast.visitors[0]]
    var at := Vector3(277.,.03,-94.)
    student.actor.position = at+Vector3.LEFT
    guest.actor.position = at+Vector3.RIGHT*1.8
    await approach(at,0.)
    tap(KEY_E)
    await frames(4)
    check(people.speaker==student and not term.is_open(),"old NPC is closer")
    tap(KEY_ESCAPE)
    student.actor.position = at+Vector3.LEFT*2.
    guest.actor.position = at+Vector3.RIGHT
    await frames(16)
    tap(KEY_E)
    await frames(4)
    check(people.speaker==guest and term.subject==guest.data.semester,"new NPC is closer")
    tap(KEY_F)
    await frames(4)
    check(not rides.current and term.is_open(),"F cannot leak through the menu")
    tap(KEY_ESCAPE)
    await frames(14)
    guest.actor.position = guest.home
    student.actor.position = student.home
    var passer = term.cast.members[term.cast.visitors.back()]
    passer.actor.position = at+Vector3.RIGHT
    await frames(6)
    tap(KEY_E)
    await frames(4)
    check(people.speaker==passer and not term.is_open() and player.actions.prompt.is_empty(),"ordinary visitor chats without offering a quest")
    if people.speaker: tap(KEY_ESCAPE)
    await frames(12)
    check(term.errands.tasks.size()==Rules.GIVERS and player.actions.free_walk(),"conversation does not create new tasks")
