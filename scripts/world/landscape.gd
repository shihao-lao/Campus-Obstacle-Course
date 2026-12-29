@tool
extends Node3D

# Reversible additions to the simplified surroundings of the model. Keep the original
# trees and seats linked to the woodland and courts, including their imported mesh LODs.
@export var plan: Resource
@export var enabled := true
@export var plantings := true
@export var road_furniture := true
@export var signs := true
@export var sports := true
const CELL := 76.0
const FOREST_RANGE := 338.0
const STREET_RANGE := 224.0
const NET = preload("res://shaders/goal_net.gdshader")
var parts := {}
var groups := {}
var bodies := {}
var lettering := SystemFont.new()


func _ready() -> void:
    if not enabled or not plan: return
    lettering.font_names = PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","SimHei"])
    lettering.font_weight = 700
    horizon()
    forecourt()
    if plantings: plant()
    if road_furniture:
        lights()
        pavement()
    if signs: porches()
    if sports:
        # Both football goals and auxiliary frames now come from J16.
        tennis()
    flush_batches()
    parts.clear()
    groups.clear()
    bodies.clear()


func forecourt() -> void:
    # Continue the pavement beyond the playable outline at the north gate.
    # This visual strip is behind the physical boundary of the original road.
    var street:=get_node_or_null("../MainGate/Gate")
    if not street: return
    var road:=street.find_child("v2243 *",true,false) as MeshInstance3D
    if not road: return
    var sidewalk:=BoxMesh.new()
    sidewalk.size=Vector3(52.,.16,22.)
    var asphalt:=road.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
    asphalt.uv1_scale=Vector3(8.,3.4,1.)
    sidewalk.material=asphalt
    var apron:=MeshInstance3D.new()
    apron.name="NorthStreet"
    apron.mesh=sidewalk
    apron.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    apron.transform=Transform3D(Basis(Vector3.UP,.76285),Vector3(-164.276,-.112,-280.728))
    apron.position+=Vector3(-.691,0.,-.72284)*22.98
    add_child(apron)


func horizon() -> void:
    var plane := PlaneMesh.new()
    plane.size = Vector2(2500,2500)
    plane.material = finish("798658")
    var background := MeshInstance3D.new()
    background.name = "DistantGround"
    background.mesh = plane
    background.position.y = -0.175
    background.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(background)


func finish(hex: String, metallic := 0.0) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = Color(hex)
    material.roughness = .82 - metallic*.50
    material.metallic = metallic
    return material


func primitive(key: String, hex: String, cylinder := false, metal := 0.) -> Mesh:
    if parts.has(key): return parts[key]
    var mesh: PrimitiveMesh
    if cylinder:
        var pole := CylinderMesh.new()
        pole.radial_segments = 10
        pole.rings = 0
        pole.height = 1.
        mesh = pole
    else:
        mesh = BoxMesh.new()
    mesh.material = finish(hex,metal)
    mesh.resource_name = key
    parts[key] = mesh
    return mesh


func cell(p: Vector3) -> Vector2i:
    return Vector2i(floori(p.x/CELL),floori(p.z/CELL))


func instance(mesh: Mesh, pose: Transform3D, end: float, shadows := true) -> void:
    # The dense street trees need a tighter culling box than benches and lamps.
    var step := CELL*.5 if end==STREET_RANGE else CELL
    var plot := Vector2i(floori(pose.origin.x/step),floori(pose.origin.z/step))
    var key := [mesh,plot,end,shadows,step]
    if not groups.has(key): groups[key]=[]
    groups[key].append(pose)


func flush_batches() -> void:
    for key in groups:
        var poses: Array = groups[key]
        var mm := MultiMesh.new()
        mm.transform_format = MultiMesh.TRANSFORM_3D
        mm.mesh = key[0]
        mm.instance_count = poses.size()
        var origin: Vector3 = Vector3(key[1].x+.5,0,key[1].y+.5)*key[4]
        for i in poses.size():
            var pose: Transform3D = poses[i]
            pose.origin -= origin
            mm.set_instance_transform(i,pose)
        var item := MultiMeshInstance3D.new()
        item.name = "Plots_" + mm.mesh.resource_name.validate_node_name()
        item.position = origin
        item.multimesh = mm
        item.visibility_range_end = key[2]
        item.visibility_range_end_margin = 6.
        item.lod_bias = .54 if key[2]==FOREST_RANGE else .85
        if key[2]==STREET_RANGE:
            item.lod_bias=.33 if "bark" in mm.mesh.resource_name else .52
        if key[2] in [STREET_RANGE,FOREST_RANGE]: item.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
        if not key[3]: item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(item)


func collision(pose: Transform3D, size: Vector3, round_shape := false) -> void:
    var key := cell(pose.origin)
    if not bodies.has(key):
        var body := StaticBody3D.new()
        body.collision_mask = 0
        body.name = "Obstacles_%d_%d"%[key.x,key.y]
        add_child(body)
        bodies[key]=body
    var node := CollisionShape3D.new()
    if round_shape:
        var pole := CylinderShape3D.new()
        pole.height = size.y
        pole.radius = size.x*.5
        node.shape = pole
    else:
        var cube := BoxShape3D.new()
        cube.size = size
        node.shape = cube
    node.transform = pose.orthonormalized()
    bodies[key].add_child(node)


func frame(data: PackedFloat32Array, i: int) -> Transform3D:
    return Transform3D(Basis(Vector3.UP,data[i+3]),Vector3(data[i],data[i+1],data[i+2]))


func plant() -> void:
    var court := get_node_or_null("../BasketballCourts/Courts")
    var separate := not is_instance_valid(court)
    if separate: court = load("res://assets/models/hubu/courts.glb").instantiate()
    var source := {}
    for obj in court.find_children("*","GeometryInstance3D",true,false):
        var mesh: Mesh
        if obj is MultiMeshInstance3D: mesh=obj.multimesh.mesh
        if obj is MeshInstance3D: mesh=obj.mesh
        if not mesh: continue
        for term in ["行道树 0","行道树 1","木条长椅"]:
            if term in mesh.resource_name: source[term]=mesh
    if separate: court.free()
    # Match the secondary streets to the two species in the park. These
    # are references to the existing imported arrays and cutout materials.
    var forest:=get_node_or_null("../LibraryGardens/Woodland")
    var species:={}
    if forest:
        for obj in forest.find_children("*","GeometryInstance3D",true,false):
            var mesh:Mesh
            if obj is MultiMeshInstance3D: mesh=obj.multimesh.mesh
            if obj is MeshInstance3D: mesh=obj.mesh
            if not mesh: continue
            for term in ["J16 TG CamphorC bark","J16 TG CamphorC leaf","L18 PlaneA bark","L18 PlaneA leaf"]:
                if term in mesh.resource_name: species[term]=mesh
            if species.size()==4: break
    if not source.has("行道树 0") or not source.has("木条长椅"):
        push_error("Courts tree or seat is missing. Check the GLB import.")
        return
    var soil:=primitive("TreePit","5c4831")
    var edge:=primitive("Kerb","aaa397")
    var trees: PackedFloat32Array = plan.trees
    for i in range(0,trees.size(),6):
        var pose := frame(trees,i)
        var s := trees[i+4]
        if pose.origin.y>-.15 and species.size()==4:
            var plane:=trees[i+5]>.5
            var label:="L18 PlaneA" if plane else "J16 TG CamphorC"
            var stem:=pose.scaled_local(Vector3.ONE*s*(.685 if plane else .85))
            instance(species[label+" bark"],stem,STREET_RANGE)
            instance(species[label+" leaf"],stem,STREET_RANGE)
            if pose.origin.y<-.08:
                # Align the inset soil and its flush paving border to the road grid.
                var pit:=Transform3D(Basis(Vector3.UP,.763),pose.origin)
                part(soil,pit,Vector3(0.,.001,0.),Vector3(1.32,.012,1.32),80.,false)
                for sign_i in [-1.,1.]:
                    part(edge,pit,Vector3(.71*sign_i,.006,0.),Vector3(.1,.021,1.52),80.,false)
                    part(edge,pit,Vector3(0.,.006,.71*sign_i),Vector3(1.32,.021,.1),80.,false)
        else:
            instance(source["行道树 0"],pose.scaled_local(Vector3.ONE*s),FOREST_RANGE)
        if pose.origin.y > -.15:
            collision(pose.translated_local(Vector3.UP*1.9*s),Vector3(.42,3.8,.42)*s,true)
    var seats: PackedFloat32Array = plan.seats
    for i in range(0,seats.size(),6):
        var pose := frame(seats,i)
        instance(source["木条长椅"],pose,134.)
        collision(pose.translated_local(Vector3.UP*.25),Vector3(2.12,.5,.54))
        collision(pose.translated_local(Vector3(0,.68,-.23)),Vector3(2.12,.38,.07))


func part(mesh: Mesh, base: Transform3D, pos: Vector3, size: Vector3, end := 185., shadows := true) -> void:
    instance(mesh,base.translated_local(pos).scaled_local(size),end,shadows)


func lights() -> void:
    var post := primitive("Bronze","425458",true,.44)
    var cap := primitive("RainCap","2b4246",true,.26)
    var globe := primitive("MilkGlass","f7e5bc",true)
    var lamps: PackedFloat32Array = plan.lamps
    for i in range(0,lamps.size(),6):
        var base := frame(lamps,i)
        part(post,base,Vector3.UP*.26,Vector3(.26,.54,.26))
        part(post,base,Vector3.UP*2.46,Vector3(.109,4.1,.109))
        part(cap,base,Vector3.UP*4.53,Vector3(.28,.10,.28))
        part(globe,base,Vector3.UP*4.77,Vector3(.39,.39,.39))
        part(cap,base,Vector3.UP*5.,Vector3(.55,.08,.55))
        collision(base.translated_local(Vector3.UP*2.4),Vector3(.18,4.8,.18),true)


func pavement() -> void:
    var marking := primitive("EdgeLine","e8dfc8")
    var stone := primitive("Stone","918f86")
    var rail := primitive("Rail","465353",false,.54)
    for outdoor in [false,true]:
        var points: PackedFloat32Array = plan.borders if outdoor else plan.streets
        for i in range(0,points.size(),4):
            var a := Vector3(points[i],0,points[i+1])
            var b := Vector3(points[i+2],0,points[i+3])
            var length := a.distance_to(b)
            var pose := Transform3D(Basis(Vector3.UP,atan2(a.z-b.z,b.x-a.x)),(a+b)*.5)
            if outdoor:
                # H14 already includes the stone curb and traffic rails.
                if pose.origin.distance_to(Vector3(-164.276,0.,-280.728))<29.: continue
                part(stone,pose,Vector3.UP*.03,Vector3(length,.30,.26),345.)
                part(rail,pose,Vector3.UP*1.12,Vector3(length,.066,.075),345.)
                part(rail,pose,Vector3.UP*.56,Vector3(length,.049,.046),345.)
                var count := ceili(length/2.6)
                for j in count:
                    part(rail,pose,Vector3(length*(float(j)/count-.5),.64,0),Vector3(.085,1.,.085),345.)
            else:
                part(marking,pose,Vector3.UP*(-.022),Vector3(length,.004,.092),184.,false)


func porches() -> void:
    var granite := primitive("DoorSurround","989387")
    var glass := primitive("DoorGlass","295568",false,.42)
    var metal := primitive("DoorBars","a1b2ae",false,.65)
    var bands := [primitive("Pine","19514a"),primitive("Cobalt","2e4c62"),primitive("Ochre","855844")]
    var doors: PackedFloat32Array = plan.entrances
    for i in range(0,doors.size(),6):
        var pose := frame(doors,i)
        var enamel: Mesh = bands[int(doors[i+5])]
        part(granite,pose,Vector3(0,1.46,-.10),Vector3(4.66,2.98,.42))
        part(glass,pose,Vector3(0,1.29,.135),Vector3(4.02,2.50,.065))
        for x in [-2.,-1.,0.,1.,2.]:
            part(metal,pose,Vector3(x,1.30,.18),Vector3(.052,2.51,.042),99.)
        for y in [.10,2.17]:
            part(metal,pose,Vector3(0,y,.18),Vector3(4.,.086,.044),99.)
        for x in [-.12,.12]:
            part(metal,pose,Vector3(x,1.12,.258),Vector3(.04,.49,.128),59.)
        part(enamel,pose,Vector3(0,2.806,.45),Vector3(4.92,.54,1.47))
        part(metal,pose,Vector3(0,3.096,.45),Vector3(5.0,.052,1.51))
        collision(pose.translated_local(Vector3(0,1.3,-.03)),Vector3(4.61,2.6,.49))
        collision(pose.translated_local(Vector3(0,2.82,.45)),Vector3(4.92,.58,1.47))
        var title: String = plan.entrance_names[i/6]
        if title.is_empty(): continue
        var sign := Label3D.new()
        sign.text = title
        sign.font = lettering
        sign.font_size = 62
        sign.pixel_size = minf(.00525,4.4/(title.length()*64.0))
        sign.outline_size = 0
        sign.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        sign.visibility_range_end = 62.
        sign.transform = pose.translated_local(Vector3(0,2.806,1.198))
        add_child(sign)


func tennis() -> void:
    var band := primitive("Tape","dfdfd7")
    var post := primitive("SidePost","1c3f37",true,.29)
    var panel := QuadMesh.new()
    panel.size = Vector2.ONE
    panel.resource_name = "TennisNet"
    var mesh := ShaderMaterial.new()
    mesh.shader = NET
    mesh.set_shader_parameter("cord",Vector3(.024,.039,.033))
    panel.material = mesh
    var north := Transform3D(Basis(Vector3.UP,deg_to_rad(-136.1)),Vector3(166.05,-.055,-550.78))
    var courts := [Transform3D(Basis(Vector3.UP,deg_to_rad(48.)),Vector3(-8.3,-.055,77.94))]
    for i in 6:
        courts.append(north.translated_local(Vector3((i-2.5)*18.2,0,0)))
    for court: Transform3D in courts:
        part(panel,court,Vector3.UP*.52,Vector3(12.8,.87,1.),58.,false)
        part(band,court,Vector3.UP*.956,Vector3(12.8,.058,.035),88.)
        for x in [-6.4,6.4]:
            part(post,court,Vector3(x,.535,0),Vector3(.086,1.07,.086),88.)
        collision(court.translated_local(Vector3.UP*.49),Vector3(12.86,.98,.08))

