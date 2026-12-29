extends Node3D

# Only the occupied vehicle uses articulated meshes. Keep original vertices,
# normals, materials and UVs. Repartition triangle indices by connected piece.
enum Part { FRAME, REAR, FRONT, BAR }
var cache := {}
var wheels: Array[MeshInstance3D] = []
var bars := MeshInstance3D.new()
var frame := MeshInstance3D.new()
var pads: Array[MeshInstance3D] = []
var cranks: Array[MeshInstance3D] = []
var hubs: Array[Vector3] = []
var radius := .32
var stem := Vector3.ZERO
var grip := Vector3.ZERO
var seat := Vector3.ZERO
var deck_height := 0.
var forward_bend := 0.
var crank := Vector3.ZERO
var spin := 0.
var steering := Transform3D.IDENTITY

func _ready() -> void:
    add_child(frame)
    add_child(bars)
    var pad := BoxMesh.new()
    pad.size = Vector3(.104,.027,.09)
    pad.material = StandardMaterial3D.new()
    pad.material.albedo_color = Color("3b4243")
    var rod := BoxMesh.new()
    rod.size = Vector3(.026,.026,.224)
    rod.material = pad.material
    for i in 2:
        var arm := MeshInstance3D.new()
        arm.mesh = rod
        cranks.append(arm)
        add_child(arm)
        var wheel := MeshInstance3D.new()
        wheels.append(wheel)
        add_child(wheel)
        var pedal := MeshInstance3D.new()
        pedal.mesh = pad
        pads.append(pedal)
        add_child(pedal)
    hide()

func profile(bike) -> String:
    if bike.bounds.size.z>bike.bounds.size.x: return "L18"
    if bike.electric: return "K17"
    return "I15" if "I15" in bike.mesh.resource_name else "C"

func bind(bike) -> void:
    var kind := profile(bike)
    deck_height = 0.
    match kind:
        "C":
            hubs = [Vector3(0,.321,.541),Vector3(0,.321,-.541)]
            grip = Vector3(.238,.994,-.307)
            seat = Vector3(0,.951,.177)
            forward_bend = .70
        "I15":
            hubs = [Vector3(0,.341,.53),Vector3(0,.341,-.53)]
            grip = Vector3(.25,.946,-.28)
            seat = Vector3(0,.901,.157)
            forward_bend = .68
        "L18":
            hubs = [Vector3(0,.228,.54),Vector3(0,.228,-.56)]
            grip = Vector3(.273,.936,-.32)
            seat = Vector3(0,.737,.153)
            deck_height = .318
            forward_bend = .36
        "K17":
            hubs = [Vector3(0,.243,.609),Vector3(0,.243,-.611)]
            grip = Vector3(.293,1.01,-.439)
            seat = Vector3(0,.805,.105)
            deck_height = .294
            forward_bend = .55
    radius = hubs[0].y
    stem = Vector3(0.,0.,grip.z)
    crank = Vector3(0.,.366,.044)
    if not cache.has(bike.mesh): cache[bike.mesh] = split(bike,kind)
    var meshes: Array = cache[bike.mesh]
    frame.mesh = meshes[Part.FRAME]
    bars.mesh = meshes[Part.BAR]
    wheels[0].mesh = meshes[Part.REAR]
    wheels[1].mesh = meshes[Part.FRONT]
    for pad in pads+cranks: pad.visible = not bike.electric
    spin = 0.
    show()

func classify(kind: String, surface: int, box: AABB) -> Part:
    var center := box.get_center()
    var wheel := Part.FRONT if center.z<0. else Part.REAR
    match kind:
        "C","I15":
            if surface<=1 and box.end.y<(.652 if kind=="C" else .70): return wheel
            if center.z<-.24 and box.end.y>.90: return Part.BAR
        "L18":
            # The footboard shares the wheel material and sits below axle + radius.
            if surface<=2 and box.end.y<.49 and absf(center.z)>.4: return wheel
            if center.z<-.25 and box.position.y>.80: return Part.BAR
        "K17":
            if surface<=2 and box.end.y<.50 and absf(center.z)>.4: return wheel
            if center.z<-.35 and box.position.y>.70: return Part.BAR
    return Part.FRAME

func split(bike, kind: String) -> Array:
    var result := [ArrayMesh.new(),ArrayMesh.new(),ArrayMesh.new(),ArrayMesh.new()]
    var source: Mesh = bike.mesh
    var axis := Basis(Vector3.UP,bike.alignment)
    for s in source.get_surface_count():
        var a := source.surface_get_arrays(s)
        var vertices: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
        var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
        var tangents = a[Mesh.ARRAY_TANGENT]
        var indices = a[Mesh.ARRAY_INDEX]
        if indices == null: indices = range(vertices.size())
        for i in vertices.size():
            vertices[i] = axis*vertices[i]-Vector3.UP*bike.bounds.position.y
            normals[i] = axis*normals[i]
            if tangents:
                var t := axis*Vector3(tangents[4*i],tangents[4*i+1],tangents[4*i+2])
                for j in 3: tangents[4*i+j] = t[j]
        a[Mesh.ARRAY_VERTEX] = vertices
        a[Mesh.ARRAY_NORMAL] = normals
        a[Mesh.ARRAY_TANGENT] = tangents
        var adjacent := {}
        for i in range(0,indices.size(),3):
            for j in 3:
                var v := vertices[indices[i+j]]
                if not adjacent.has(v): adjacent[v] = []
                adjacent[v].append(i)
        var groups := [[],[],[],[]]
        var visited := {}
        for i in range(0,indices.size(),3):
            if visited.has(i): continue
            var pending := [i]
            var piece := []
            var bounds := AABB(vertices[indices[i]],Vector3.ZERO)
            while not pending.is_empty():
                var k: int = pending.pop_back()
                if visited.has(k): continue
                visited[k] = true
                for j in 3:
                    var v := vertices[indices[k+j]]
                    piece.append(indices[k+j])
                    bounds = bounds.expand(v)
                    if adjacent.has(v):
                        pending.append_array(adjacent[v])
                        adjacent.erase(v)
            # The parked K17 has its side stand down. Omit it only while occupied.
            if kind=="K17" and s==1 and bounds.position.y<.01 and absf(bounds.get_center().z)<.3:
                continue
            groups[classify(kind,s,bounds)].append_array(piece)
        for part in groups.size():
            if groups[part].is_empty(): continue
            a[Mesh.ARRAY_INDEX] = PackedInt32Array(groups[part])
            var target: ArrayMesh = result[part]
            target.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
            var material := source.surface_get_material(s)
            # Keep sharp highlights off the spinning spokes. Parked copies share
            # the original material, so only edit the cached wheel copies.
            if part in [Part.FRONT,Part.REAR] and material is StandardMaterial3D:
                material = material.duplicate()
                material.roughness = maxf(material.roughness,.76)
                material.metallic_specular = minf(material.metallic_specular,.18)
            target.surface_set_material(target.get_surface_count()-1,material)
    return result

func pivot(at: Vector3, basis: Basis) -> Transform3D:
    return Transform3D(basis,at-basis*at)

func update(distance: float, turn: float, pedals: float) -> void:
    spin = wrapf(spin-distance/radius,-PI,PI)
    steering = pivot(stem,Basis(Vector3.UP,turn))
    bars.transform = steering
    for i in 2:
        var rotation := pivot(hubs[i],Basis(Vector3.RIGHT,spin))
        wheels[i].transform = steering*rotation if i else rotation
        var side := 1. if i else -1.
        var offset := Vector3(.136,-.142*sin(pedals),-.142*cos(pedals))*side
        pads[i].position = crank+offset
        cranks[i].position = crank+offset*.5
        cranks[i].basis = Basis(Quaternion(Vector3.FORWARD,offset.normalized()))
