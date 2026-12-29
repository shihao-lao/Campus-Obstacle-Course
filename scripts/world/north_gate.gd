extends Node3D

# The two middle H14 gate leaves already have pivots on their jambs.
# Let both open toward the campus before a sprint reaches the threshold.
const SWING:=deg_to_rad(88.0)
const OPEN_SECONDS:=.78
const CLOSE_SECONDS:=1.42
const HOLD_SECONDS:=1.65
@onready var player:=get_node_or_null("../Explorer") as CharacterBody3D
@onready var east:AnimatableBody3D=$Gate/EastHinge
@onready var west:AnimatableBody3D=$Gate/WestHinge
var shut_east:Basis
var shut_west:Basis
var center:Vector3
var side:Vector3
var inward:Vector3
var progress:=0.
var hold:=0.


func _ready() -> void:
    shut_east=east.basis
    shut_west=west.basis
    center=(east.global_position+west.global_position)*.5
    side=east.global_position.direction_to(west.global_position)
    inward=Vector3.UP.cross(side)
    if not player: set_physics_process(false)


func _physics_process(dt: float) -> void:
    if player.frozen: return
    var offset:=player.global_position-center
    var depth:=offset.dot(inward)
    # Keep the whole swing area, including the player's camera side, clear.
    if absf(offset.dot(side))<4.2 and depth>-6.6 and depth<8.6:
        hold=HOLD_SECONDS
    else:
        hold=maxf(0.,hold-dt)
    var before:=progress
    if hold>0.: progress=minf(1.,progress+dt/OPEN_SECONDS)
    else: progress=maxf(0.,progress-dt/CLOSE_SECONDS)
    if is_equal_approx(progress,before): return
    var angle:=SWING*smoothstep(0.,1.,progress)
    east.basis=Basis(Vector3.UP,angle)*shut_east
    west.basis=Basis(Vector3.UP,-angle)*shut_west
