extends Node

var music := AudioStreamPlayer.new()
var wind := AudioStreamPlayer.new()
var effects := AudioStreamPlayer.new()
var fade := 0.
var target := 0.
var music_level := 0.
var tones := {}
var silent := false

func _ready() -> void:
    silent=DisplayServer.get_name()=="headless" or OS.get_cmdline_user_args().has("campus-qa")
    for voice in [music,wind,effects]: add_child(voice)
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
    music_level=master*v.music if v.enabled else 0.
    wind.volume_linear=master*v.ambient
    effects.volume_linear=master*v.fx
    music.volume_linear=music_level*fade
    if not silent and not wind.playing: wind.play()

func title(active: bool) -> void:
    target=1. if active else 0.
    if not silent and active and not music.playing: music.play()
    set_process(true)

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
    set_process(false)
    for voice in [music,wind,effects]:
        voice.stop()
