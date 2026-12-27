@tool
extends EditorScenePostImport

# All expensive work runs on import. One resource per linked mesh, with small spatial batches.
# Source vertex coordinates are local to each mesh. Collections have identity transforms.
var root: Node3D
var district: String
var bodies: StaticBody3D
var cells := {}
var batches := {}
var visited := {}
var wall_faces := PackedVector3Array()


func _post_import(scene: Node) -> Object:
    root = scene
    district = get_source_file().get_file().get_basename()
    bodies = StaticBody3D.new()
    bodies.name = "Architecture"
    bodies.collision_mask = 0
    child(root, bodies)
    var source := scene.find_children("*", "MeshInstance3D")
    for instance: MeshInstance3D in source:
        if instance.mesh == null: continue
        tune(instance)
        collide(instance)
        group(instance)
    for group_key in batches:
        var items: Array = batches[group_key]
        if items.size() > 2: batch(items)
    for key in cells:
        triangle_shape(cells[key], bodies)
    if not wall_faces.is_empty():
        var fence := StaticBody3D.new()
        fence.name = "Perimeter"
        fence.collision_layer = 4
        fence.collision_mask = 0
        child(root, fence)
        triangle_shape(wall_faces, fence)
    root.set_meta("source_objects",source.size())
    root.set_meta("shared_meshes",visited.size())
    return root


func child(parent: Node, node: Node) -> void:
    parent.add_child(node, true)
    node.owner = root


func tune(obj: MeshInstance3D) -> void:
    var label := str(obj.name)
    if district == "grounds" or "蓝绿球场" in label or "广场 · 石铺装" in label:
        obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    if district == "canopy":
        obj.lod_bias = 0.32
        obj.visibility_range_end = 136.0
        if "Hedge" in label: obj.visibility_range_end = 67.0
    elif district == "apartments" or district == "fenghua":
        if "铁花" in label or "空调外机" in label:
            obj.visibility_range_end = 93.0
            obj.lod_bias = 0.46
        elif "标准窗" in label:
            obj.visibility_range_end = 225.0
    elif district == "courts":
        if "自行车" in label: obj.visibility_range_end = 93.0
        if "行道树" in label: obj.visibility_range_end = 295.0
    elif district == "buildings" and "细部" in label:
        obj.visibility_range_end = 290.0
    elif district == "retail" and "果品" in obj.mesh.resource_name:
        obj.visibility_range_end = 58.0
    elif district == "library":
        if "蒲葵" in label or "盆栽" in label: obj.visibility_range_end = 178.0
        if "题字" in label: obj.visibility_range_end = 216.0
    if obj.visibility_range_end > 0:
        obj.visibility_range_end_margin = 3.0
    if visited.has(obj.mesh): return
    visited[obj.mesh] = true
    for s in obj.mesh.get_surface_count():
        var mat := obj.mesh.surface_get_material(s) as StandardMaterial3D
        if not mat: continue
        mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
        var title := mat.resource_name
        if " leaf" in title:
            mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
            mat.alpha_scissor_threshold = 0.38
            mat.cull_mode = BaseMaterial3D.CULL_DISABLED
            mat.metallic = 0.0
            mat.metallic_specular = 0.12
            mat.emission_energy_multiplier = 0.048
            mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
        elif title in ["C | 蓝色丙烯酸","C | 蓝场副样","C | 绿色拼区"]:
            # Suppress the white grazing-angle reflection over the painted acrylic.
            mat.metallic_specular = 0.0
            mat.roughness = 0.69
            mat.albedo_color = Color("7092d0") if "蓝" in title else Color("8eafbd")
        elif title == "F | 门厅 · 清透夹层玻璃":
            mat.albedo_color = Color("2144429e")
            mat.metallic = 0.15
        elif title == "F | 蓝玻璃":
            mat.albedo_color = Color("265778e6")
            mat.metallic = 0.27
        elif title == "F | 弧幕":
            mat.albedo_color = Color("385f60e3")
            mat.metallic = 0.22
        elif title == "G | 街景反射玻璃":
            mat.albedo_color = Color("2033398a")
        elif title.begins_with("G | ") and mat.normal_enabled:
            mat.normal_scale = 0.62
        if mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS:
            mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA


func group(obj: MeshInstance3D) -> void:
    # Keep trees individually culled, especially on the narrow, densely planted street.
    if district == "canopy" or district == "library" or district == "buildings": return
    var scale_m := 28.0 if district == "apartments" else 22.0
    var p := obj.transform * obj.get_aabb().get_center()
    var key := [obj.mesh, floori(p.x / scale_m), floori(p.z / scale_m), obj.visibility_range_end]
    if not batches.has(key): batches[key] = []
    batches[key].append(obj)


func batch(items: Array) -> void:
    var first: MeshInstance3D = items.front()
    var mm := MultiMesh.new()
    mm.transform_format = MultiMesh.TRANSFORM_3D
    mm.mesh = first.mesh
    mm.instance_count = items.size()
    var target := preload("res://scripts/world/linked_batch.gd").new()
    target.name = "Batch_" + first.name
    target.cast_shadow = first.cast_shadow
    target.lod_bias = first.lod_bias
    target.visibility_range_end = first.visibility_range_end
    target.visibility_range_end_margin = first.visibility_range_end_margin
    for i in items.size():
        var original: MeshInstance3D = items[i]
        target.poses.append(original.transform)
        mm.set_instance_transform(i, original.transform)
        original.get_parent().remove_child(original)
        original.free()
    target.multimesh = mm
    child(root, target)


func collision_shape(parent: StaticBody3D, shape: Shape3D, pose := Transform3D.IDENTITY) -> void:
    var node := CollisionShape3D.new()
    node.shape = shape
    node.transform = pose
    child(parent, node)


func triangle_shape(points: PackedVector3Array, body: StaticBody3D) -> void:
    var shape := ConcavePolygonShape3D.new()
    shape.backface_collision = true
    shape.set_faces(points)
    collision_shape(body, shape)


func box_at(frame: Transform3D, center: Vector3, size: Vector3) -> void:
    var box := BoxShape3D.new()
    box.size = size
    collision_shape(bodies, box, frame.translated_local(center))


func trunk(location: Vector3, radius: float) -> void:
    var shape := CylinderShape3D.new()
    shape.radius = radius
    shape.height = 4.2
    collision_shape(bodies,shape,Transform3D(Basis.IDENTITY,location+Vector3.UP*2.1))


func ramp(frame: Transform3D, a: Vector3, b: Vector3, travel: Vector3) -> void:
    var tri := PackedVector3Array([a,b,b+travel,a,b+travel,a+travel])
    triangle_shape(frame*tri, bodies)


func occluder(points: PackedVector3Array) -> void:
    # Use only closed, opaque OSM shells. Windows, balconies and open halls never occlude.
    var indices := PackedInt32Array()
    indices.resize(points.size())
    for i in indices.size(): indices[i] = i
    var geometry := ArrayOccluder3D.new()
    geometry.set_arrays(points, indices)
    var node := OccluderInstance3D.new()
    node.occluder = geometry
    child(root, node)


func collide(obj: MeshInstance3D) -> void:
    var key := str(obj.name)
    var frame := obj.transform
    if district == "canopy":
        if "枝" in key and not "Hedge" in key:
            trunk(obj.position,0.203 if "Magnolia" in key else 0.306)
        return
    if "自行车" in key:
        box_at(frame,Vector3(0,0.445,0),Vector3(1.60,0.86,0.38))
        return
    if "行道树" in key:
        trunk(obj.position,0.21)
        return
    if "空调外机" in key:
        if obj.position.y < 2.4:
            box_at(frame,obj.get_aabb().get_center(),obj.get_aabb().size)
        return
    if "铁花" in key or "题字" in key or "细部_" in key or "果品" in obj.mesh.resource_name:
        return
    var world_box := frame * obj.get_aabb()
    var max_y := 13.0 if district == "library" else 8.5
    if world_box.position.y > max_y: return
    if district == "grounds" and not ("场地" in key or "道路" in key or "绿地" in key or "用地" in key or "运动场" in key or "球场" in key):
        return
    if district == "grounds" and "线" in key: return
    var stairs := "三十级踏步" in key
    var steel := "外钢梯" in key
    if stairs:
        # Actual stone steps: 30 risers, 0.154 m high. The slope stops at the platform.
        ramp(frame, Vector3(8,0.094,15.55), Vector3(24,0.094,15.55), Vector3(0,4.526,-10.55))
    if steel:
        ramp(frame, Vector3(22.03,0.19,-2.81),Vector3(22.03,0.19,-1.47),Vector3(-5.36,3.78,0))
    var coords := Vector2i(floori(world_box.get_center().x/48.),floori(world_box.get_center().z/48.))
    var buffer: PackedVector3Array = cells.get(coords,PackedVector3Array())
    var faces := obj.mesh.get_faces()
    var outer := district == "buildings"
    var base := district == "grounds" and key.ends_with("场地")
    if outer and not "风华园" in key and not "未命名" in key:
        occluder(frame*faces)
    for i in range(0,faces.size(),3):
        var center := (faces[i]+faces[i+1]+faces[i+2])/3.
        if stairs and center.x > 8.0 and center.x < 24.0 and center.z > 4.99: continue
        if steel and center.x > 16.65 and center.x < 21.99 and center.z < -1.45 and center.z > -2.83:
            if absf(center.y - (22.02 - center.x)*0.727 - 0.14) < 0.33: continue
        var a := frame*faces[i]
        var b := frame*faces[i+1]
        var c := frame*faces[i+2]
        if minf(a.y,minf(b.y,c.y)) > max_y: continue
        var cross := (b-a).cross(c-a)
        # Skip text strokes, screws and joints. Keep walls, columns and both sides of glazing.
        if cross.length_squared() < 0.00028: continue
        if base and absf(cross.y)<0.00001:
            for pt in [a,b,c]:
                pt.y = 5.8 if pt.y > -1 else -0.6
                wall_faces.push_back(pt)
        buffer.append(a)
        buffer.append(b)
        buffer.append(c)
    if not buffer.is_empty(): cells[coords] = buffer

