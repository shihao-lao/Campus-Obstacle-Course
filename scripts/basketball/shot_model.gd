extends RefCounted

# Relative to the first press. Gather, takeoff and release are distinct events.
const PROFILES := {
    &"inside": {"label":"篮下近投","ideal":.32,"window":.060,"load":.17,"air":.32,"lift":.14,"skill":0,"base":.94,"arc":.97},
    &"layup": {"label":"突破上篮","ideal":.55,"window":.092,"load":.32,"air":.53,"lift":.48,"skill":0,"base":.94,"arc":.81},
    &"pullup": {"label":"急停跳投","ideal":.61,"window":.073,"load":.38,"air":.46,"lift":.35,"skill":1,"base":.85,"arc":.9},
    &"mid": {"label":"中距离","ideal":.5,"window":.082,"load":.27,"air":.46,"lift":.32,"skill":1,"base":.89,"arc":.91},
    &"three": {"label":"三分投篮","ideal":.71,"window":.069,"load":.46,"air":.49,"lift":.37,"skill":2,"base":.81,"arc":.98}
}
const LAYUP_RANGE := 3.65
const INSIDE := 2.42
const DRIVE_SPEED := 1.7
const PULL_UP_SPEED := 2.35
const PLANT_BRAKE := 39.
const DRIVE_COSINE := .53
const CROWD_LIMIT := .93

static func select(p, hoop: Vector2, rules, pressure := .0) -> Dictionary:
    var line: Vector2 = hoop-p.pos
    var toward: float = p.velocity.dot(line.normalized())
    var kind: StringName = &"mid"
    # Anticipate the two or three steps needed to brake. Protect the finish
    # against a closing lane by pulling up further out under heavy pressure.
    var plant: Vector2 = p.pos+p.velocity*maxf(.0,p.velocity.length()/PLANT_BRAKE-1./60.)*.5
    var forward_drive: bool = toward>DRIVE_SPEED and toward>p.velocity.length()*DRIVE_COSINE
    var lane := LAYUP_RANGE-CROWD_LIMIT*smoothstep(.26,.65,pressure)
    if rules.long_range(plant,hoop): kind = &"three"
    elif line.length()<lane and forward_drive: kind = &"layup"
    elif line.length()<INSIDE: kind = &"inside"
    elif p.velocity.length()>PULL_UP_SPEED or p.last_speed>PULL_UP_SPEED: kind = &"pullup"
    var spec: Dictionary = PROFILES[kind].duplicate()
    spec.kind = kind
    spec.distance = line.length()
    spec.angle = absf(line.normalized().x)
    spec.turn = (1.-line.normalized().dot(p.face))*.5
    spec.speed = p.velocity.length()
    spec.step = Vector2.ZERO
    spec.gather = 1.
    spec.plant = 1.
    if kind==&"layup":
        var approach := smoothstep(DRIVE_COSINE,.94,toward/spec.speed)
        var stride := smoothstep(1.55,2.82,line.length())*(1.-smoothstep(3.32,3.81,line.length()))
        spec.gather = .55*approach+.45*stride
        # Approach the near side, then carry momentum across the last step.
        # Reserve room beside the net for landing. Never backpedal into a jump.
        var offset := Vector2(.64 if p.pos.x>0. else -.64,-.74)
        var finish := (line+offset)/(float(spec.load)+float(spec.air))
        spec.step = finish.limit_length(minf(spec.speed,3.35)) if finish.dot(line)>0. else Vector2.ZERO
    elif kind==&"inside" and (line.length()<1.25 or line.y<0.):
        var offset := Vector2(.88 if p.pos.x>0. else -.88,-1.01)
        spec.step = (line+offset).limit_length(1.1)*3.45
        spec.load += .11
        spec.ideal += .11
    spec.skill_value = rules.SKILLS[p.role][spec.skill]
    spec.points = rules.outer_points if kind==&"three" else rules.inner_points
    return spec

# Position relative to the chest line, in metres. Keep the ball in the pocket
# through the last stride, then carry it up on the outside of the shooting arm.
static func layup_ball(p, distance: float) -> Vector3:
    var gather := smoothstep(.02,p.jump_start-.035,p.age)
    var reach := smoothstep(p.jump_start-.085,p.shot.ideal,p.age)
    var room := smoothstep(.68,1.65,distance)
    return Vector3(p.hand*(.14+.095*reach),.94+.25*gather+.61*reach,
        -.32+.065*gather-(.035+.12*room)*reach)

static func takeoff(p, hoop: Vector2) -> void:
    # Quality of the last foot plant after crowding and body contact.
    if p.shot.kind!=&"layup": return
    var distance: float = p.pos.distance_to(hoop)
    var space := smoothstep(.58,1.54,distance)*(1.-smoothstep(2.72,3.56,distance))
    var stable := 1.-clampf(p.contact_time/.4,0.,1.)
    p.shot.plant = .64*space+.36*stable

static func window(p, pressure: float) -> float:
    var rhythm: float = .7+.13*p.shot.gather+.17*p.shot.plant
    return p.shot.window*rhythm*(.75+.25*p.stamina)*(1.-.55*pressure)

static func judge(p, pressure: float, rng: RandomNumberGenerator) -> Dictionary:
    var shot: Dictionary = p.shot
    var delta: float = p.timing-shot.ideal
    var ratio := absf(delta)/window(p,pressure)
    var text := "完美出手" if ratio<=.48 else ("稍早" if delta<0. else "稍晚")
    if ratio>1.45: text = "过早" if delta<0. else "过晚"
    var chance: float = shot.base + (shot.skill_value-.78)*.58
    chance -= pressure*.36+(1.-p.stamina)*.2+shot.angle*.052+shot.turn*.058
    chance -= maxf(shot.distance-5.,0.)*.025
    if shot.kind!=&"layup": chance -= minf(.155,shot.speed*.031)
    if shot.kind==&"layup":
        chance -= (1.-shot.gather)*.17+(1.-shot.plant)*.23
        if p.timing<=shot.load: text = "起跳前松手"
        elif shot.plant<.47 and ratio<.8: text = "起跳失衡"
    chance += .12 - .238*ratio**1.29
    var precise := rng.randf() < clampf(chance,.008,.992)
    var spread := rng.randf_range(-.022,.022) if precise else rng.randf_range(.20,.51)
    if not precise and delta<0.: spread = -spread
    return {"text":text,"delta":delta,"pressure":pressure,"spread":spread,"chance":clampf(chance,.008,.992),"ratio":ratio}
