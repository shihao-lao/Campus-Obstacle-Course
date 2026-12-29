extends Node

# Original synthesized 24 kHz sounds. Harmonics are integer cycles in the
# one-second transport loops. No external samples or global RNG changes.
var clips := {}
var roll := AudioStreamPlayer.new()
var impact := AudioStreamPlayer.new()
var mode := &""

func _ready() -> void:
    add_child(roll)
    add_child(impact)
    for key in [&"chain",&"motor",&"coast",&"brake",&"start",&"scrape",&"tap",&"crash",&"fall"]:
        clips[key] = make(key)

func make(kind: StringName) -> AudioStreamWAV:
    var clip := AudioStreamWAV.new()
    clip.format = AudioStreamWAV.FORMAT_16_BITS
    clip.mix_rate = 24000
    var looped := kind in [&"chain",&"motor",&"coast",&"brake"]
    var n := clip.mix_rate if looped else 11200
    var data := PackedByteArray()
    data.resize(n*2)
    var rng := RandomNumberGenerator.new()
    rng.seed = 736
    var noise := 0.
    for i in n:
        var t := float(i)/clip.mix_rate
        var x := t*TAU
        var white := rng.randf_range(-1.,1.)
        noise = lerpf(noise,white,.18)
        var v := 0.
        match kind:
            &"chain": v = (white*.34+sin(1150.*x)*.32)*exp(-fmod(t*21.,1.)*9.)+noise*.28
            &"motor": v = sin(143.*x+sin(4.*x)*.35)*.22+sin(428.*x)*.09+noise*.25
            &"coast": v = noise*.44+white*.22*exp(-fmod(t*32.,1.)*10.)
            &"brake": v = noise*.69+.18*sin(747.*x+sin(x*11.))
            &"start": v = (sin(488.*x)+noise)*.45*exp(-24.*t)
            &"tap": v = (sin(318.*x)*.45+sin(1235.*x)*.21+noise)*exp(-21.*t)
            &"scrape": v = (white*.42+noise)*exp(-6.*t)
            &"crash": v = (sin(108.*x)*.58+white*.52)*exp(-11.*t)+sin(805.*x)*.27*exp(-7.*t)
            &"fall": v = (sin(71.*x)*.69+noise)*exp(-14.*t)
        data.encode_s16(i*2,roundi(clampf(v,-1.,1.)*28000.))
    clip.data = data
    if looped:
        clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
        clip.loop_end = n
    return clip

func hit(kind: StringName, level: float) -> void:
    if get_parent().silent: return
    impact.stream = clips[kind]
    impact.volume_linear = get_parent().effects.volume_linear*clampf(level,.15,.92)
    impact.pitch_scale = 1.13-.26*level
    impact.play()

func update(next: StringName, speed: float) -> void:
    if get_parent().silent: return
    if mode!=next:
        mode = next
        roll.stop()
        if not mode.is_empty():
            roll.stream = clips[mode]
            roll.play()
    roll.volume_linear = get_parent().effects.volume_linear*(.09+.32*speed)
    roll.pitch_scale = .65+speed*.96

func pause(value: bool) -> void:
    roll.stream_paused = value
    impact.stream_paused = value

func stop() -> void:
    mode = &""
    roll.stop()
    impact.stop()
