extends MeshInstance3D

# Coordinates in the v1190 court frame. The v1196/1197 goals face inward
# from z = +/-14. Board front 1.195 m, ring centre 1.575 m from baseline.
const FLOOR := .035
const R := .12
const G := 9.81
const RIM := Vector3(0,3.04,12.425)
const RING_RADIUS := .226
const BOARD := Vector3(.9,.525,.035)
enum State { DRIBBLE, PASS, FLIGHT, LOOSE }
var state := State.DRIBBLE
var owner_id := 0
var receiver := -1
var velocity := Vector3.ZERO
var flight := 0.
var scored := false
var last_thrower := -1
var points := 0
var beat := 0.
var period := .55
var impact_speed := 0.
var board_speed := 0.
var rim_speed := 0.
var touched_rim := false

func _ready() -> void:
    var shell := SphereMesh.new()
    shell.radius = R
    shell.height = 2.*R
    shell.radial_segments = 24
    shell.rings = 12
    var leather := StandardMaterial3D.new()
    leather.albedo_color = Color("e56821")
    leather.roughness = .83
    shell.material = leather
    mesh = shell
    var seam := TorusMesh.new()
    seam.inner_radius = R-.004
    seam.outer_radius = R+.001
    seam.rings = 32
    seam.ring_segments = 6
    var rubber := StandardMaterial3D.new()
    rubber.albedo_color = Color("301d16")
    seam.material = rubber
    for axis in [Vector3.ZERO,Vector3.RIGHT,Vector3.FORWARD]:
        var band := MeshInstance3D.new()
        band.mesh = seam
        band.rotation = axis*PI*.5
        add_child(band)

func take(id: int) -> void:
    owner_id = id
    receiver = -1
    state = State.DRIBBLE
    beat = .5
    period = randf_range(.46,.64)
    velocity = Vector3.ZERO

func bounce_hand(dt: float, palm: Vector3, speed: float) -> void:
    beat = fmod(beat+dt*(1.+speed*.083)/period,1.)
    position = palm
    position.y = lerpf(FLOOR+R,palm.y,4.*beat*(1.-beat))
    rotation.x += dt*speed*2.

func launch(target: Vector3, duration: float, to_id := -1) -> void:
    last_thrower = owner_id
    owner_id = -1
    receiver = to_id
    state = State.PASS if to_id >= 0 else State.FLIGHT
    flight = duration
    scored = false
    touched_rim = false
    velocity = (target-position)/duration + Vector3.UP*(G*duration*.5)

func impact(delta: Vector3, radius: float, restitution: float) -> float:
    var distance := delta.length()
    if distance >= radius or distance < .00001: return 0.
    var normal := delta/distance
    position += normal*(radius-distance)
    var speed := velocity.dot(normal)
    if speed < 0.:
        velocity -= normal*((1.+restitution)*speed)
    return maxf(0.,-speed)

# Substep the sphere so even long throws cannot tunnel through rim or glass.
# Only a downward crossing through the opening before first floor contact counts.
func advance(dt: float) -> bool:
    impact_speed = 0.
    board_speed = 0.
    rim_speed = 0.
    var goal := false
    flight -= dt
    rotation.x -= dt*minf(6.,velocity.length()*2.)
    var steps := maxi(1,ceili(velocity.length()*dt/.045))
    var h := dt/steps
    for i in steps:
        var before := position
        position += velocity*h - Vector3.UP*(.5*G*h*h)
        velocity.y -= G*h
        if absf(position.z)>12. and position.y>2.7:
            var side := signf(position.z)
            var board := position-Vector3(0,3.425,12.84*side)
            board_speed = maxf(board_speed,impact(board-board.clamp(-BOARD,BOARD),R,.72))
            var near_ring := position-Vector3(0,RIM.y,RIM.z*side)
            var radial := Vector3(near_ring.x,0,near_ring.z)
            if radial.length_squared()>.000001:
                rim_speed = maxf(rim_speed,impact(near_ring-radial.normalized()*RING_RADIUS,R+.015,.64))
                if rim_speed>.01: touched_rim = true
            if state==State.FLIGHT and not scored and before.y>RIM.y and position.y<=RIM.y:
                var cross_point := before.lerp(position,(before.y-RIM.y)/(before.y-position.y))
                if cross_point.distance_to(Vector3(0,RIM.y,RIM.z*side)) < RING_RADIUS-R:
                    goal = true
                    scored = true
                    velocity.x *= .36
                    velocity.z *= .36
        if position.y <= FLOOR+R:
            position.y = FLOOR+R
            impact_speed = maxf(impact_speed,-velocity.y)
            velocity.y = -velocity.y*.71 if velocity.y < -.55 else 0.
            var drag := .82 if velocity.y>0. else exp(-3.*h)
            velocity.x *= drag
            velocity.z *= drag
            state = State.LOOSE
            receiver = -1
    return goal
