extends CharacterBody3D

signal recovered
signal action_hint(message: String)
@export var walk_speed := 4.1
@export var run_speed := 8.4
@export var stroll_speed := 1.32
@export var crouch_speed := 1.05
@export var normal_walk_speed := 1.72
@export var fast_run_speed := 6.20
@export var jump_speed := 6.65
@export var look_sensitivity := 0.0022

@onready var camera: Camera3D = $Camera
@onready var model := $Avatar
var speed := 0.0
var target_yaw := 0.0
var grace := 0.0
var remaining_jump := 0.0
var yaw := 2.14
var pitch := -0.157
const NORMAL_FOV := 61.
const CAMERA_PIVOT := 1.40
const SHOULDER := .375
const DEFAULT_CAMERA_DISTANCE := 4.80
var camera_distance := DEFAULT_CAMERA_DISTANCE
var arm := DEFAULT_CAMERA_DISTANCE
var look_anchor := Vector2.ZERO
var focus_blend := 0.
var sprint_blend := 0.
var center_ray := PhysicsRayQueryParameters3D.new()
var moving := true
var aim := false
var home: Vector3
var home_yaw: float
var capture_height: float
var sweep := PhysicsShapeQueryParameters3D.new()
var jump_queued := false
var frozen := false
var invert_y := false
var strolling := false
var crouching := false
var camera_drop := 0.
var standing_height: float
const LOW_HEIGHT := 1.30
var clearance := PhysicsShapeQueryParameters3D.new()
var capsule: CapsuleShape3D
var step_hit := KinematicCollision3D.new()
var landing_hit := KinematicCollision3D.new()
var precision := false
var actions
var face_override := INF
var turn_input := 0.
var last_direction := Vector2.UP

func _ready() -> void:
    floor_snap_length = 0.28
    floor_constant_speed = true
    floor_max_angle = deg_to_rad(46.)
    safe_margin = 0.003
    var sphere := SphereShape3D.new()
    sphere.radius = 0.182
    sweep.shape = sphere
    sweep.collision_mask = 5
    center_ray.collision_mask=5
    center_ray.hit_from_inside=true
    capsule = $Body.shape.duplicate()
    $Body.shape = capsule
    standing_height = capsule.height
    var upper := CapsuleShape3D.new()
    upper.radius = capsule.radius-.002
    upper.height = standing_height-LOW_HEIGHT+upper.radius*2.
    clearance.shape = upper
    clearance.collision_mask = collision_mask
    clearance.exclude = [get_rid()]
    home = position
    home_yaw = yaw
    relocate(position, yaw)


func relocate(to: Vector3, facing: float, tilt := -0.157) -> void:
    if actions: actions.cancel()
    position = to
    velocity = Vector3.ZERO
    speed = 0.0
    yaw = facing
    target_yaw = facing
    model.rotation.y = facing
    model.motion.reset()
    turn_input=0.
    precision=false
    last_direction=Vector2.UP
    set_crouch(false)
    camera_drop = 0.
    pitch = tilt
    arm = camera_distance
    capture_height = position.y
    look_anchor=Vector2(position.x,position.z)
    focus_blend=0.
    sprint_blend=0.
    model.visible=true
    grace = 0.0
    remaining_jump = 0.0
    jump_queued = false
    aim = false
    if camera:
        camera.rotation = Vector3(pitch,yaw,0)
        camera.fov=NORMAL_FOV
        camera.position=position+Vector3.UP*CAMERA_PIVOT+camera.basis.z*arm+camera.basis.x*SHOULDER
        camera.reset_physics_interpolation()
    reset_physics_interpolation()


func recover() -> void:
    relocate(home,home_yaw)
    recovered.emit()


func _unhandled_input(event: InputEvent) -> void:
    if frozen or not moving: return
    # Allow synthetic input in the display-free test runner. On a desktop only the
    # captured cursor may rotate the view, even while the window is gaining focus.
    if event is InputEventMouseMotion and (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or DisplayServer.get_name()=="headless"):
        var step: Vector2 = event.screen_relative * look_sensitivity * (0.62 if aim else 1.0)
        yaw = wrapf(yaw-step.x, -PI, PI)
        pitch = clampf(pitch+(step.y if invert_y else -step.y), -1.16, 0.91)
    elif event is InputEventMouseButton:
        if event.button_index == MOUSE_BUTTON_RIGHT:
            aim = event.pressed
        elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
            camera_distance = clampf(camera_distance+(0.44 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -0.44),1.42,6.4)
    elif event is InputEventKey and event.pressed and not event.echo:
        var code: int = event.physical_keycode if event.physical_keycode else event.keycode
        match code:
            KEY_E:
                if actions: actions.requested=true
            KEY_SPACE: jump_queued = true
            KEY_Z:
                strolling = not strolling
                action_hint.emit("慢走已开启    Z 恢复慢跑" if strolling else "已恢复慢跑")
            KEY_G, KEY_T:
                if is_on_floor() and speed<.14 and not crouching:
                    model.motion.gesture(&"dance" if code==KEY_G else &"talk")
                else:
                    action_hint.emit("站稳后再做手势或跳舞")


func set_crouch(value: bool) -> void:
    if crouching == value: return
    crouching = value
    capsule.height = LOW_HEIGHT if value else standing_height
    $Body.position.y = capsule.height*.5


func can_stand() -> bool:
    var center: Vector3 = global_position + Vector3.UP*(standing_height-clearance.shape.height*.5)
    clearance.transform = Transform3D(Basis.IDENTITY,center)
    return get_world_3d().direct_space_state.intersect_shape(clearance,1).is_empty()


func _physics_process(dt: float) -> void:
    if frozen: return
    if position.y < -3.0 or absf(position.x)>485 or absf(position.z)>630:
        recover()
    if actions and actions.tick(dt):
        follow(dt)
        return
    var wish := Vector2.ZERO
    var sprint := false
    precision=false
    turn_input=0.
    if moving:
        wish = Vector2(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),
                       float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)))
        sprint = Input.is_key_pressed(KEY_SHIFT)
        precision = Input.is_physical_key_pressed(KEY_X)
        turn_input = float(Input.is_physical_key_pressed(KEY_LEFT))-float(Input.is_physical_key_pressed(KEY_RIGHT))
    var want_low := moving and Input.is_key_pressed(KEY_CTRL) and is_on_floor() and not jump_queued
    if want_low: set_crouch(true)
    elif crouching and can_stand(): set_crouch(false)
    travel(wish, sprint, jump_queued and not crouching, dt)
    jump_queued = false
    follow(dt)


func travel(axes: Vector2, sprint: bool, jump: bool, dt: float) -> void:
    var ground := is_on_floor()
    grace = 0.104 if ground else maxf(0., grace-dt)
    remaining_jump = 0.13 if jump else maxf(0., remaining_jump-dt)
    if grace>0 and remaining_jump>0:
        velocity.y = jump_speed
        remaining_jump = 0.
        grace = 0.
    else:
        velocity.y = maxf(velocity.y-20.8*dt,-46.0)
    var pace := stroll_speed if strolling else walk_speed
    if precision: pace = .82 if strolling else normal_walk_speed
    if sprint: pace = fast_run_speed if precision else run_speed
    if aim and (axes.y>0. or absf(axes.x)>.001):
        pace=minf(pace,2.35 if axes.y>0. else 2.66)
    if crouching: pace = crouch_speed
    var wish := axes.limit_length().rotated(-yaw)*pace
    var horizontal := Vector2(velocity.x,velocity.z)
    # Acceleration, braking and counter-steering are independent. Preserve
    # momentum through reversals and give airborne movement less authority.
    var accel := 28.0
    if wish.is_zero_approx(): accel=35.8
    elif horizontal.dot(wish)<0.: accel=33.
    elif horizontal.length_squared()>pace*pace: accel=31.
    elif axes.length_squared()>0. and pace<2.: accel=13.8
    if not ground: accel=12.4
    horizontal=horizontal.move_toward(wish,accel*dt)
    velocity.x = horizontal.x
    velocity.z = horizontal.y
    # A first crouched step accelerates to only 0.23 m/s. It must still
    # test the kerb when the previous slide cleared horizontal velocity.
    if ground and velocity.y<=0 and horizontal.length_squared()>.0001:
        step_over(Vector3(horizontal.x,0,horizontal.y)*dt)
    var before := position
    move_and_slide()
    speed = Vector2(velocity.x,velocity.z).length()
    var displacement := Vector2(position.x-before.x,position.z-before.z)
    var actual := displacement.length()/dt
    if is_finite(face_override):
        target_yaw=face_override
    elif aim:
        target_yaw=yaw
    elif speed>.18 and actual>.1:
        target_yaw=atan2(-velocity.x,-velocity.z)
    elif absf(turn_input)>.01:
        target_yaw=wrapf(target_yaw+turn_input*3.05*dt,-PI,PI)
    if actual>.1 and aim:
        var relative := displacement.normalized().rotated(yaw)
        last_direction=last_direction.lerp(relative,1.-exp(-dt*26.))
    elif not aim or speed<.08:
        last_direction=Vector2.UP
    model.motion.direction=last_direction.normalized() if last_direction.length()>.05 else Vector2.UP
    var floor_distance := INF
    if not is_on_floor() and velocity.y< -1.65:
        # Anticipate contact on a lower ledge just as on a level jump.
        if test_move(global_transform, Vector3.DOWN*.85, landing_hit, .002) and landing_hit.get_normal().y>.69:
            floor_distance = absf(landing_hit.get_travel().y)
    model.pose(minf(speed,actual),target_yaw,dt,is_on_floor(),velocity.y,crouching,floor_distance)


# Test the full capsule above a curb, including head clearance and the landing surface.
func step_over(motion: Vector3) -> void:
    var hit := step_hit
    var along := motion.normalized()
    # The outer arc of the capsule can hit the side of a stair when the
    # first acceleration step is only millimetres long. Probe far enough
    # for the lower hemisphere to meet the top, even from a dead stop.
    var test_step := along*maxf(.051,motion.length())
    if not test_move(global_transform,test_step,hit,.002): return
    # Two adjacent lips can produce a floor normal on the first edge
    # even while a slow step is blocked by the next one.
    var grazing := hit.get_normal().y>.93
    if grazing and motion.length()>.024: return
    var lift := Vector3.UP*.225
    if test_move(global_transform,lift): return
    var raised := global_transform.translated(lift)
    var over := along*maxf(.118,motion.length())
    if test_move(raised,over): return
    if not test_move(raised.translated(over),-lift,hit,.002): return
    if hit.get_normal().y<.695:
        # At a double kerb the first sweep can touch the second riser's
        # rounded edge. Check the tread beyond it without changing the
        # allowed step height, or skipping the sweep over either riser.
        over=along*.192
        if test_move(raised,over): return
        if not test_move(raised.translated(over),-lift,hit,.002): return
        if hit.get_normal().y<.695: return
    var rise := lift.y+hit.get_travel().y
    if grazing and rise<.056: return
    if rise>.012 and rise<.224:
        # Only raise the body. move_and_slide still owns all horizontal travel.
        position.y+=minf(rise+.003,motion.length()*1.3+.018)


func follow(dt: float) -> void:
    # Orbit stays immediate. Smooth the pivot separately so a kerb, turn
    # or landing cannot transmit a one-frame translation to the lens.
    var axis := Basis.from_euler(Vector3(pitch,yaw,0.))
    var point := Vector2(position.x,position.z)
    var rate := 26. if is_on_floor() else 21.
    look_anchor=look_anchor.lerp(point,1.-exp(-rate*dt))
    look_anchor=point+(look_anchor-point).limit_length(.21)
    capture_height=lerpf(capture_height,position.y,1.-exp(-dt*(14. if is_on_floor() else 19.)))
    camera_drop=lerpf(camera_drop,.38 if crouching else 0.,1.-exp(-dt*14.))
    focus_blend=lerpf(focus_blend,1. if aim else 0.,1.-exp(-dt*16.))
    # Widen the chase view only above jogging speed. Filter changes in speed
    # before the wall sweep so braking never snaps the camera forward.
    var rush:=smoothstep(walk_speed,run_speed,speed)
    sprint_blend=lerpf(sprint_blend,rush,1.-exp(-dt*7.5))
    var framing:=lerpf(CAMERA_PIVOT+.065*sprint_blend,1.24,focus_blend)
    var pivot:=Vector3(look_anchor.x,capture_height+framing-camera_drop,look_anchor.y)
    var pullback:=.22*sprint_blend*smoothstep(2.1,4.,camera_distance)
    var reach:=lerpf(camera_distance+pullback,minf(2.07,camera_distance),focus_blend)
    var shift:=lerpf(SHOULDER,.47,focus_blend)
    var ideal:=axis.z*reach+axis.x*shift

    # Sweep the near-plane volume including the lateral shoulder offset.
    # A line cast also handles a sphere starting against a low doorway.
    sweep.transform=Transform3D(Basis.IDENTITY,pivot)
    sweep.motion=ideal
    var space:=get_world_3d().direct_space_state
    var result:=space.cast_motion(sweep)
    var limit:=ideal.length()*result[0]
    center_ray.from=pivot
    center_ray.to=pivot+ideal
    var wall:=space.intersect_ray(center_ray)
    if wall: limit=minf(limit,pivot.distance_to(wall.position)-.16)
    limit=maxf(0.,limit-.032)
    # Obstacles take priority immediately. Free space is taken up gradually.
    arm=minf(limit,lerpf(arm,limit,1.-exp(-dt*12.5)))
    camera.global_position=pivot+ideal.normalized()*arm
    camera.global_basis=axis
    var wide:=NORMAL_FOV+4.0*sprint_blend
    camera.fov=lerpf(camera.fov,lerpf(wide,46.,focus_blend),1.-exp(-dt*8.5))
    # Hide only when the lens is inside the player's shoulder.
    model.visible=arm>.49
