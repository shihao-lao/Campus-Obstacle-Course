extends RefCounted

# The same sweep that guards ordinary riding also limits rebound. The handlebar
# reacts first, then the trunk, then the delayed counter-steer and planted foot.
const Config = preload("res://scripts/world/campus_config.gd")
var normal := Vector3.ZERO
var strength := 0.
var side := 1.
var age := 0.
var yaw_rate := 0.
var recoil := 0.
var glide := 0.
var bar := 0.
var lean := 0.
var load := 0.
var shoulder := 0.
var foot := 1.
var pinned := false

func reset() -> void:
    normal = Vector3.ZERO
    strength = 0.
    age = 0.
    yaw_rate = 0.
    recoil = 0.
    glide = 0.
    bar = 0.
    lean = 0.
    load = 0.
    shoulder = 0.
    foot = 1.
    pinned = false

func hit(outward: Vector3, force: float, sign_x: float, direction: float, grazing: bool, fixed: bool) -> void:
    normal = outward
    side = sign_x
    age = 0.
    strength = clampf((force+.35)/6.8,.1,1.)
    recoil = (.34+1.68*strength)*(.46 if grazing else 1.)
    yaw_rate = -side*direction*((2.25 if grazing else 1.37)*strength+.32)
    glide = .34 if grazing else 0.
    pinned = fixed and not grazing

func advance(rides, dt: float) -> void:
    if strength<=0.: return
    age += dt
    var bike = rides.current
    var axis := Basis(Vector3.UP,bike.heading)
    if recoil>.016:
        var step := normal*(recoil*dt)
        var at: Vector3 = rides.ground.floor_at(bike.at+step)
        var frame := Transform3D(axis,bike.at+Vector3.UP*1.02)
        if at.is_finite() and not rides.occupied(at) and rides.ground.fits(rides.footprint,frame,at-bike.at):
            bike.at = at
            bike.checkpoint()
        else:
            recoil = 0.
    recoil *= exp(-dt*11.)
    glide = maxf(0.,glide-dt)
    yaw_rate *= exp(-dt*9.)
    var weight := strength*exp(-age*6.3)
    bar = side*weight*sin(29.*age)*.41
    lean = side*weight*sin(16.*age)*.36
    load = strength*smoothstep(.0,.088,age)*(1.-smoothstep(.09,.41,age))
    shoulder = side*strength*sin(15.*age)*smoothstep(.0,.09,age)*exp(-age*4.5)
    if age>.94:
        strength = 0.
        yaw_rate = 0.
        bar = 0.
        lean = 0.
        shoulder = 0.

func locked(rides, input: float) -> bool:
    if not pinned: return false
    var bike = rides.current
    var axis := Basis(Vector3.UP,bike.heading)
    var forward := -axis.z*input
    if forward.dot(normal)>-.76:
        pinned = false
    elif age>.24:
        var frame := Transform3D(axis,bike.at+Vector3.UP*1.02)
        if rides.ground.fits(rides.footprint,frame,forward*.37): pinned = false
    return pinned

func path(travel: Vector3) -> Vector3:
    if glide<=0. or travel.dot(normal)>=0.: return travel
    var tangent := travel.slide(normal)
    if tangent.length_squared()<.23: return travel
    return travel.lerp(tangent.normalized(),smoothstep(.0,.14,glide)).normalized()
