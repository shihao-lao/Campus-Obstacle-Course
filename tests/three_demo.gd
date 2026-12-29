extends "sports_interactions.gd"

# Fixed 60 Hz input regression and optional 30 fps unedited game recording.
# No write access to the score, the ball, a player pose or the AI controller.
const Playback = preload("three_replay.gd")
var replay := Playback.new()
var view
var sim
var frame := 0
var live := 0
var missing := [0,0,0]
var close_missing := [0,0,0]
var covered := [0,0,0]
var min_y := Vector3(999.,999.,999.)
var max_y := Vector3.ZERO
var audio := []
var record := false
var sequence := 0
var overlay := Control.new()
var seed_id := 122
var resizing := Vector2i(1280,720)
var frame_path := ""
var previous_shot := -1
var previous_event := -1

func capture_sound(sample: AudioStreamWAV, gain: float, pitch: float) -> void:
    if record: audio.append([frame*400,sample,gain,pitch])

func bake_audio() -> void:
    var soundtrack := AudioStreamWAV.new()
    soundtrack.mix_rate = 24000
    soundtrack.format = AudioStreamWAV.FORMAT_16_BITS
    var bytes := PackedByteArray()
    var samples := sequence*800
    bytes.resize(samples*2)
    bytes.fill(0)
    for cue in audio:
        var raw: PackedByteArray = cue[1].data
        var length := floori(raw.size()/(2.*cue[3]))
        for i in mini(length,samples-cue[0]):
            var at: int = (cue[0]+i)*2
            var previous := bytes.decode_s16(at)
            var value := raw.decode_s16(2*floori(i*cue[3]))
            bytes.encode_s16(at,clampi(previous+roundi(value*cue[2]*1.35),-32768,32767))
    soundtrack.data = bytes
    check(soundtrack.save_to_wav(frame_path+"/court.wav")==OK,"saved court sounds")
    print("audio ",audio.size()," hits, video ",sequence," frames")

func draw_keys() -> void:
    var dark := Color("0a1420f1")
    var ink := Color("e0ff71")
    var at := Vector2(21,69)
    var line := replay.hint if replay.timer>0 else ""
    var moving := ""
    for code in [KEY_W,KEY_A,KEY_S,KEY_D]:
        if replay.active_keys.has(code): moving += OS.get_keycode_string(code)
    if replay.active_keys.has(KEY_SHIFT): moving = "Shift  "+moving
    if replay.active_keys.has(KEY_CTRL): moving = "Ctrl  "+moving
    if line.is_empty(): line = moving
    if line.is_empty() or sim.phase!=sim.Phase.LIVE: line = "三号场   /   3V3"
    overlay.draw_rect(Rect2(at,Vector2(171,57)),dark)
    overlay.draw_rect(Rect2(at,Vector2(4,57)),ink)
    overlay.draw_string(game.hud.bold,at+Vector2(13,20),"实机演示    /    按键回放",HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color("aec6dc"))
    overlay.draw_string(game.hud.bold,at+Vector2(13,44),line,HORIZONTAL_ALIGNMENT_LEFT,-1,16,ink)

func save_frame() -> void:
    overlay.queue_redraw()
    await RenderingServer.frame_post_draw
    var result := root.get_texture().get_image().save_jpg(frame_path+"/%05d.jpg"%sequence,.942)
    if result!=OK:
        printerr("Error writing frame ",sequence)
        quit(2)
    sequence += 1

func measure() -> void:
    if sim.phase!=sim.Phase.LIVE: return
    live += 1
    var p = sim.roster[sim.controlled]
    var subject := [sim.ball.global_position,view.actors[sim.controlled].global_position,
        view.to_global(sim.Ball.RIM)]
    var misses := close_missing if view.close_up else missing
    if DisplayServer.get_name()!="headless":
        for i in 3:
            var xy: Vector2 = view.camera.unproject_position(subject[i])
            min_y[i] = minf(min_y[i],xy.y)
            max_y[i] = maxf(max_y[i],xy.y)
            if not Rect2(13,9,1254,690).has_point(xy): misses[i] += 1
            if Rect2(405,8,470,85).has_point(xy) or xy.y>650: covered[i] += 1
    if previous_shot!=int(sim.stats.get("shots",0)):
        previous_shot = sim.stats.get("shots",0)
        if previous_shot>0: print(frame," shot ",sim.last_shot.kind,"  ",sim.last_shot.text,"  #",sim.last_shot.id)
    if sim.ball.owner_id==sim.controlled and p.move==&"shoot":
        check(p.timing<0. or p.timing<=p.shot.ideal+.22,"release time")

func run() -> void:
    var args := OS.get_cmdline_user_args()
    if not "campus-qa" in args:
        quit(2)
        return
    root.unfocusable = true
    root.position = Vector2i(-5100,-4200)
    root.borderless = true
    for arg in args:
        if arg.begins_with("seed="): seed_id = int(arg.get_slice("=",1))
        if arg.begins_with("out="):
            frame_path = arg.trim_prefix("out=")
            record = DisplayServer.get_name()!="headless"
    root.size = resizing
    if record: DirAccess.make_dir_recursive_absolute(frame_path)
    game = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
    root.add_child(game)
    current_scene = game
    player = game.player
    sports = player.actions.sports
    view = player.actions.court.league
    sim = view.game
    await frames(24)
    await arrive(2)
    tap(KEY_V)
    await frames(19)
    check(view.active,"lobby")
    tap(KEY_LEFT)
    game.sound.court_sample.connect(capture_sound)
    if record:
        game.hud.add_child(overlay)
        overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
        overlay.draw.connect(draw_keys)
    else: overlay.free()
    for i in 90:
        if record and i%2==0: await save_frame()
        await physics_frame
        frame += 1
    sim.rng.seed = seed_id
    tap(KEY_ENTER)
    var end := 0
    for i in 10800:
        if i in [471,785,1215,1560,3160,3756]: tap(KEY_F)
        replay.plan(sim)
        for action in replay.inputs: key(action[0],action[1])
        if record and frame%2==0: await save_frame()
        await physics_frame
        frame += 1
        measure()
        if previous_event!=sim.event_id:
            print(frame," ",sim.last_event," ",sim.score)
            previous_event = sim.event_id
        if sim.phase==sim.Phase.FINAL:
            end += 1
            if end>=164: break
    check(end>=164 and sim.rules.result(sim.score,sim.elapsed),"complete by keys")
    check(not sim.auto_play and sim.rules.target==7,"human slot active")
    for action in [KEY_D,KEY_W,KEY_SPACE,KEY_R,KEY_C,KEY_E,KEY_SHIFT]:
        check(replay.log_actions.get(action,0)>0,"key "+str(action))
    print("INPUTS ",replay.log_actions)
    print("SIM ",sim.score,"  ",sim.stats)
    if DisplayServer.get_name()!="headless":
        print("CAMERA wide ",missing," close ",close_missing," of ",live)
        print("OBSTRUCTION ",covered," Y ",min_y," .. ",max_y)
        check(missing==[0,0,0] and close_missing==[0,0,0],"subjects in frame")
        check(covered==[0,0,0],"scoreboard and footer clear")
    if record: bake_audio()
    print("DEMO ",seed_id," checks ",checks," failures ",failures," total frames ",frame)
    quit(int(failures>0))
