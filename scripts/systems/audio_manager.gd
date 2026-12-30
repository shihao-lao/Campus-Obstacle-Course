extends Node

const CourtSounds = preload("res://scripts/basketball/court_sounds.gd")
# Fixed-step video capture can place these same samples on the game clock.
signal court_sample(clip: AudioStreamWAV, volume: float, pitch: float)
var court_voices := {}
var ride := preload("res://scripts/systems/ride_sound.gd").new()
var music := AudioStreamPlayer.new()
var wind := AudioStreamPlayer.new()
var bounce := AudioStreamPlayer.new()
var effects := AudioStreamPlayer.new()
var fade := 0.
var target := 0.
var music_level := 0.
var tones := {}
var silent := false

func _ready() -> void:
    silent=DisplayServer.get_name()=="headless" or OS.get_cmdline_user_args().has("campus-qa")
    add_child(ride)
    for voice in [music,wind,effects,bounce]: add_child(voice)
    bounce.stream=ball_sound()
    for kind in CourtSounds.LENGTHS:
        var voice := AudioStreamPlayer.new()
        voice.stream = CourtSounds.make(kind)
        court_voices[kind] = voice
        add_child(voice)
    music.stream=preload("res://assets/audio/after_class.ogg")
    wind.stream=preload("res://assets/audio/canopy.ogg")
    music.stream.loop=true
    wind.stream.loop=true
    tones={"move":chime(740.,.105),"ok":chime(987.77,.34),"back":chime(493.88,.26)}
    set_process(false)

# Small, rounded sine plucks. Build the samples once, independently of frame rate.
func chime(hz: float, seconds: float) -> AudioStreamWAV:
    var clip:=AudioStreamWAV.new()
    clip.mix_rate=24000
    clip.format=AudioStreamWAV.FORMAT_16_BITS
    var bytes:=PackedByteArray()
    bytes.resize(roundi(clip.mix_rate*seconds)*2)
    for i in bytes.size()/2:
        var t:=float(i)/clip.mix_rate
        var phase:=TAU*hz*t
        var wave:=sin(phase)+.21*sin(phase*2.002)+.12*sin(phase*1.5)
        var envelope:=smoothstep(0.,.007,t)*exp(-6.*t/seconds)*(1.-smoothstep(.86,1.,t/seconds))
        bytes.encode_s16(i*2,roundi(4200.*wave*envelope))
    clip.data=bytes
    return clip

func mix(v: Dictionary) -> void:
    var master: float=v.master*.0001
    var background: float=master if v.enabled and v.music>0 else 0.
    music_level=background*v.music
    wind.volume_linear=background*v.ambient
    effects.volume_linear=master*v.fx
    music.volume_linear=music_level*fade
    if silent or background==0. or v.ambient==0: wind.stop()
    elif not wind.playing: wind.play()
    sync_music()

func title(active: bool) -> void:
    target=1. if active else 0.
    sync_music()
    set_process(true)

func sync_music() -> void:
    if silent or music_level==0.: music.stop()
    elif target>0. and not music.playing: music.play()

func _process(delta: float) -> void:
    fade=move_toward(fade,target,delta/1.1)
    music.volume_linear=music_level*fade
    if fade==target:
        if target==0.: music.stop()
        set_process(false)

func play(which: String) -> void:
    if silent: return
    effects.stream=tones[which]
    effects.play()


func stop_all() -> void:
    silent=true
    ride.stop()
    set_process(false)
    for voice in [music,wind,effects,bounce]+court_voices.values():
        voice.stop()


# Short rubber attack followed by the lower resonance of the ball.
func ball_sound() -> AudioStreamWAV:
    var clip := AudioStreamWAV.new()
    clip.mix_rate = 24000
    clip.format = AudioStreamWAV.FORMAT_16_BITS
    var samples := PackedByteArray()
    samples.resize(9600)
    for i in 4800:
        var t := float(i)/clip.mix_rate
        var thump := sin(TAU*(98.*t+.78*(1.-exp(-85.*t))))*exp(-26.*t)
        var tap := sin(TAU*356.*t)*.45*exp(-52.*t)+sin(TAU*917.*t)*.26*exp(-138.*t)
        samples.encode_s16(2*i,roundi(8200.*(thump+tap)))
    clip.data = samples
    return clip

func dribble(distance: float, strength: float) -> void:
    if distance>18.: return
    emit_sample(bounce,strength/(1.+distance*.5),1.)

func court_hit(kind: StringName, strength: float, pitch := 1.) -> void:
    emit_sample(court_voices[kind],strength,pitch)

func emit_sample(voice: AudioStreamPlayer, strength: float, pitch: float) -> void:
    if strength<=.0: return
    court_sample.emit(voice.stream,strength,pitch)
    if silent: return
    voice.volume_linear = effects.volume_linear*strength
    voice.pitch_scale = pitch
    voice.play()
