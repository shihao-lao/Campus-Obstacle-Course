extends AudioStreamPlayer3D

# One spatial voice for an encounter. Duration and subtitles use the same
# physics clock even with muted effects or in the headless test runner.
const Config = preload("res://scripts/world/campus_config.gd")
const LINES := {
    "startle": ["哎，慢点儿！","哎，吓我一跳！"],
    "near": ["看着点儿，前面有人！","小心，前面有人！"],
    "touch": ["哎，怎么啦？","诶，借过一下。"],
    "brush": ["哎，走路看着点儿。","哎呀，碰到我了。"],
    "bump": ["哎哟！跑这么快干嘛呀？","哎哟！你看着点儿啊！"],
    "rush": ["赶着上课也别撞人啊！","着什么急呀，慢点儿！"],
    "bike": ["哎，同学，骑慢点儿！","哎，这儿人多，骑慢点儿！"],
    "crash": ["哎哟！你怎么骑的车啊！","哎呀！你倒是刹车啊！"],
    "again": ["怎么又是你啊？","你怎么又撞我呀！"],
    "enough": ["嘿！你是故意的吧？","哎，你有完没完啊？"],
    "watch": ["同学，你没事儿吧？","哎，同学，没事吧？"],
    "sorry": ["没事儿，下次慢点就行。","没关系，你小心点。"],
    "hello": ["嘿，刚下课啊？","嗨，你也在这儿啊！"],
    "court": ["来啊，一起打两球！","嗨，一起打球吗？"]
}
@onready var actions = get_parent()
@onready var sound = $"../../Sound"
var clips := {}
var speaker: Node3D
var cue := ""
var caption := ""
var badge := ""
var remaining := 0.
var elapsed := 0.
var memory := {}
var witness: Node3D
var apology: Node3D
var last_miss := 0.
var spoken := 0

func _ready() -> void:
    unit_size = 5.
    max_distance = 22.
    max_db = -3.
    panning_strength = .8
    for word in LINES:
        clips[word] = [load("res://assets/audio/campus/m_%s.ogg"%word),
            load("res://assets/audio/campus/f_%s.ogg"%word)]

func say(actor: Node3D, word: String, delay:=0.) -> void:
    quiet()
    speaker = actor
    cue = word
    badge = actor.get_meta("campus_name","同学")
    var index := int(badge in Config.FEMALE_VOICES)
    caption = LINES[word][index]
    stream = clips[word][index]
    remaining = maxf(2.12,stream.get_length()+.30)+delay
    elapsed = -delay
    spoken += 1
    follow_actor()
    if delay==0. and not sound.silent: play()
    actions.hud.queue_redraw()

func follow_actor() -> void:
    global_position = speaker.global_position+Vector3.UP*1.48
    volume_linear = sound.effects.volume_linear*.92

func quiet() -> void:
    stop()
    if is_instance_valid(speaker): speaker.speaking = false
    speaker = null
    witness = null
    apology = null
    remaining = 0.
    cue = ""
    caption = ""
    badge = ""

func reset() -> void:
    quiet()
    last_miss = 0.
    memory.clear()

func near_miss(actor: Node3D, riding: bool) -> void:
    if last_miss>0. or speaker or memory.has(actor): return
    last_miss = 4.
    say(actor,"near" if riding else "startle")

func struck(actor: Node3D, force: float, riding: bool, fell: bool) -> void:
    var count := 1
    if memory.has(actor):
        var previous: Dictionary = memory[actor]
        # The same contact can last many ticks in a narrow doorway.
        if previous.left>Config.REPEAT_WINDOW-Config.REPLY_GAP and not fell: return
        count = previous.count+1
    memory[actor] = {"left":Config.REPEAT_WINDOW,"count":count}
    var hard := force>=Config.STAGGER_SPEED
    var response := "brush" if force>=Config.FOOT_TOUCH else "touch"
    if hard: response = "rush" if force>6. else "bump"
    if riding: response = "crash" if hard else "bike"
    if count>1: response = "again" if count%2==0 else "enough"
    if speaker and speaker!=actor and elapsed<.9 and not fell and not cue in ["startle","near"]: return
    # Separate the first syllable from the wheel impact or shoulder thump.
    say(actor,response,Config.SHOUT_DELAY if hard or riding else 0.)
    if fell: witness = find_witness(actor)

func find_witness(victim: Node3D) -> Node3D:
    var best := Config.WITNESS_RANGE
    var other: Node3D
    for q in actions.people.roster:
        if not q.enabled or q.riding or q.actor==victim or q.actor.has_meta("yielding"): continue
        var distance := victim.global_position.distance_to(q.actor.global_position)
        if distance>=best: continue
        if not actions.people.ground.open_line(victim.global_position+Vector3.UP,q.actor.global_position+Vector3.UP): continue
        other = q.actor
        best = distance
    return other

func can_apologize(actor: Node3D) -> bool:
    return actor!=null and memory.has(actor) and actor!=apology and not actions.waiting_for and actions.free_walk() and \
        actor.global_position.distance_to(actions.player.global_position)<=Config.APOLOGY_RANGE

func apologize(actor: Node3D) -> void:
    if not can_apologize(actor): return
    witness = null
    apology = actor
    if actions.player.speed<.14: actions.player.model.motion.gesture(&"talk")

func update(dt: float) -> void:
    last_miss = maxf(0.,last_miss-dt)
    if not memory.is_empty():
        for actor in memory.keys():
            memory[actor].left -= dt
            if memory[actor].left<=0. or not is_instance_valid(actor): memory.erase(actor)
    if not speaker and not apology: return
    var at: Vector3 = actions.player.global_position
    var delayed := elapsed<0.
    elapsed += dt
    remaining = maxf(0.,remaining-dt)
    if apology:
        if not actions.free_walk() or apology!=actions.talk_target or not memory.has(apology):
            apology = null
        elif (not speaker or elapsed>=stream.get_length()+Config.REPLY_PAUSE) and actions.rides.reactions.ready_to_talk(apology):
            var student := apology
            memory.erase(student)
            say(student,"sorry")
            return
    if not speaker: return
    if not is_instance_valid(speaker) or not speaker.is_visible_in_tree() or at.distance_to(speaker.global_position)>Config.RESPONSE_RANGE:
        quiet()
        return
    follow_actor()
    if elapsed<0.: return
    if delayed and not sound.silent: play()
    if remaining<=0.:
        if apology: return
        if is_instance_valid(witness) and witness.visible and not witness.has_meta("yielding") and \
                witness.global_position.distance_to(at)<Config.WITNESS_RANGE+2. and \
                actions.people.ground.open_line(witness.global_position+Vector3.UP,at+Vector3.UP):
            say(witness,"watch")
        else:
            quiet()
        return
    speaker.speaking = elapsed<stream.get_length()-.07
