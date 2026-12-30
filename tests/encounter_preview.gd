extends "ride_contacts.gd"

# Scripted positions only in the test scene. Godot Movie Maker records the
# regular HUD, player camera and positional voice mix. Capture at 60 Hz.
var voices
var zero := 0

func mark(label: String) -> void:
    print("FRAME ",Engine.get_physics_frames()-zero," ",label)

func run():
    if not "campus-qa" in OS.get_cmdline_user_args() or DisplayServer.get_name()=="headless":
        quit(2)
        return
    root.unfocusable=true
    root.position=Vector2i(-5100,-4200)
    seed(117)
    zero=Engine.get_physics_frames()
    await boot()
    voices=player.actions.voices
    game.sound.silent=false
    game.sound.mix(game.prefs.values)
    game.hud.help_time=0.
    player.camera_distance=3.45
    var q=people.crowd[7]
    var home: Vector3=q.home
    await approach(home+Vector3.BACK*1.36,0.)
    mark("greeting")
    await frames(28)
    tap(KEY_E)
    await frames(134)
    check(people.speaker==q,"dialogue")
    if people.speaker: tap(KEY_ESCAPE)
    await frames(25)
    mark("end")
    var court=player.actions.court
    await approach(court.actors[4].global_position+Vector3.BACK*1.28,0.)
    mark("court")
    await frames(23)
    tap(KEY_E)
    await frames(135)
    check(people.speaker and people.speaker.actor==court.actors[4],"court dialogue")
    if people.speaker: tap(KEY_ESCAPE)
    await frames(23)
    mark("end")
    q.actor.position=lane+Vector3.RIGHT*1.54
    q.yaw=PI*.5
    await approach(lane,-PI*.5)
    mark("shoulder")
    await frames(23)
    await approach_on_foot(false)
    await frames(144)
    key(KEY_S,true)
    await frames(35)
    key(KEY_S,false)
    await frames(16)
    await approach_on_foot(true)
    await frames(72)
    check(voices.cue=="again" and voices.can_apologize(q.actor),"second complaint")
    tap(KEY_T)
    await frames(84)
    check(voices.cue=="sorry","apology")
    await frames(124)
    mark("end")
    player.actions.reset_session()
    q.actor.position=home
    q.yaw=q.data.yaw
    player.camera_distance=4.1
    bike=rides.fleet.filter(func(b):return b.extra and b.electric)[0]
    await restart()
    var victim=people.crowd[0]
    victim.actor.position=lane+Vector3.RIGHT*2.72
    q.actor.position=lane+Vector3(3.9,0.,2.8)
    player.yaw=-PI*.5+.57
    rides.camera_free=8.
    await frames(17)
    mark("bicycle")
    await frames(19)
    await hit(12.)
    await frames(27)
    check(voices.cue=="crash","heavy collision")
    await frames(142)
    check(voices.cue=="watch","witness")
    await frames(136)
    mark("end")
    print("ENCOUNTER PREVIEW checks=",checks," failed=",failures)
    quit(int(failures>0))

func approach_on_foot(fast: bool) -> void:
    var n: int=rides.reactions.person_hits
    if fast: key(KEY_SHIFT,true)
    key(KEY_W,true)
    for i in 84:
        await physics_frame
        if rides.reactions.person_hits!=n: break
    key(KEY_W,false)
    if fast: key(KEY_SHIFT,false)
    print("HIT ",Engine.get_physics_frames()-zero," ",voices.cue," ",voices.caption)
    check(rides.reactions.person_hits==n+1,"single pedestrian impact")
