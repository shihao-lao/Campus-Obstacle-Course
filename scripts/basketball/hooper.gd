extends RefCounted

# Match coordinates: +x screen right, +y toward the basket. No skeleton state here.
var id: int
var team: int
var role: int
var pos := Vector2.ZERO
var velocity := Vector2.ZERO
var target := Vector2.ZERO
var face := Vector2.DOWN
var stamina := 1.
var hand := 1.
var beat := .5
var cross_time := 0.
var task := &"space"
var move := &"idle"
var age := 0.
var duration := 0.
var cooldown := 0.
var last_speed := 0.
var think := 0.
var cut := 0.
var intent := 0.
var assigned := -1
var receiver := -1
var jump_start := 0.
var jump_span := 0.
var jump_height := 0.
var height := 0.
var vertical := 0.
var windup := 0.
var shot := {}
var released := false
var timing := -1.
var recovery := 0.
var contact_time := 0.
var contact_side := 0.
var contact_force := 0.
var contact_front := 0.
var catch_time := 0.
var gather_from := Vector3.ZERO
var crossing_from := .0
var hand_point := Vector3.ZERO
var contested := false
var hits := 0
var points := 0
var assists := 0
var rebounds := 0
var steals := 0
var blocks := 0
var attempts := 0
var speed := 0.

func _init(number: int) -> void:
    id = number
    team = int(id>=3)
    role = id%3
    hand = -1. if role==1 else 1.

# Visual impulse only. Keep the existing game clock for shot stability.
func absorb(normal: Vector2, closing: float, planted: bool, seconds: float) -> void:
    contact_time = seconds
    contact_force = lerpf(.22,1.,smoothstep(.42,5.8,closing))*(.53 if planted else 1.)
    contact_side = face.cross(normal)
    contact_front = -face.dot(normal)

func start(kind: StringName, length: float) -> void:
    move = kind
    age = 0.
    duration = length
    jump_span = 0.
    jump_height = 0.
    jump_start = 0.
    released = false
    timing = -1.
    contested = false
    receiver = -1
    height = 0.
    vertical = 0.
    windup = 0.

func leap(delay: float, span: float, peak: float) -> void:
    jump_start = delay
    jump_span = span
    jump_height = peak*(.8+.2*stamina)

func update(dt: float) -> void:
    age += dt
    catch_time = maxf(0.,catch_time-dt)
    cooldown = maxf(0.,cooldown-dt)
    contact_time = maxf(0.,contact_time-dt)
    recovery = maxf(0.,recovery-dt)
    cross_time = maxf(0.,cross_time-dt)
    think -= dt
    cut -= dt
    intent -= dt
    if jump_span>0.:
        var t := clampf((age-jump_start)/jump_span,0.,1.)
        height = 4.*jump_height*t*(1.-t)
        vertical = 4.*jump_height*(1.-2.*t)/jump_span if height>0. else 0.
        var landing := age-jump_start-jump_span
        var dip := sin(PI*clampf(age/maxf(.01,jump_start),0.,1.))
        windup = dip*.105 + sin(PI*clampf(landing/.21,0.,1.))*.115
    if move!=&"idle" and age>=duration:
        start(&"idle",0.)

func can_act() -> bool:
    return move==&"idle" and recovery<=0.

func change_hand() -> void:
    if cross_time>0. or not can_act(): return
    hand = -hand
    cross_time = .34
    crossing_from = beat
    stamina = maxf(0.,stamina-.018)

func dribble_side() -> float:
    return hand*(1.-2.*smoothstep(.02,.32,cross_time))

func jump_defense(kind: StringName) -> void:
    if not can_act() or cooldown>0.: return
    start(kind,.83)
    leap(.125,.49,.48 if kind==&"block" else .43)
    stamina = maxf(0.,stamina-.068)
    cooldown = .93
