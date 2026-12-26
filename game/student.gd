extends CharacterBody3D

const WALK = 4.45
const RUN = 7.9
const GRAVITY = 23.5
const JUMP = 7.55
const COLORS = [Color("16877b"),Color("ed864b"),Color("7766ad"),Color("4c799d"),Color("da6666")]
var slot := 0
var fatigue := 1.0
var carrying := false
var model := Node3D.new()
var head := Node3D.new()
var mouth: MeshInstance3D
var recovery := 1.0
var arms := []
var legs := []
var gait := 0.0
var speed := 0.0
var target_yaw := 0.0
var walking := false
var exhausted := false
var remaining_jump := 0.0
var grace := 0.0
var tag: Label3D
var parcel: Node3D
var token: Node3D
var shadow: MeshInstance3D
var kit
var fixed_yaw := 0.0

func build(parts, index: int, pedestrian := false) -> void:
    kit = parts
    slot = index
    collision_layer = 0
    collision_mask = 3
    floor_snap_length = 0.23
    if not pedestrian:
        var shape := CollisionShape3D.new()
        var capsule := CapsuleShape3D.new()
        capsule.height = 1.79
        capsule.radius = 0.32
        shape.shape = capsule
        shape.position.y = 0.90
        add_child(shape)
    add_child(model)
    var main: Color = COLORS[index % COLORS.size()]
    var hair := Color("352b30") if index % 2 == 0 else Color("50332e")
    var skin := Color("ffc298")
    var ink := Color("24354b")
    var white := Color("fff7df")
    var pants := Color("384c66") if index % 2 == 0 else Color("a47551")
    # Jacket, ribbing, collar, rucksack, zipper and small pocket.
    piece(model, "box", v(0,1.00,0), v(.46,.52,.29), main)
    piece(model, "ball", v(0,1.234,0), v(.51,.18,.33), main)
    piece(model, "box", v(0,.755,0), v(.475,.067,.30), white)
    piece(model, "box", v(0,1.025,-.149), v(.024,.45,.018), white)
    piece(model, "tube", v(0,1.308,0), v(.25,.14,.24), skin)
    piece(model, "ball", v(0,1.275,.035), v(.414,.11,.40), white)
    piece(model, "box", v(0,1.04,.218), v(.399,.445,.20), ink)
    piece(model, "ball", v(0,1.25,.21), v(.399,.156,.203), ink)
    piece(model, "box", v(0,.967,.333), v(.344,.205,.083), Color("42637b"))
    piece(model, "box", v(0,1.05,.38), v(.31,.019,.01), white)
    piece(model, "box", v(.088,1.013,.39), v(.048,.068,.012), Color("ffb34d"))
    piece(model, "box", v(0,1.177,.325), v(.104,.064,.017), Color("f7ca78"))
    model.add_child(head)
    head.position.y = 1.535
    piece(head, "ball", v(0,0,-.01), v(.486,.48,.456), skin)
    piece(head, "ball", v(0,.081,.028), v(.545,.51,.523), hair)
    piece(head, "ball", v(0,.12,-.13), v(.49,.208,.244), hair)
    piece(head, "ball", v(-.095,.111,-.194), v(.27,.18,.115), hair).rotation.z = .19
    if index % 2 == 1:
        piece(head, "ball", v(.02,.012,.295), v(.24,.285,.256), hair)
        piece(head, "ball", v(.02,-.157,.345), v(.158,.342,.175), hair).rotation.x = -.28
        piece(head, "tube", v(.02,-.04,.30), v(.201,.041,.205), main)
    else:
        piece(head, "ball", v(0,.207,.018), v(.578,.286,.575), main)
        piece(head, "ball", v(0,.176,-.239), v(.475,.052,.337), main)
        piece(head, "ball", v(0,.35,.018), v(.064,.036,.065), white)
        piece(head, "box", v(0,.242,-.259), v(.086,.065,.021), white)
    mouth = piece(head,"box",v(0,-.109,-.217),v(.071,.016,.015),Color("a35849"))
    for direction in [-1.0,1.0]:
        var d: float = direction
        piece(head,"ball",v(d*.239,-.028,.004),v(.097,.135,.111),skin)
        piece(head,"ball",v(d*.097,-.012,-.217),v(.038,.067,.033),hair)
        piece(head,"ball",v(d*.143,-.064,-.186),v(.057,.031,.026),Color("ed9382"))
        piece(model, "box", v(d*.156,1.09,-.146), v(.057,.37,.045), ink)
        var arm := Node3D.new()
        model.add_child(arm)
        arms.append(arm)
        arm.position = v(d*.269,1.19,0)
        arm.rotation.z = .105*d
        piece(arm,"ball", v(0,0,0),v(.186,.195,.211),main)
        piece(arm,"box", v(0,-.199,-.005),v(.157,.418,.19),main)
        piece(arm,"box", v(0,-.355,-.005),v(.159,.047,.194),white)
        piece(arm,"ball",v(0,-.456,-.019),v(.146,.184,.164),skin)
        var hip := Node3D.new()
        model.add_child(hip)
        hip.position = v(d*.122,.76,0)
        piece(hip, "box", v(0,-.157,0), v(.204,.383,.235), pants)
        var knee := Node3D.new()
        hip.add_child(knee)
        knee.position.y = -.322
        legs.append([hip,knee])
        piece(knee,"box", v(0,-.153,.002),v(.182,.333,.207),pants)
        piece(knee,"box", v(0,-.321,-.045),v(.185,.131,.322),white)
        piece(knee,"box", v(0,-.39,-.045),v(.193,.049,.33),ink)
        piece(knee,"box", v(0,-.29,.06),v(.187,.048,.126),main)
    token = Node3D.new()
    arms[1].add_child(token)
    piece(token,"box",v(.04,-.49,-.114),v(.09,.086,.207),Color("ffbc41"))
    piece(token,"box",v(.04,-.49,-.242),v(.069,.055,.065),white)
    token.visible = false
    shadow = piece(self,"tube",v(0,.073,0),v(.78,.007,.49),Color("23423b"))
    shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var shade: StandardMaterial3D = kit.material(Color("23423b")).duplicate()
    shade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    shade.albedo_color = Color("23342652")
    shadow.material_override = shade
    if not pedestrian:
        parcel=Node3D.new()
        model.add_child(parcel)
        parcel.position=v(0,1.03,.36)
        piece(parcel,"box",v(0,0,.022),v(.62,.54,.39),Color("eb9633"))
        piece(parcel,"box",v(0,.22,.022),v(.643,.095,.42),Color("ffbf51"))
        piece(parcel,"box",v(0,-.089,.224),v(.622,.068,.024),Color("fff2d9"))
        piece(parcel,"box",v(.16,.067,.224),v(.126,.106,.024),Color("106e64"))
        parcel.hide()
        tag = Label3D.new()
        tag.font = kit.face
        tag.text = ["同学 A","同学 B"][slot]
        tag.font_size = 44
        tag.pixel_size = .008
        tag.outline_size = 9
        tag.outline_modulate = Color("162c39")
        tag.position.y = 2.28
        tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
        tag.visibility_range_end = 45
        add_child(tag)

func v(x,y,z) -> Vector3:
    return Vector3(x,y,z)

func piece(parent, type, p, size, col) -> MeshInstance3D:
    return kit.dynamic(parent,type,p,size,col)

func simulate(wish: Vector2, sprint: bool, jumping: bool, delta: float, fed: bool) -> void:
    var dir := wish.limit_length()
    if is_on_floor():
        grace = 0.11
    else:
        grace -= delta
    if jumping:
        remaining_jump = .13
    if remaining_jump > 0 and grace > 0:
        velocity.y = JUMP
        grace = 0.0
        remaining_jump = 0.0
    remaining_jump -= delta
    velocity.y -= GRAVITY * delta
    if fatigue >= 0.22:
        exhausted = false
    var running := dir.length() > .1 and sprint and not exhausted
    if running:
        fatigue = maxf(0.0, fatigue - delta * (.079 if fed else .106))
        exhausted = fatigue <= 0
    else:
        fatigue = minf(1.0, fatigue + delta * .177 * recovery)
    dir *= RUN if running else WALK
    var accel := 37.0 if is_on_floor() else 17.0
    var horizontal := Vector2(velocity.x,velocity.z).move_toward(dir,delta*accel)
    velocity.x = horizontal.x
    velocity.z = horizontal.y
    move_and_slide()
    speed = Vector2(velocity.x,velocity.z).length()
    if speed > .2:
        target_yaw = atan2(-velocity.x,-velocity.z)
    if position.y < -4:
        position = Vector3(73.68,0.1,-46.06)
        velocity = Vector3.ZERO

func pose(delta: float, air: bool) -> void:
    var s := minf(1.0, speed / 6.0)
    gait += (7.3 + speed * .91) * delta
    var cycle := sin(gait) * s
    model.rotation.y = lerp_angle(model.rotation.y, target_yaw, 1.0-exp(-delta*17.0))
    model.rotation.x = -cos(model.rotation.y)*.09*s
    model.rotation.z = sin(model.rotation.y)*.09*s
    model.position.y = absf(cos(gait))*.062*s + .008*sin(gait*.37)
    for i in 2:
        var w := cycle * (-1 if i == 0 else 1)
        legs[i][0].rotation.x = .77*w + .10*s
        legs[i][1].rotation.x = -.9*maxf(0,cos(gait)*(1 if i==0 else -1))*s
        arms[i].rotation.x = -.75*w + .06
        if air:
            legs[i][0].rotation.x = .66 if i == 0 else -.12
            legs[i][1].rotation.x = -.68
            arms[i].rotation.x = -1 if i == 0 else .85
    if carrying:
        arms[1].rotation.x = 1.02
    token.visible = carrying
    shadow.position.y = .073 - position.y
    shadow.visible = position.y < 1.0
