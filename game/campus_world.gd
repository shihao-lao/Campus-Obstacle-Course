extends "res://game/kit.gd"

const Places = preload("res://game/places.gd")
const Plan = preload("res://game/data/campus_plan.gd")
const Student = preload("res://game/student.gd")
const Dorm = preload("res://game/world/dorm.gd")
const INK = Color("233e4c")
const SEA = Color("176b66")
const CHALK = Color("fff5d9")
const BRICK = Color("c77251")
const LIGHT = Color("f1e4c9")
const WOOD = Color("bd7850")
const BLUE = Color("52869b")
const GOLD = Color("ffb440")
const GREEN = Color("44785a")
const PAVEMENT = Color("e2d6bf")

var rng := RandomNumberGenerator.new()
var display: MeshInstance3D
var caption: Label3D
var device: Node3D
var pedestrians := []
var waves: Node3D
var checkpoint: Node3D
var sky_clouds := Node3D.new()
var sun := DirectionalLight3D.new()
var projector_light: MeshInstance3D
var club_banner: Label3D
var idle_time := 0.0
var scenes := preload("res://game/world/campus_life.gd").new()
var cycle := preload("res://game/world/daylight.gd").new()
var map_scale := 1.0
var map_yaw := 0.0
var map_from := Vector2.ZERO
var map_to := Vector2.ZERO
var class_caption := Vector3(-40, 2.66, -27.25)
var plan_shell := false
var hollow := {
    "图书馆": Vector2(73.12, -68.40),
    "宿舍7栋": Vector2(72.98, -40.37),
    "嘉会园": Vector2(-79.72, -23.57),
    "后街夜市": Vector2(183.68, 17.20)
}

func b(x,y,z,w,h,d,col,hit := false,yaw := 0.0) -> void:
    box(Vector3(x,y,z), Vector3(w,h,d), col, hit, yaw)

func label(x,y,z,s,size,ink = CHALK, angle = 0.0) -> Label3D:
    return text3d(Vector3(x,y,z),s,size,ink,angle)

func use_map(from: Vector2, to: Vector2, scale: float, yaw := 0.0) -> void:
    map_from = from
    map_to = to
    map_scale = scale
    map_yaw = yaw

func clear_map() -> void:
    map_scale = 1.0
    map_yaw = 0.0
    map_from = Vector2.ZERO
    map_to = Vector2.ZERO

func spun(local: Vector2) -> Vector2:
    if map_yaw == 0.0:
        return local
    return local.rotated(map_yaw)

func px(x: float) -> float:
    return mapped_pos(Vector3(x, 0, map_from.y)).x

func pz(z: float) -> float:
    return mapped_pos(Vector3(map_from.x, 0, z)).z

func mapped_pos(p: Vector3) -> Vector3:
    var local := spun(Vector2(p.x - map_from.x, p.z - map_from.y) * map_scale)
    return Vector3(map_to.x + local.x, p.y, map_to.y + local.y)

func mapped_size(s: Vector3) -> Vector3:
    return Vector3(s.x * map_scale, s.y, s.z * map_scale)

func box(p: Vector3, size: Vector3, color: Color, collides := false, yaw := 0.0) -> void:
    super.part("box", mapped_pos(p), mapped_size(size), color, Vector3(0, yaw + map_yaw, 0))
    if collides:
        super.solid(mapped_pos(p), mapped_size(size), yaw + map_yaw)

func solid(p: Vector3, size: Vector3, yaw := 0.0, layer := 1) -> void:
    super.solid(mapped_pos(p), mapped_size(size), yaw + map_yaw, layer)

func part(type: String, p: Vector3, size: Vector3, color: Color, rot := Vector3.ZERO) -> void:
    super.part(type, mapped_pos(p), mapped_size(size), color, rot + Vector3(0, map_yaw, 0))

func cylinder(p: Vector3, radius: float, h: float, color: Color) -> void:
    super.part("tube", mapped_pos(p), Vector3(2 * radius * map_scale, h, 2 * radius * map_scale), color)

func beam(a: Vector3, b: Vector3, r: float, color: Color, type := "tube") -> void:
    super.beam(mapped_pos(a), mapped_pos(b), r * map_scale, color, type)

func text3d(p: Vector3, caption: String, size: float, color: Color, yaw := 0.0) -> Label3D:
    return super.text3d(mapped_pos(p), caption, size, color, yaw + map_yaw)

func dynamic(parent: Node3D, type: String, p: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
    if parent == self:
        var item := super.dynamic(parent, type, mapped_pos(p), mapped_size(size), color)
        item.rotation.y = map_yaw
        return item
    return super.dynamic(parent, type, p, size, color)

func build() -> void:
    rng.seed = 20261223
    atmosphere()
    terrain_plan()
    raise_plan()
    plan_shell = true
    use_map(Vector2(-40, -20), Vector2(-86.72, -114.72), 0.50)
    classroom()
    class_caption = mapped_pos(Vector3(-40, 2.66, -27.25))
    clear_map()
    use_map(Vector2(-40, -44), Vector2(-63.36, -158.20), 0.96)
    exam_hall()
    clear_map()
    use_map(Vector2(12, -20), Vector2(76.26, -89.71), 0.85)
    library_hall()
    clear_map()
    use_map(Vector2(10, 47.42), Vector2(71.93, -36.25), 0.70, deg_to_rad(14.27))
    dormitory()
    Dorm.furnish(self)
    clear_map()
    use_map(Vector2(-44, 23.9), Vector2(-82.96, -20.59), 0.80, deg_to_rad(47.35))
    cafeteria()
    clear_map()
    plan_shell = false
    plaza_plan()
    stadium_plan()
    market_plan()
    scenes.populate(self)
    flush()
    walkers()

func atmosphere() -> void:
    var env := Environment.new()
    env.background_mode = Environment.BG_SKY
    var skymat := ProceduralSkyMaterial.new()
    skymat.sky_top_color = Color("579dd5")
    skymat.sky_horizon_color = Color("d6edf4")
    skymat.ground_bottom_color = Color("a0bdad")
    skymat.ground_horizon_color = Color("d6edf4")
    skymat.sky_curve = .20
    skymat.sun_angle_max = 6
    var sky := Sky.new()
    sky.sky_material = skymat
    env.sky = sky
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color("e6f1ff")
    env.ambient_light_energy = .49
    env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
    env.fog_enabled = true
    env.fog_mode = Environment.FOG_MODE_DEPTH
    env.fog_depth_begin = 180
    env.fog_depth_end = 1200
    env.fog_density = .28
    env.fog_light_color = Color("cee2eb")
    env.fog_sky_affect = 0.0
    var world_env := WorldEnvironment.new()
    world_env.environment = env
    add_child(world_env)
    cycle.setup(env,skymat,sun,sky_clouds)
    sun.rotation_degrees = Vector3(-47, 34, 0)
    sun.light_color = Color("fff0d8")
    sun.light_energy = .34
    sun.shadow_enabled = true
    sun.shadow_blur = 1.35
    sun.directional_shadow_max_distance = 220
    sun.shadow_opacity = .91
    add_child(sun)
    add_child(sky_clouds)
    for i in 20:
        var root := Vector3(cos(i*.314)*113, rng.randf_range(30,56), sin(i*.314)*112)
        for j in 4:
            var puff := dynamic(sky_clouds,"leaf",root+Vector3(j*5.0,rng.randf_range(0,3),0),
                Vector3(rng.randf_range(12,20),rng.randf_range(3,10),11),Color("ffffff"))
            puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            puff.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

func terrain() -> void:
    b(0,-.34,0,175,.68,135,Color("8bb66c"),true)
    for side in [-1,1]:
        solid(Vector3(75*side,3,0),Vector3(1,8,119))
        solid(Vector3(0,3,57*side),Vector3(151,8,1))
        for n in range(-72,73,6):
            b(n,.55,56.7*side,5.8,1.1,.22,Color("d7d2bd"))
            b(n-3,.72,56.7*side,.45,1.44,.45,INK)
            if n % 12 == 0:
                tree(n,side*54.4,rng.randf_range(.77,1.15),side>0)
        for n in range(-54,55,6):
            b(74.55*side,.55,n,.26,1.1,5.84,LIGHT)
            b(74.55*side-.01,.72,n-3,.45,1.44,.45,INK)
            tree(72*side,n,.86,n%3==1)
    # The running surface stays level. Shallow layers prevent z-fighting.
    for x in [-26, 24]:
        b(x,.005,0,7,.02,109,PAVEMENT)
        b(x,.018,0,4.9,.013,109,Color("829093"))
        for z in range(-49,51,5):
            b(x,.030,z,.09,.01,2.36,CHALK)
    for z in [0,33,-31]:
        var w := 141.0 if z != -31 else 94.0
        var x := 0.0 if z != -31 else -22.0
        if z == 0:
            w = 96
            x = -21
        b(x,.023,z,w,.019,8.6,PAVEMENT)
        b(x,.035,z,w,.013,5.6,Color("839497"))
        for n in range(-67,int(x+w*.5),5):
            b(n,.046,z,2,.006,.09,CHALK)
        for u in [-26,24]:
            b(u,.044,z,5.3,.014,8.5,Color("839497"))
            for i in 8:
                b(u-2.3+i*.65,.054,z+2.48,.39,.01,1.32,CHALK)
                b(u-3.7,.054,z-2.3+i*.65,1.22,.01,.40,CHALK)
    for x in [-40,12]:
        b(x,.018,-7.8,8,.03,9,PAVEMENT)
        b(x,.02,18,5.5,.019,30,PAVEMENT)
        b(x,.018,38,9,.023,5,PAVEMENT)
        for i in range(5,31,2):
            b(x+2,.034,i,.27,.006,1.98,Color("dfb265"))
    b(-10,.015,17,26,.01,2.8,PAVEMENT)
    b(48,.015,16,46,.016,3.8,PAVEMENT)
    b(-49,.014,39,34,.018,4.2,PAVEMENT)
    for i in 870:
        var x := rng.randf_range(-70,70)
        var z := rng.randf_range(-51,53)
        if absf(z)<5 or absf(z-33)<5 or absf(z+31)<5 or absf(absf(x)-25)<4:
            continue
        if z < 6 or (x < -29 and z<31) or (x>27 and z > 12):
            continue
        if (absf(x-12)<4 or absf(z-17)<2 or z>37):
            continue
        b(x,.03,z,rng.randf_range(.13,.38),.058,.08,
            Color("bdcd77") if i%2 else Color("739f54"),false,rng.randf_range(-1,1))

func tree(x: float,z: float,s: float,autumn := false) -> void:
    var base := Vector3(x,0,z)
    var brown := Color("795441")
    var palette := [Color("447b53"),Color("659950"),Color("95b955"),Color("79ab60")]
    if autumn:
        palette = [Color("cb712e"),Color("ec9944"),Color("fcce60"),Color("e9b83e")]
    var off := rng.randf_range(-.22,.22)
    beam(base,base+Vector3(off,3.8*s,.1),.19*s,brown)
    for j in 5:
        var a := j*2.38+off*2
        var h := (3.4 + .32*j) * s
        var tip := base + Vector3(sin(a),0,cos(a)) * (1.16 if j<4 else .08) * s + Vector3.UP * h
        beam(base+Vector3.UP*(1.75+.19*j)*s,tip,.094*s,brown)
        part("leaf",tip,Vector3(3.25,2.87,3.12)*s,palette[mini(3,j)],Vector3(.1,a,.25))
    solid(base+Vector3.UP*1.6,Vector3(.43*s,3.2,.43*s),0.0,2)

func bench(x,z,angle := 0.0) -> void:
    var origin := Vector3(x,0,z)
    var basis := Basis(Vector3.UP,angle)
    for i in 4:
        box(origin+basis*Vector3(0,.48,-.23+i*.15),Vector3(2.12,.082,.134),WOOD,false,angle)
    for i in 3:
        box(origin+basis*Vector3(0,.65+i*.156,-.33),Vector3(2.12,.139,.057),WOOD,false,angle)
    for d in [-.78,.78]:
        box(origin+basis*Vector3(d,.24,0),Vector3(.08,.45,.44),INK,false,angle)
        box(origin+basis*Vector3(d,.53,-.33),Vector3(.068,.90,.07),INK,false,angle)
    solid(origin+Vector3.UP*.34,Vector3(2,.64,.60),angle,2)

func lamp(x,z,positive: bool) -> void:
    cylinder(Vector3(x,1.98,z),.061,3.96,INK)
    cylinder(Vector3(x,.24,z),.12,.48,INK)
    cylinder(Vector3(x,4.02,z),.31,.13,INK)
    cylinder(Vector3(x,3.94,z),.25,.07,CHALK)
    var d := 1 if positive else -1
    b(x+.41*d,3.1,z,.71,1.42,.038,SEA if positive else BRICK)
    b(x+.41*d,3.81,z,.96,.044,.08,INK)
    b(x+.41*d,2.41,z,.73,.06,.05,GOLD)
    label(x+.41*d,3.09,z+.03,"湖\n大",.34)
    label(x+.41*d,3.09,z-.03,"湖\n大",.34,CHALK,PI)

func avenues() -> void:
    for z in [5.2,28.4,-5.35]:
        for x in range(-65,22,6):
            if z>25 and x< -29 and x> -60: continue
            if abs(x+40)<5 or abs(x+26)<5 or abs(x-12)<6 or abs(x+15)<4 or abs(x+3)<3:
                continue
            tree(x,z,rng.randf_range(.79,1.07),x%3==1 or z<0)
    for z in range(-49,49,7):
        if abs(z) < 6 or abs(z-33)<5 or abs(z+31)<4:
            continue
        tree(-21.65,z,.88,z>0)
        if z<38 and not (z< -9 and z> -31): tree(19.9,z,.86,z<0)
    for x in [-61,-48,-31,-7,4,18]:
        lamp(x,-3.7,x<-10)
        if x> -30 or x< -60: lamp(x,29.2,x>-20)
    for z in [9,23,-10,-23,40]:
        if z!=-23:
            lamp(-28.92,z,true)
            lamp(21.18,z,false)
    for x in [-10,-4,3]:
        bench(x,7.4,0)
        bench(x,25.8,PI)
    for z in [11.3,22.2]:
        for x in [-13,-6,1]:
            tree(x,z,.78 if x>0 else .96,x==-6)
            for i in range(10):
                var a := i*TAU/10
                part("leaf",Vector3(x+cos(a)*1.2,.22,z+sin(a)*1.2),Vector3(1.1,.75,1.07),Color("4d914e"))
                part("ball",Vector3(x+cos(a)*1.22,.58,z+sin(a)*1.22),Vector3(.25,.2,.27),Color("ffcb6b"))
    for n in range(6):
        bike(-4+n*1.19,38.7)
    for x in [-26.0,24.0]:
        direction_sign(x+3.1,4.85)

func direction_sign(x,z) -> void:
    cylinder(Vector3(x,1.3,z),.062,2.60,INK)
    for i in 2:
        var y := 2.38-i*.5
        b(x,y,z,2.88,.469,.102,SEA if i==0 else BLUE)
        label(x,y,z+.059,["←  3 号教学楼","图书馆  →"][i],.26)
        label(x,y,z-.059,["3 号教学楼  →","←  图书馆"][i],.26,CHALK,PI)

func bike(x,z) -> void:
    var origin := Vector3(x,0,z)
    var tire := Color("344452")
    var frame := GOLD if x>-.5 else SEA
    for side in [-.54,.54]:
        var c := origin + Vector3(0,.366,side)
        for i in 12:
            var r := i*TAU/12
            var r2 := (i+1)*TAU/12
            beam(c+Vector3(0,sin(r),cos(r))*.314,c+Vector3(0,sin(r2),cos(r2))*.314,.024,tire)
        beam(c,origin+Vector3(0,.84,side*.50),.025,frame)
        beam(c,origin+Vector3(0,.36,0),.027,frame)
    beam(origin+Vector3(0,.79,.23),origin+Vector3(0,.77,-.25),.029,frame)
    beam(origin+Vector3(0,.84,.25),origin+Vector3(0,.36,0),.027,frame)
    b(x,.88,z+.25,.16,.075,.23,tire)
    b(x,.91,z-.27,.50,.043,.05,tire)

func facade(x: float,z: float,w: float,d: float,levels: int,paint: Color,sign_text: String,open := false,dir := 1.0) -> void:
    var face_z := z + dir*d*.5
    var top := levels * 3.5 + 1.42
    var sign_rot := 0.0 if dir>0 else PI
    var glass := Color("628398")
    var line := Color("e6dbbd")
    if open:
        if not plan_shell:
            b(x,4.79,z,w,.26,d,LIGHT,true)
            b(x,2.4,z-dir*(d-.3)*.5,w,4.8,.3,paint,true)
            for s in [-1,1]:
                b(x+s*(w-.3)*.5,2.4,z,.3,4.8,d,paint,true)
                b(x+s*(w+5)*.25,2.4,face_z,(w-5)*.5,4.8,.28,paint,true)
                b(x+s*2.59,2,face_z+dir*.09,.3,4,.4,INK)
        b(x,.013,z,w,.055,d,PAVEMENT)
        for k in range(-6,7,2):
            b(x,.045,z+k,w,.006,.022,Color("beaf94"))
        for k in range(-12,13,2):
            b(x+k,.045,z,.023,.006,d,Color("beaf94"))
        indoor_light(Vector3(x,3.8,z))
        for k in [-9,-3,3,9]:
            for j in [-4,1,5]:
                b(x+k,4.57,z+j,2.5,.078,.4,Color("fffdf0"))
    elif plan_shell:
        pass
    else:
        b(x,2.39,z,w,4.78,d,paint,true)
        b(x,1.91,face_z+.08*dir,4.7,3.72,.18,INK)
        for s in [-1,1]:
            b(x+s*1.03,1.83,face_z+.2*dir,1.98,3.34,.09,glass)
            b(x+s*.17,1.59,face_z+.27*dir,.042,.67,.052,CHALK)
    if not plan_shell:
        b(x,(top+4.78)*.5,z,w,top-4.78,d,paint,true)
    if plan_shell:
        return
    for j in range(levels):
        var h := 2.04 if j == 0 else 3.45+j*3.5
        var n := int(w/3.0)
        for k in n:
            var u := x+(k-(n-1)*.5)*3
            if j==0 and absf(u-x)<3.3:
                continue
            for side in [-1.0,1.0]:
                var f: float = z+side*(d*.5+.16)
                b(u,h,f,2.16,2.08,.11,INK)
                b(u,h+.035,f+.066*side,1.99,1.905,.04,glass if k%3!=0 else Color("87a1ad"))
                b(u,h+.43,f+.104*side,2,.078,.039,line)
                b(u,h,f+.104*side,.077,2,.04,line)
                b(u,h-1.08,f+.12*side,2.47,.115,.39,line)
            if open and j==0:
                b(u,h,face_z-dir*.16,2.14,2.1,.06,glass)
                b(u,h,face_z-dir*.2,.08,2.08,.06,line)
        for side in [-1,1]:
            for k in range(-2,3):
                if absf(k*2.9)>d*.5-1.18:
                    continue
                var ox: float = x+side*(w*.5+.03)
                b(ox,h,z+k*2.9,.16,2.05,1.8,glass)
                b(ox+side*.1,h,z+k*2.9,.12,2.1,.08,line)
            if open and j==0:
                for k in [-4,0,4]:
                    b(x+side*(w*.5-.31),2.3,z+k,.04,2.35,3,Color("aed4db"))
                    b(x+side*(w*.5-.36),2.3,z+k,.071,2.45,.086,CHALK)
        b(x,4.68 if j == 0 else h+1.65,z,w+.57,.24,d+.68,line)
    b(x,top,z,w+.83,.47,d+.92,LIGHT)
    b(x,top+.39,z,w+.55,.32,d+.55,INK)
    b(x+6,top+1.1,z-1.2,4.8,1.68,3.5,paint)
    b(x+6,top+1.98,z-1.2,5.2,.22,3.9,LIGHT)
    for side in [-1,1]:
        for k in [3.9, w*.5-.24]:
            b(x+k*side,top*.5,face_z+dir*.19,.48,top,.64,line)
    b(x,3.86,face_z+dir*1.35,8.75,.33,3.2,INK)
    b(x,4.55,face_z+dir*2.89,8.62,1.38,.2,SEA)
    label(x,4.58,face_z+dir*3.02,sign_text,.74,CHALK,sign_rot)
    for side in [-1,1]:
        b(x+side*3.62,1.9,face_z+dir*2.36,.42,3.8,.45,LIGHT,true)
        b(x+side*3.62,.31,face_z+dir*2.36,.54,.62,.56,INK)

func indoor_light(pos: Vector3) -> void:
    var light := OmniLight3D.new()
    light.position = mapped_pos(pos)
    light.omni_range = 17
    light.omni_attenuation = .65
    light.light_energy = .7
    light.light_color = Color("fff0d1")
    add_child(light)

func desk(x,z,w := 1.72) -> void:
    b(x,.80,z,w,.105,.72,WOOD)
    b(x,.677,z,w*.92,.16,.56,Color("9d573f"))
    for d in [-1,1]:
        b(x+d*(w*.5-.1),.358,z,.067,.716,.55,INK)
    solid(Vector3(x,.41,z),Vector3(w,.82,.72),0.0,2)

func chair(x,z) -> void:
    b(x,.42,z,.52,.073,.52,WOOD)
    b(x,.77,z+.249,.53,.345,.074,WOOD)
    for dx in [-.19,.19]:
        for dz in [-.19,.19]:
            b(x+dx,.212,z+dz,.038,.424,.038,INK)
        b(x+dx,.637,z+.236,.042,.435,.042,INK)

func exam_hall() -> void:
    facade(-40,-44,28,13,4,Color("d5aa7e"),"5  号  教  学  楼")
    b(-40,.052,-34,4.6,.035,2.4,Color("ceab74"))
    desk(-40,-34)
    b(-40,.875,-34,.32,.05,.43,CHALK)
    b(-40,1.2,-34.29,1.63,.61,.075,SEA)
    label(-40,1.22,-34.24,"考 务 处",.257)

func classroom() -> void:
    facade(-40,-20,28,16,4,BRICK,"3  号  教  学  楼",true)
    b(-40,2.17,-27.64,16,3.33,.14,INK)
    b(-40,2.17,-27.54,15.8,3.1,.089,Color("1c5c4c"))
    label(-45.6,2.36,-27.48,"课堂调查\n排队有学问",.435)
    label(-34.4,2.35,-27.48,"人数 × 间隔\n≈ 等待时间",.414)
    b(-40,.585,-27.4,16,.07,.32,CHALK)
    b(-40,3.91,-27.32,7.41,.19,.21,INK)
    display = dynamic(self,"box",Vector3(-40,2.54,-27.33),Vector3(6.9,2.67,.095),Color("345060"))
    caption = label(-40,2.49,-27.265,"投影待机",.50)
    desk(-41.8,-24.4,2.12)
    b(-41.8,1.015,-24.4,1.06,.36,.51,INK)
    b(-41.8,1.42,-24.6,.92,.6,.09,Color("202b36"))
    b(-41.8,1.42,-24.542,.82,.51,.046,Color("4b8590"))
    projector_light = dynamic(self,"box",Vector3(-41.44,1.04,-24.135),Vector3(.08,.08,.043),GOLD)
    label(-41.83,1.034,-24.125,"HDMI",.117)
    b(-38.1,.062,-24,2.72,.05,1.89,Color("459a85"))
    b(-38.1,.61,-24.84,.75,1.2,.55,WOOD,true)
    b(-38.1,1.23,-24.84,.91,.085,.68,Color("513d32"))
    beam(Vector3(-38.34,1.27,-24.86),Vector3(-38.34,1.55,-24.68),.02,INK)
    b(-37.04,2.6,-11.76,1.35,.68,.19,INK)
    label(-37.04,2.61,-11.642,"101",.386)
    b(-42.45,1.23,-15.99,1.48,.47,.08,SEA)
    label(-42.45,1.23,-15.94,"后排听课",.236)
    for x in [-50.5,-46.4,-43.05,-36.95,-33.6,-29.5]:
        for z in [-20.2,-18.08,-15.96]:
            desk(x,z,2.26)
            for o in [-.55,.55]:
                chair(x+o,z+.64)
            if rng.randf()>.4:
                b(x+.36,.87,z,.43,.03,.29,SEA if rng.randf()>.5 else CHALK,false,.14)

func library_hall() -> void:
    facade(12,-20,28,16,5,Color("cbac87"),"图  书  馆",true)
    b(12,2.97,-27.52,20,1.36,.25,SEA)
    label(12,3,-27.37,"知  学  善  思     ·     自  习  区",.56)
    var books := [SEA,BRICK,BLUE,GOLD,Color("95667c"),LIGHT]
    for x in [1.8,5.1,18.9,22.2]:
        for z in [-25,-19,-15]:
            b(x,1.2,z,2.88,2.4,.54,Color("674634"),true)
            for j in range(4):
                var y := .19+j*.54
                b(x,y,z+.26,2.84,.08,.29,WOOD)
                for k in range(13):
                    var h := rng.randf_range(.28,.47)
                    b(x-1.19+k*.199,y+.043+h*.5,z+.281,.166,h,.216,books[rng.randi_range(0,5)])
    for x in [9.1,14.9]:
        for z in [-21.8,-16.3]:
            desk(x,z,2.88)
            for d in [-.63,.63]:
                chair(x+d,z+.57)
                b(x+d,.86,z,.38,.015,.31,CHALK)
                cylinder(Vector3(x+d,.873,z-.26),.1,.03,INK)
                cylinder(Vector3(x+d,1.131,z-.26),.021,.55,INK)
                part("cone",Vector3(x+d,1.4,z-.26),Vector3(.36,.21,.36),SEA)
    desk(12,-22,2.15)
    b(12,.887,-22,1.22,.058,.59,SEA)
    for d in [-1,1]:
        b(12+d*.208,.947,-22,.4,.068,.491,CHALK,false,d*.093)
    b(12,1.42,-22.32,2.12,.57,.08,WOOD)
    label(12,1.42,-22.27,"读 书 笔 记",.28)
    b(14.89,1.35,-16.14,1.57,.49,.08,SEA)
    label(14.89,1.35,-16.09,"抢 座 区",.245)

func dormitory() -> void:
    facade(10,47.42,27,12.16,5,Color("c58360"),"学 生 公 寓  7",true,-1)
    b(8,.056,35.56,9.5,.024,10.69,PAVEMENT)
    b(8,.072,32.7,3.6,.013,1.68,Color("b79f81"))
    desk(8,32.7,2.14)
    b(8,.912,32.7,.78,.12,.54,SEA)
    b(7.3,1.14,32.61,.46,.55,.09,INK)
    label(7.3,1.14,32.674,"课件",.174)
    device = Node3D.new()
    add_child(device)
    dynamic(device,"box",Vector3.ZERO,Vector3(.33,.14,.182),GOLD)
    dynamic(device,"box",Vector3(.218,0,0),Vector3(.138,.087,.131),CHALK)
    device.position = mapped_pos(Vector3(8.04,1.07,32.74))
    b(14,1.33,38,2.92,1.86,.22,INK,true)
    b(14,1.33,37.866,2.69,1.71,.061,Color("c98c5d"))
    b(14,1.33,38.138,2.69,1.71,.061,Color("c98c5d"))
    for d in [-1,1]:
        label(14,1.97,38+d*.191,"综 合 测 评",.26,CHALK,0 if d>0 else PI)
        for j in range(4):
            b(13.1+.6*j,1.27,38+d*.182,.49,.77,.034,CHALK if j%2 else Color("bee1d1"))
        b(14+d*1.22,.36,38,.12,.74,.14,INK)
    for k in 5:
        for j in range(4):
            var x := 1.2+k*4.6
            var z := 40.91
            var y := 6.51+j*3.5
            b(x,y,z,2.59,.091,.61,INK)
            b(x,y+.7,z-.28,2.59,.043,.033,INK)
            for p in [-1.1,-.55,0,.55,1.1]:
                b(x+p,y+.38,z-.28,.036,.69,.036,INK)
            if (j+k)%3==1:
                b(x+.43,y+.36,z-.31,.6,.788,.043,Color("ffd992") if k%2 else Color("8aaec2"))

func stall(x,z,color: Color,caption_text: String,dir := 1.0) -> void:
    var a := 0.0 if dir>0 else PI
    for side in [-1,1]:
        b(x+side*1.85,1.34,z,.073,2.68,.073,INK)
    for i in range(9):
        var col := CHALK if i%2 else color
        b(x-2+i*.5,2.85,z,.51,.225,2.71,col)
        b(x-2+i*.5,2.63,z+dir*1.327,.509,.34,.074,col)
        part("ball",Vector3(x-2+i*.5,2.47,z+dir*1.33),Vector3(.50,.25,.08),col)
    var sign_y := 2.205 if z>26 else 2.045
    b(x,sign_y,z,3.76,.51,.115,color)
    label(x,sign_y,z+dir*.075,caption_text,.344,CHALK,a)
    b(x,.534,z+.42*dir,3.91,1.068,.92,WOOD,true)
    b(x,1.116,z+.42*dir,4,.097,1.052,CHALK)
    for j in range(5):
        var center := Vector3(x-1.35+.67*j,1.197,z+.49*dir)
        cylinder(center,.221,.116,INK)
        part("ball",center+Vector3.UP*.089,Vector3(.36,.159,.36),CHALK if j%2 else GOLD)

func cafeteria() -> void:
    facade(-44,23.9,27,11,2,Color("daa164"),"嘉  会  园",true,-1)
    stall(-46.6,26.38,BRICK,"A   现 炒 热 菜",-1)
    stall(-41.4,26.38,SEA,"B   面 点 主 食",-1)
    for x in [-54,-50,-34]:
        for z in [6.38,11.43]:
            desk(x,z,2.55)
            for dx in [-.61,.61]:
                chair(x+dx,z+.55)
    b(-44,1.29,26.12,.88,2.49,.083,INK,true)
    label(-44,1.67,26.05,"当日\n供应",.277,CHALK,PI)
    b(-44,2.31,26.05,.55,.056,.04,GOLD)

func plaza() -> void:
    b(-12,.012,-13.7,20,.035,18.72,Color("c4b9a8"))
    for k in range(-4,5):
        b(-12+k*2.2,.034,-13.7,.047,.006,18.72,PAVEMENT)
        b(-12,.034,-13.7+k*2.2,20,.006,.047,PAVEMENT)
    cylinder(Vector3(-12,.33,-13.7),4.3,.66,LIGHT)
    cylinder(Vector3(-12,.682,-13.7),4,.076,Color("5cbbbf"))
    cylinder(Vector3(-12,.96,-13.7),.83,.62,PAVEMENT)
    cylinder(Vector3(-12,1.27,-13.7),1.68,.15,LIGHT)
    waves = Node3D.new()
    waves.position = Vector3(-12,1.36,-13.7)
    add_child(waves)
    for i in 12:
        var r := i*TAU/12
        var off := Vector3(cos(r),0,sin(r))
        for n in range(7):
            var u := n/6.0
            dynamic(waves,"ball",off*(1.1+1.86*u)+Vector3.UP*(1.50*sin(u*PI)-.54*u),
                Vector3(.11,.188,.11),Color("a5e6ee"))
    cylinder(Vector3(-12,1.97,-13.7),.11,1.48,Color("8edae4"))
    solid(Vector3(-12,.48,-13.7),Vector3(6.9,.96,6.9),0.0,2)
    for x in [-19.1,-5.1]:
        bench(x,-13.7,PI/2 if x < -10 else -PI/2)
        for z in [-20,-7]:
            tree(x,z,.91,true)
    stall(-15.5,6.84,SEA,"摄影社  /  招新",-1)
    club_banner = label(-15.5,.603,5.925,"沙 湖 光 影",.38,CHALK,PI)
    label(-15.5,2.05,6.91,"校园摄影社",.345)
    for x in [-18.36,-12.58]:
        b(x,1.027,6.68,.94,2.025,.106,Color("d9704d"),true)
        label(x,1.029,6.61,"求\n索\n广\n场",.341,CHALK,PI)
        label(x,1.029,6.75,"求\n索\n广\n场",.341)

func stadium() -> void:
    b(49,.015,-20.5,38,.031,9,Color("b9523d"))
    for i in 64:
        var a := (i+.5)*TAU/64
        var s := 1 if sin(a)>0 else -1
        var center := Vector3(49,0,-20.5+3.5*s)
        var dir := Vector3(cos(a),0,sin(a))
        for r in [16.7,17.76,18.87,19.94,21.0]:
            if r==16.7:
                box(center+dir*19.0+Vector3.UP*.025,Vector3(4.49,.044,2.18),Color("be5f4e"),false,-a)
            box(center+dir*r+Vector3.UP*.052,Vector3(.074,.012,2.13),CHALK,false,-a)
    for i in [-1,1]:
        b(49+19*i,.026,-20.5,4.45,.045,7,Color("be5f4e"))
        for r in [16.7,17.76,18.87,19.94,21.0]:
            b(49+r*i,.052,-20.5,.074,.012,7,CHALK)
    for j in 8:
        b(49,.055,-35.2+j*4.2,21,.022,4.18,Color("68ae6e") if j%2 else Color("70b979"))
    for d in [-1,1]:
        b(49+d*10.44,.07,-20.5,.081,.008,33.4,CHALK)
        b(49,.07,-20.5+16.65*d,20.86,.008,.081,CHALK)
        b(49,.07,-20.5+11.83*d,10,.008,.081,CHALK)
        for sign_num in [-1,1]:
            b(49+sign_num*4.96,.07,-20.5+14.23*d,.081,.008,4.81,CHALK)
            b(49+sign_num*2.58,1.22,-20.5+16.8*d,.104,2.4,.104,CHALK)
        b(49,2.42,-20.5+d*16.8,5.274,.118,.12,CHALK)
    b(49,.07,-20.5,20.8,.008,.085,CHALK)
    for i in 32:
        var a := TAU*i/32
        b(49+cos(a)*3.1,.07,-20.5+sin(a)*3.1,.084,.008,.618,CHALK,false,-a)
    b(49,.064,2,.191,.016,4.33,CHALK)
    for z in [-.26,4.2]:
        b(49,1.96,z,.158,3.96,.158,INK)
    b(49,3.56,2,.23,.87,4.62,SEA)
    label(48.86,3.57,2,"2 号体育场",.48,CHALK,-PI*.5)
    label(49.14,3.57,2,"START",.48,CHALK,PI*.5)
    b(49,3.6,4.28,5.17,1,.187,SEA)
    label(49,3.62,4.4,"2 号体育场",.55)
    checkpoint = Node3D.new()
    add_child(checkpoint)
    checkpoint.visible = false
    for i in range(16):
        var a := i*TAU/16
        var m := dynamic(checkpoint,"box",Vector3(cos(a)*2.53,.13,sin(a)*2.53),
            Vector3(.26,.18,.84),Color("ffb133"))
        m.rotation.y = -a
    for i in [-1,1]:
        dynamic(checkpoint,"tube",Vector3(i*2.17,1.43,0),Vector3(.154,2.7,.154),GOLD)
    var flag := label(0,3,0,"通过这里",.53,CHALK)
    flag.reparent(checkpoint,false)
    flag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    flag.outline_size = 9
    flag.outline_modulate = INK

func market() -> void:
    b(48,.021,24,35,.038,12.5,PAVEMENT)
    var titles := ["烤苕皮","冰豆花","糯米鸡","鲜榨果汁","烤串"]
    for j in 5:
        var x := 48+(j-2)*5
        stall(x,23,SEA if j%2 else BRICK,titles[j])
        for off in [-1.55,1.55]:
            cycle.bulb(self,Vector3(x+off,2.32,24),Vector3(.22,.29,.22),Color("ffec99"))
    for x in [34,62]:
        b(x,2.61,25,.18,5.21,.18,INK)
    for i in 27:
        var x := 35.0+i
        var y := 4.05 + pow((i-13)/13.0,2)*.84
        b(x,y,25,1.051,.035,.035,INK)
        cycle.bulb(self,Vector3(x,y-.225,25),Vector3(.287,.411,.287),Color("ffc053") if i%2 else Color("ec6442"))
    b(48,4.28,25.2,4.81,1.096,.226,INK)
    label(48,4.28,25.33,"后 街 夜 市",.56)
    b(48,.049,28,3.54,.047,1.7,SEA)
    for x in [36,42,54,60]:
        bench(x,29.42,PI)
        tree(x,38.8,1.03,x<47)

func city() -> void:
    for i in range(-4,5):
        for d in [-1,1]:
            var levels := rng.randi_range(4,9)
            var x := i*24.0
            var z: float = d*rng.randf_range(77,94)
            var h := levels*3.2
            b(x,.5*h,z,20,h,16,Color("bbbcba") if i%3 else Color("c0aa95"))
            for j in range(levels):
                b(x,1.8+j*3.2,z-d*8.09,18.3,1.6,.20,Color("80959f"))
            b(x,h+.88,z,6,1.8,8,LIGHT)
    for d in [-1,1]:
        for i in range(-2,3):
            var h := rng.randf_range(13,30)
            b(d*95,h*.5,i*25,13,h,19,Color("b2bebb"))
            for j in range(int(h/3.6)):
                b(d*88.45,2.23+j*3.6,i*25,.26,1.37,16,Color("7d9999"))
    for i in range(40):
        var a := i*TAU/40
        part("leaf",Vector3(115*cos(a),0,108*sin(a)),Vector3(31,26,26),Color("769d82"))

func walkers() -> void:
    var routes := [
        [Vector2(-120,-128),Vector2(40,-128)],
        [Vector2(20,-40),Vector2(150,-40)],
        [Vector2(-90,-70),Vector2(-90,-10)],
        [Vector2(40,-110),Vector2(40,-40)],
        [Vector2(-40,-20),Vector2(60,-20)],
        [Vector2(75,-50),Vector2(75,-10)],
        [Vector2(-83,-40),Vector2(-83,-8)],
        [Vector2(100,-20),Vector2(170,-20)]
    ]
    for i in routes.size():
        var person = Student.new()
        person.build(self,i+2,true)
        add_child(person)
        pedestrians.append([person,routes[i][0],routes[i][1],rng.randf_range(0,120)])
    for i in range(5):
        var person = Student.new()
        person.build(self,i+2,true)
        add_child(person)
        person.position = Vector3(-86.2 if i<2 else -80.6,0,-22.98 - (i if i<2 else i-2)*1.03)
        person.model.rotation.y = PI
        person.target_yaw = PI

func update_props(lesson, track_index: int) -> void:
    device.visible = lesson.drive == 0 and not lesson.incident_here("usb")
    if not scenes.debating:
        projector(lesson)
    checkpoint.visible = track_index > 0
    if checkpoint.visible:
        checkpoint.position = Places.xyz(Places.ROUTE[track_index])
        var d: Vector2 = Places.ROUTE[track_index]-Places.ROUTE[track_index-1]
        checkpoint.rotation.y = atan2(d.x,d.y)

func projector(lesson) -> void:
    var ready: bool = lesson.powered and lesson.hdmi
    var loaded: bool = lesson.drive == -1
    projector_light.material_override = material(GREEN if ready else GOLD)
    display.material_override = material(Color("157875") if ready and loaded else INK)
    caption.position=class_caption
    caption.pixel_size=.405/64.0
    if not lesson.powered:
        caption.text = "投影待机"
    elif lesson.incident_here("console"):
        caption.text = "无信号   /   检查设备"
    elif not ready:
        caption.text = "VGA   /   无信号"
    elif not loaded:
        caption.text = "HDMI   /   等待 U 盘"
    elif lesson.incident_here("stage"):
        caption.text = "随堂提问   /   哪队更快？"
    elif lesson.completed:
        caption.text = "谢谢大家！"
    else:
        caption.text = "嘉会园排队调查\n小 组 展 示"

func terrain_plan() -> void:
    var ground := MeshInstance3D.new()
    var plane := PlaneMesh.new()
    plane.size = Plan.HALF * 2.0
    ground.mesh = plane
    ground.position = Vector3(0, 0.0, 0)
    var mat := StandardMaterial3D.new()
    mat.albedo_texture = load("res://assets/hubu_ground.png")
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
    ground.material_override = mat
    add_child(ground)
    solid(Vector3(0, -0.25, 0), Vector3(Plan.HALF.x * 2.0, 0.5, Plan.HALF.y * 2.0))
    var hx := Plan.HALF.x
    var hz := Plan.HALF.y
    solid(Vector3(hx, 3, 0), Vector3(1.2, 8, hz * 2.0))
    solid(Vector3(-hx, 3, 0), Vector3(1.2, 8, hz * 2.0))
    solid(Vector3(0, 3, hz), Vector3(hx * 2.0, 8, 1.2))
    solid(Vector3(0, 3, -hz), Vector3(hx * 2.0, 8, 1.2))
    # 沙湖在西南，挡住下水。
    solid(Vector3(-150, 0.4, 150), Vector3(150, 1.2, 70))

func raise_plan() -> void:
    var palette := {
        "teach": Color("e2b07a"),
        "dorm": Color("8fbf8a"),
        "food": Color("9ec9de"),
        "gym": Color("7eaea0"),
        "home": Color("b7cfc0"),
        "other": Color("e2b7b4"),
        "market": Color("e7b3b6"),
        "lawn": Color("c5dc62"),
        "court": Color("6faf78")
    }
    for building in Plan.BUILDINGS:
        var color: Color = palette.get(building.kind, Color("d7c2a4"))
        var height: float = building.h
        if building.kind in ["lawn", "court"]:
            height = 0.08
        var cells: Dictionary = filled_cells(building)
        if hollow.has(building.name):
            raise_shell(cells, color, height, hollow[building.name])
            raise_flat(cells, PAVEMENT, 0.028, 0.036)
            name_building(building)
            continue
        raise_cells(cells, color, height, height > 1.0, 0.0)
        if building.name == "3号教学楼":
            raise_flat(u_court(cells), PAVEMENT, 0.022, 0.028)
        name_building(building)
    for track in Plan.TRACKS:
        draw_track(track)
    for mark in Plan.MARKS:
        var pixel: Vector2 = mark[1]
        var at: Vector2 = Plan.to_world(pixel.x, pixel.y)
        var tag := text3d(Vector3(at.x, 4.2, at.y), mark[0], 3.1, Color("1d3b34"))
        tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
        tag.no_depth_test = true
        tag.visibility_range_end = 0.0
        tag.outline_size = 16
        tag.outline_modulate = Color("fff8ea")

func filled_cells(building: Dictionary) -> Dictionary:
    var filled := {}
    var min_x := 99999
    var max_x := -99999
    var min_y := 99999
    var max_y := -99999
    for strip in building.strips:
        for y in range(int(strip[1]), int(strip[3]) + 1):
            for x in range(int(strip[0]), int(strip[2]) + 1):
                filled[Vector2i(x, y)] = true
                min_x = mini(min_x, x)
                max_x = maxi(max_x, x)
                min_y = mini(min_y, y)
                max_y = maxi(max_y, y)
    var outside := {}
    var queue: Array[Vector2i] = [Vector2i(min_x - 1, min_y - 1)]
    outside[Vector2i(min_x - 1, min_y - 1)] = true
    var head := 0
    while head < queue.size():
        var cell: Vector2i = queue[head]
        head += 1
        for step in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
            var next: Vector2i = cell + step
            if next.x < min_x - 1 or next.x > max_x + 1 or next.y < min_y - 1 or next.y > max_y + 1:
                continue
            if outside.has(next) or filled.has(next):
                continue
            outside[next] = true
            queue.append(next)
    var holes: Array[Vector2i] = []
    for y in range(min_y, max_y + 1):
        for x in range(min_x, max_x + 1):
            var cell := Vector2i(x, y)
            if not filled.has(cell) and not outside.has(cell):
                holes.append(cell)
    if holes.size() > 0 and holes.size() <= 280:
        for cell in holes:
            filled[cell] = true
    return filled

func raise_cells(cells: Dictionary, color: Color, height: float, collide: bool, pad := 0.0) -> void:
    var rows := {}
    for cell in cells:
        if not rows.has(cell.y):
            rows[cell.y] = []
        rows[cell.y].append(cell.x)
    for y in rows:
        var xs: Array = rows[y]
        xs.sort()
        var start: int = xs[0]
        var prev: int = xs[0]
        for i in range(1, xs.size() + 1):
            var x: int = xs[i] if i < xs.size() else prev + 2
            if x == prev + 1:
                prev = x
                continue
            var a: Vector2 = Plan.to_world(start, y)
            var c: Vector2 = Plan.to_world(prev + 1, y + 1)
            var size := c - a
            var center := (a + c) * 0.5
            b(center.x, height * 0.5, center.y, size.x + pad, height, size.y + pad, color, collide)
            start = x
            prev = x

func raise_flat(cells: Dictionary, color: Color, y: float, h: float) -> void:
    var rows := {}
    for cell in cells:
        if not rows.has(cell.y):
            rows[cell.y] = []
        rows[cell.y].append(cell.x)
    for yrow in rows:
        var xs: Array = rows[yrow]
        xs.sort()
        var start: int = xs[0]
        var prev: int = xs[0]
        for i in range(1, xs.size() + 1):
            var x: int = xs[i] if i < xs.size() else prev + 2
            if x == prev + 1:
                prev = x
                continue
            var a: Vector2 = Plan.to_world(start, yrow)
            var c: Vector2 = Plan.to_world(prev + 1, yrow + 1)
            var size := c - a
            var center := (a + c) * 0.5
            b(center.x, y, center.y, size.x, h, size.y, color, false)
            start = x
            prev = x

func u_court(cells: Dictionary) -> Dictionary:
    var court := {}
    var min_x := 99999
    var max_x := -99999
    var min_y := 99999
    var max_y := -99999
    for cell in cells:
        min_x = mini(min_x, cell.x)
        max_x = maxi(max_x, cell.x)
        min_y = mini(min_y, cell.y)
        max_y = maxi(max_y, cell.y)
    for y in range(min_y, max_y + 1):
        for x in range(min_x, max_x + 1):
            var cell := Vector2i(x, y)
            if cells.has(cell):
                continue
            var west := false
            var north := false
            var south := false
            for k in range(1, 48):
                if cells.has(Vector2i(x - k, y)):
                    west = true
                if cells.has(Vector2i(x, y - k)):
                    north = true
                if cells.has(Vector2i(x, y + k)):
                    south = true
            if west and north and south:
                court[cell] = true
    return court

func raise_shell(cells: Dictionary, color: Color, height: float, door: Vector2) -> void:
    var edge := {}
    for cell in cells:
        var open_side := false
        for step in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
            if not cells.has(cell + step):
                open_side = true
                break
        if not open_side:
            continue
        var at: Vector2 = Plan.to_world(cell.x + 0.5, cell.y + 0.5)
        if at.distance_to(door) <= 2.6:
            continue
        edge[cell] = true
    raise_cells(edge, color, height, true, 0.16)

func name_building(building: Dictionary) -> void:
    var tag := text3d(Vector3(building.c.x, maxf(building.h, 2.2) + 2.8, building.c.y), building.name, 3.4, Color("1d3b34"))
    tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    tag.no_depth_test = true
    tag.visibility_range_end = 0.0
    tag.outline_size = 16
    tag.outline_modulate = Color("fff8ea")

func draw_track(track: Dictionary) -> void:
    var yaw := -0.84 if track.name == "2号体育场" else 0.0
    var rx: float = track.size.x * 0.42
    var rz: float = track.size.y * 0.42
    for i in 48:
        var a := i * TAU / 48.0
        var local := Vector2(cos(a) * rx, sin(a) * rz).rotated(yaw)
        var p: Vector2 = track.c + local
        b(p.x, 0.06, p.y, 1.5, 0.05, 0.7, Color("d46a62"), false, -a - yaw)
    var tag := text3d(Vector3(track.c.x, 4.6, track.c.y), track.name, 3.4, Color("1d3b34"))
    tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    tag.no_depth_test = true
    tag.visibility_range_end = 0.0
    tag.outline_size = 16
    tag.outline_modulate = Color("fff8ea")

func plaza_plan() -> void:
    var c := Vector2(28.32, -82.32)
    cylinder(Vector3(c.x, 0.33, c.y), 3.4, 0.66, LIGHT)
    cylinder(Vector3(c.x, 0.68, c.y), 3.1, 0.08, Color("5cbbbf"))
    solid(Vector3(c.x, 0.48, c.y), Vector3(6.2, 0.96, 6.2), 0.0, 2)
    stall(c.x - 3.2, c.y + 8.4, SEA, "摄影社  /  招新", -1)
    club_banner = label(c.x - 3.2, 0.60, c.y + 7.5, "沙 湖 光 影", 0.38, CHALK, PI)
    label(c.x - 3.2, 2.05, c.y + 8.5, "校园摄影社", 0.345)

func stadium_plan() -> void:
    var start: Vector2 = Places.ROUTE[0]
    b(start.x, 1.96, start.y, 0.16, 3.96, 0.16, INK)
    b(start.x, 3.56, start.y, 4.6, 0.87, 0.23, SEA)
    label(start.x, 3.62, start.y + 0.16, "2 号体育场", 0.55)
    checkpoint = Node3D.new()
    add_child(checkpoint)
    checkpoint.visible = false
    for i in range(16):
        var a := i * TAU / 16.0
        var m := dynamic(checkpoint, "box", Vector3(cos(a) * 2.53, 0.13, sin(a) * 2.53), Vector3(0.26, 0.18, 0.84), Color("ffb133"))
        m.rotation.y = -a
    for i in [-1, 1]:
        dynamic(checkpoint, "tube", Vector3(i * 2.17, 1.43, 0), Vector3(0.154, 2.7, 0.154), GOLD)
    var flag := label(0, 3, 0, "通过这里", 0.53, CHALK)
    flag.reparent(checkpoint, false)
    flag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    flag.outline_size = 9
    flag.outline_modulate = INK

func market_plan() -> void:
    var c: Vector2 = Places.POINTS.market[0]
    b(c.x, 0.03, c.y, 34, 0.04, 16, PAVEMENT)
    var titles := ["烤苕皮", "冰豆花", "糯米鸡", "鲜榨果汁", "烤串"]
    for j in 5:
        var x: float = c.x + (j - 2) * 5.0
        stall(x, c.y - 1.2, SEA if j % 2 else BRICK, titles[j])
    label(c.x, 4.3, c.y + 1.4, "后 街 夜 市", 0.56)

func _process(delta: float) -> void:
    idle_time += delta
    if not device:
        return
    scenes.animate(idle_time,delta)
    sky_clouds.rotation.y = idle_time*.002
    if waves:
        waves.position.y = 1.35+sin(idle_time*2.8)*.087
    device.position.y = 1.165+sin(idle_time*2.88)*.075
    device.rotation.y = idle_time*1.12
    for data in pedestrians:
        var a: Vector2 = data[1]
        var bpos: Vector2 = data[2]
        var n: float = fposmod((idle_time+data[3])*1.4/a.distance_to(bpos),2.0)
        var d := (bpos-a).normalized()*(1 if n<1 else -1)
        data[0].position = Places.xyz(a.lerp(bpos,1.0-absf(n-1.0)))
        data[0].target_yaw = atan2(-d.x,-d.y)
        data[0].speed = 1.9
        data[0].pose(delta,false)
