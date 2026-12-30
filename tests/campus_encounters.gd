extends "ride_contacts.gd"

var reactions
var voices

func run():
    if not "campus-qa" in OS.get_cmdline_user_args():
        quit(2)
        return
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("shots="):
            shots=arg.trim_prefix("shots=")
            root.unfocusable=true
            root.position=Vector2i(-5100,-4200)
            DirAccess.make_dir_recursive_absolute(shots)
    seed(117)
    await boot()
    voices=player.actions.voices
    reactions=rides.reactions
    if "visits" in OS.get_cmdline_user_args():
        await visit_campus()
        quit(int(failures>0))
        return
    for word in voices.LINES:
        for i in 2:
            var record = voices.clips[word][i]
            check(record!=null and not record.loop and record.get_length()>1. and record.get_length()<2.5,"complete clip "+word+str(i))
    await approach(lane,-PI*.5)
    var visitor = player.actions.semester.cast.members[player.actions.semester.cast.visitors.back()]
    for q in [people.crowd[0], people.crowd[7], visitor]:
        var original: Vector3 = q.actor.global_position
        q.actor.global_position = player.position+Vector3.RIGHT*1.1
        await frames(4)
        var shown: String = player.actions.prompt
        tap(KEY_E)
        await frames(3)
        print("APPROACH ",q.data.get("name","路人")," d=",player.position.distance_to(q.actor.global_position)," prompt=",shown," replied=",people.speaker==q)
        check(not shown.is_empty() and people.speaker==q,"E on visible student at 1.1 m")
        if q==visitor and people.speaker:
            check(voices.caption==people.line and voices.speaker==q.actor,"spoken greeting")
            await frames(18)
            await photo("visitor")
            tap(KEY_1)
            var line: String = people.line
            tap(KEY_1)
            check(people.line!=line and not voices.speaker,"new line clears spoken greeting")
            tap(KEY_ESCAPE)
            tap(KEY_E)
            await frames(3)
            check(people.speaker==q,"a fresh press immediately after closing")
        if people.speaker: tap(KEY_ESCAPE)
        q.actor.global_position = original
        await frames(14)
    await close_approach()
    await selection()
    await complaints()
    await witnessed_fall()
    await sports_recovery()
    await interruption()
    await near_miss()
    await active_passer()
    check(not player.actions.waiting_for and not voices.speaker and not people.speaker,"all interactions released")
    print("ENCOUNTERS ",checks," failed=",failures)
    quit(int(failures>0))

func close_approach() -> void:
    var q = people.crowd[0]
    q.actor.global_position = lane+Vector3.RIGHT*1.53
    await approach(lane,-PI*.5)
    key(KEY_SHIFT,true)
    key(KEY_W,true)
    for i in 34:
        await physics_frame
        if q.actor.has_meta("yielding"): break
    key(KEY_W,false)
    key(KEY_SHIFT,false)
    await frames(3)
    check(q.actor.has_meta("yielding") and player.contacts.last_hit==&"person","short approach makes contact")
    check(voices.speaker==q.actor and voices.cue in ["bump","rush"],"sprint gets an objection")
    check(player.actions.prompt.contains(q.data.name),"prompt remains during step aside")
    tap(KEY_E)
    await frames(4)
    check(not people.speaker and player.actions.waiting_for==q.actor,"do not snap a moving rig to the menu")
    await frames(48)
    print("BUMP distance=",player.position.distance_to(q.actor.global_position)," replied=",people.speaker==q)
    check(people.speaker==q,"E during recovery reaches same student once stable")
    if people.speaker: tap(KEY_ESCAPE)
    player.actions.reset_session()
    q.actor.global_position = q.home
    await frames(18)
    await arrive(2)
    var actor = player.actions.court.actors[4]
    await approach(actor.global_position+Vector3.BACK*1.1,0.)
    print("PRACTICE STUDENT ",player.position.distance_to(actor.global_position)," prompt=",player.actions.prompt)
    check(not player.actions.prompt.is_empty(),"approach a student practicing on court")
    tap(KEY_E)
    await frames(6)
    check(people.speaker and people.speaker.actor==actor and voices.cue=="court","player on court responds to E")
    if people.speaker:
        var clock: float=player.actions.court.clock
        await frames(22)
        check(player.actions.court.clock>clock+.25,"the rest of the court keeps playing")
        await photo("court")
        var offset: Vector3 = player.position-actor.global_position
        check((-actor.global_basis.z.normalized()).dot(offset.normalized())>.94,"court player turns in court space")
        tap(KEY_B)
        await frames(5)
        check(player.actions.court.playing and not people.speaker and not voices.speaker,"enter practice from a player")
        tap(KEY_B)
        await frames(17)
        tap(KEY_E)
        await frames(20)
        if people.speaker: tap(KEY_V)
        await frames(3)
        check(player.actions.court.league.active and not player.actions.court.playing,"enter match from a player")
        if player.actions.court.league.active: tap(KEY_ESCAPE)
        elif people.speaker: tap(KEY_ESCAPE)

func selection() -> void:
    var a=people.crowd[0]
    var b=people.crowd[7]
    await approach(lane,-PI*.5)
    b.actor.position = lane+Vector3.RIGHT*2.4
    await frames(4)
    check(player.actions.talk_target==b.actor,"acquire on approach")
    b.actor.position += Vector3.RIGHT*.17
    await frames(3)
    check(player.actions.talk_target==b.actor,"small step does not flicker")
    b.actor.position += Vector3.RIGHT*.3
    await frames(3)
    check(not player.actions.talk_target and player.actions.prompt.is_empty(),"leave radius")
    a.actor.position = lane+Vector3.RIGHT*1.32
    b.actor.position = lane+Vector3(1.,0.,.7)
    await frames(4)
    tap(KEY_E)
    await frames(3)
    check(people.speaker==a,"a passer does not steal a conversation")
    if people.speaker: tap(KEY_ESCAPE)
    b.actor.position = b.home
    a.enabled=false
    await frames(2)
    check(not player.actions.talk_target,"hidden quest actors are not selectable")
    a.enabled=true
    a.actor.position.y+=2.1
    await frames(3)
    check(not player.actions.talk_target,"no talking across floors")
    a.actor.position.y-=2.1
    var barrier:=StaticBody3D.new()
    var shape:=CollisionShape3D.new()
    shape.shape=BoxShape3D.new()
    shape.shape.size=Vector3(.05,2.5,3.)
    barrier.add_child(shape)
    game.add_child(barrier)
    barrier.position=lane+Vector3(.71,1.,0.)
    await frames(15)
    tap(KEY_E)
    await frames(3)
    check(not people.speaker and player.actions.prompt.is_empty(),"no interaction through a wall")
    a.actor.position=a.home
    var host=sports.students[1]
    var original: Vector3=host.position
    host.position=lane+Vector3.RIGHT*1.7
    await frames(3)
    check(sports.nearby_student()==-1,"sports host checks the same obstruction")
    host.position=original
    barrier.queue_free()
    await frames(2)

func complaints() -> void:
    var q=people.crowd[7]
    await approach(lane,-PI*.5)
    q.actor.position=lane+Vector3.RIGHT*1.4
    await frames(6)
    game.hud.help_time=0.
    var count: int=voices.spoken
    var total: int=reactions.person_hits
    game.sound.silent=false
    key(KEY_W,true)
    for i in 60:
        await physics_frame
        if voices.speaker: break
    key(KEY_W,false)
    await frames(8)
    check(voices.cue=="brush" and voices.speaker==q.actor and voices.playing,"walk into a pedestrian and play the matching track")
    check(voices.stream==voices.clips.brush[0] and voices.caption==voices.LINES.brush[0],"subtitle and selected voice agree")
    check(voices.global_position.distance_to(q.actor.global_position+Vector3.UP*1.48)<.07,"voice follows the head")
    tap(KEY_ESCAPE)
    var t: float=voices.remaining
    await frames(4)
    check(voices.stream_paused and is_equal_approx(voices.remaining,t),"pause speech and memory together")
    tap(KEY_ESCAPE)
    await frames(19)
    check(not voices.stream_paused and voices.can_apologize(q.actor),"resume and apologize prompt")
    game.sound.effects.volume_linear=0.
    await frames(2)
    check(voices.volume_linear<.001 and voices.caption!="","muting FX leaves the subtitle")
    game.sound.effects.volume_linear=.48
    await photo("bump")
    check(reactions.person_hits==total+1 and voices.spoken==count+1,"one contact one reply")
    game.sound.silent=true
    await frames(138)
    var pos: Vector3=q.actor.position
    reactions.react(rides,q.actor,Vector3.RIGHT,4.,false,false)
    reactions.react(rides,q.actor,Vector3.RIGHT,4.,false,false)
    check(voices.cue=="again" and voices.memory[q.actor].count==2 and reactions.person_hits==total+2,"same person remembers without double counting")
    await frames(43)
    check(pos.distance_to(q.actor.position)>.4,"second stumble")
    await photo("repeat")
    tap(KEY_T)
    await frames(114)
    check(voices.cue=="sorry" and not voices.memory.has(q.actor) and player.actions.free_walk(),"apology with no loss of control")
    await photo("apology")
    await frames(126)
    check(not voices.speaker and not q.actor.speaking and not voices.playing,"speech and mouth reset")
    player.actions.reset_session()
    q.actor.position=q.home
    await frames(16)

func witnessed_fall() -> void:
    bike=rides.fleet.filter(func(b):return b.extra and b.electric)[0]
    var victim=people.crowd[0]
    var friend=people.crowd[7]
    await restart()
    victim.actor.position = lane+Vector3.RIGHT*2.5
    friend.actor.position = lane+Vector3(3.9,0.,2.8)
    await hit(12.)
    check(voices.elapsed<0. and not victim.actor.speaking,"avoid speaking over impact")
    await frames(35)
    check(voices.cue=="crash" and voices.witness==friend.actor,"hard bike contact with a bystander")
    check(voices.stream==voices.clips.crash[1] and voices.caption==voices.LINES.crash[1],"second voice matches subtitle")
    check(reactions.startled.has(victim.actor) and reactions.startled[victim.actor].knocked_down,"safe knockdown")
    await photo("crash")
    await frames(125)
    check(voices.speaker==friend.actor and voices.cue=="watch","one person asks after the victim")
    await photo("witness")
    player.actions.reset_session()
    check(not voices.speaker and not voices.witness and voices.memory.is_empty(),"no lines survive a new session")
    victim.actor.position=victim.home
    friend.actor.position=friend.home
    await frames(16)

func sports_recovery() -> void:
    var host=sports.students[1]
    var home: Vector3=host.position
    await approach(lane,-PI*.5)
    host.position=lane+Vector3.RIGHT*1.1
    await frames(5)
    reactions.person_hit(rides,host,Vector3.RIGHT,10.)
    await frames(5)
    tap(KEY_E)
    await frames(32)
    check(not sports.active() and player.actions.waiting_for==host,"wait during a fall")
    tap(KEY_M)
    tap(KEY_M)
    await frames(122)
    check(not sports.active() and not player.actions.waiting_for,"map cancels pending press")
    tap(KEY_E)
    await frames(6)
    check(sports.active() and sports.venue==1,"talk to the recovered host")
    if sports.active(): tap(KEY_ESCAPE)
    player.actions.reset_session()
    host.position=home
    await frames(15)

func interruption() -> void:
    var q=people.crowd[7]
    var other=people.crowd[0]
    await approach(lane,-PI*.5)
    q.actor.position=lane+Vector3.RIGHT*1.2
    await frames(8)
    # campus-qa mutes the mixer by default. Start a real stream before
    # checking stream_paused, which is false on a player without playback.
    game.sound.silent=false
    reactions.react(rides,q.actor,Vector3.RIGHT,3.6,false,false)
    tap(KEY_E)
    await frames(4)
    check(player.actions.waiting_for==q.actor,"press held for same student")
    other.actor.position=player.position+Vector3.LEFT*.82
    await frames(39)
    check(not player.actions.waiting_for and not people.speaker and player.actions.talk_target==other.actor,"never carry a pending E over to the next person")
    other.actor.position=other.home
    await frames(5)
    check(voices.playing and voices.speaker==q.actor,"voice has started before focus loss")
    var before: float=voices.remaining
    game.on_focus(false)
    await frames(5)
    check(not player.actions.waiting_for and voices.stream_paused and is_equal_approx(before,voices.remaining),"focus pauses reaction")
    game.on_focus(true)
    await frames(38)
    check(not people.speaker,"no surprise menu on resume")
    player.actions.reset_session()
    game.sound.silent=true
    q.actor.position=q.home
    await frames(16)

func near_miss() -> void:
    var q=people.crowd[0]
    var total: int=reactions.person_hits
    await approach(lane,-PI*.5)
    q.actor.position=lane+Vector3.RIGHT*4.9
    q.yaw=PI*.5
    key(KEY_SHIFT,true)
    key(KEY_W,true)
    await frames(65)
    key(KEY_W,false)
    key(KEY_SHIFT,false)
    check(voices.cue=="startle" and reactions.person_hits==total and not voices.memory.has(q.actor),"a narrow escape has its own line without a collision")
    await frames(130)
    check(not q.actor.has_meta("yielding") and not voices.speaker,"near miss ends on its own")
    q.actor.position=q.home
    q.yaw=q.data.yaw
    reactions.returning.erase(q.actor)

func active_passer() -> void:
    var q = people.crowd[5]
    await approach(lane,-PI*.5)
    q.actor.position=lane+Vector3.RIGHT*1.2
    q.wait=.0
    await frames(3)
    tap(KEY_E)
    await frames(2)
    var at: Vector3=q.actor.position
    await frames(34)
    check(people.speaker==q and at.distance_to(q.actor.position)<.01,"moving student stays to chat")
    if people.speaker: tap(KEY_ESCAPE)
    await frames(36)
    check(at.distance_to(q.actor.position)>.1,"walk resumes")
    q.actor.position=q.home

# Optional longer run. Use the actual spawn points and several semester
# populations. Only move the player. Never retry a missed E on a shown name.
func visit_campus() -> void:
    var visits := 0
    var replies := 0
    var seeds := [117,211,379,719,1253,4423]
    for i in seeds.size():
        if i>0:
            seed(seeds[i])
            player.actions.reset_session()
            await frames(22)
        for q in people.roster+people.players:
            if not q.enabled or q.riding: continue
            visits += 1
            var answered: bool = await visit_student(q,i)
            if answered: replies += 1
            check(answered,"visit "+q.data.name+" seed "+str(seeds[i]))
        print("VISITS seed=",seeds[i]," replies=",replies,"/",visits)
    print("FIELD visits=",visits," responses=",replies," checks=",checks," failed=",failures)

func visit_student(q, round_id: int) -> bool:
    for step in 16:
        var at: Vector3 = q.actor.global_position
        var delta := Vector3.RIGHT.rotated(Vector3.UP,(step+round_id*2)*PI*.375)
        var spot: Vector3 = people.ground.floor_at(at+delta*(1.1 if step<8 else .86))
        if not spot.is_finite() or not people.ground.can_stand(spot) or people.occupied(spot,.65): continue
        if not people.ground.open_line(spot+Vector3.UP*1.2,at+Vector3.UP*1.2): continue
        await approach(spot,atan2(delta.x,delta.z))
        # Another student may stand between the player and the intended one.
        if player.actions.talk_target!=q.actor:
            if player.is_on_floor() and is_finite(people.distance_to_student(q.actor,Config.CHAT_RANGE)):
                check(not player.actions.prompt.is_empty(),"no prompt in a group near "+q.data.name)
                print("NEIGHBOR near ",q.data.name," shown=",player.actions.prompt)
            continue
        check(not player.actions.prompt.is_empty(),"prompt for "+q.data.name)
        tap(KEY_E)
        await frames(4)
        for frame in 36:
            if not player.actions.waiting_for: break
            await physics_frame
        var answered: bool = people.speaker==q
        if not player.actions.free_walk(): tap(KEY_ESCAPE)
        await frames(13)
        check(player.actions.free_walk() and not player.frozen,"release "+q.data.name)
        return answered
    return false
