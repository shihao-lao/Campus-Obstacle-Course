extends Camera3D

const Atlas = preload("res://scripts/world/campus_atlas.gd")
# Stop, eye height, yaw, pitch, vertical FOV and dolly length in metres.
const VIEWS := [
    [0,1.62,2.36,.045,48.,2.3],
    [3,3.3,-.46,.305,55.,3.5],
    [2,2.15,-1.78,.068,49.,2.1],
    [7,2.18,1.16,.16,52.,1.5],
]
const DURATION := 16.
const FADE := .55
var index := 0
var elapsed := 0.
var pending := -1
var veil: ColorRect
var manual_fade := 0.

func start(shade: ColorRect) -> void:
    veil=shade
    pending=-1
    elapsed=0.
    index=0
    pose()
    make_current()
    set_process(true)

func stop() -> void:
    set_process(false)
    if veil: veil.color.a=0.

func step(direction: int) -> void:
    if pending>=0 or elapsed<FADE: return
    pending=posmod(index+direction,VIEWS.size())
    manual_fade=0.

func caption() -> String:
    return Atlas.STOPS[VIEWS[index][0]][0]

func pose() -> void:
    var v: Array=VIEWS[index]
    rotation=Vector3(v[3],v[2],0.)
    fov=v[4]
    var origin: Vector3=Atlas.STOPS[v[0]][2]
    var along := -basis.z.slide(Vector3.UP).normalized()
    position=origin+Vector3.UP*v[1]+along*v[5]*(elapsed/DURATION)

func _process(delta: float) -> void:
    if not veil: return
    elapsed+=delta
    if pending>=0: manual_fade+=delta
    if elapsed>=DURATION or (pending>=0 and manual_fade>=FADE):
        index=pending if pending>=0 else (index+1)%VIEWS.size()
        pending=-1
        elapsed=0.
    var out_time:=maxf(elapsed-DURATION+FADE,manual_fade if pending>=0 else 0.)
    veil.color.a=smoothstep(0.,FADE,maxf(FADE-elapsed,out_time))
    pose()

