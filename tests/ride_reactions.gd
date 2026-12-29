extends "ride_contacts.gd"

func npc_case(hard: bool) -> void:
    var q=people.crowd[0]
    var home: Vector3=q.actor.position
    await restart()
    q.actor.position=lane+Vector3.RIGHT*2.5
    var site: Vector3=q.actor.position
    var total: int=rides.reactions.person_hits
    await hit(12. if hard else 3.)
    await frames(26)
    check(rides.reactions.person_hits==total+1 and q.actor.has_meta("yielding"),"single reaction")
    var length: float=q.actor.position.distance_to(site)
    print("NPC hard=",hard," step=",length," hit=",rides.last_hit)
    check(length>1. if hard else length<1. and length>.55,"graded evasion")
    check(rides.phase>=rides.Phase.STAGGER if hard else rides.phase==rides.Phase.RIDE,"rider reaction")
    await frames(152)
    check(not q.actor.has_meta("yielding") and absf(q.actor.rotation.x)<.01,"recovered")
    q.actor.position=home

func run():
    await boot()
    bike=rides.fleet.filter(func(x):return x.extra and x.electric)[0]
    var other=rides.fleet.filter(func(x):return x.extra and not x.electric)[0]
    await restart()
    place(other,lane+Vector3.RIGHT*3.,0.)
    var start: Vector3=other.at
    await hit(12.)
    await frames(187)
    print("IMPACT ",rides.last_hit," moved=",other.at.distance_to(start)," roll=",other.roll)
    check(other.at.distance_to(start)>.3 and absf(other.roll)>.8,"knockdown")
    check(not other.box.disabled and rides.bins[rides.cell(other.at)].has(other),"reindex")
    var pos: Vector3=other.at
    game.arrive(5)
    await frames(60)
    game.arrive(6)
    await frames(30)
    check(other.at==pos and absf(other.roll)>.8 and rides.reactions.knocked.is_empty(),"sleep")
    place(other,other.initial,other.initial_yaw)
    await npc_case(false)
    await npc_case(true)
    print("REACTIONS ",checks," failed=",failures)
    quit(int(failures>0))
