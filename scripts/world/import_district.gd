@tool
extends EditorScenePostImport

# All expensive work runs on import. One resource per linked mesh, with small spatial batches.
# Source vertex coordinates are local to each mesh. Collections have identity transforms.
var crowns := preload("res://scripts/world/foliage_lod.gd").new()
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
        # V19 has stretched parent frames with a separate rotation below.
        # Flatten them only after Godot has read both components of the transform.
        var pivot := instance.get_parent() as Node3D
        if pivot and str(pivot.name).begins_with("Pivot_"):
            var pose := pivot.transform * instance.transform
            var group_node := pivot.get_parent()
            instance.owner=null
            pivot.remove_child(instance)
            child(group_node,instance)
            instance.transform=pose
            group_node.remove_child(pivot)
            pivot.free()
        tune(instance)
        if district=="gate" and (str(instance.name).begins_with("v2186 ") or str(instance.name).begins_with("v2187 ")):
            gate_leaf(instance)
            continue
        if district in ["market","innovation","halls","residence_east","gate","apartments","library","fenghua"] and instance.visibility_range_end==0.:
            wall_patches(instance)
        collide(instance)
        group(instance)
    for group_key in batches:
        var items: Array = batches[group_key]
        if items.size() > 2: batch(items)
    for key in cells:
        triangle_shape(cells[key], bodies)
    if district=="grounds":
        var border:=preload("res://scripts/world/campus_boundary.gd").POINTS
        for i in border.size():
            var p: Vector2=border[i]
            var q: Vector2=border[(i+1)%border.size()]
            var a:=Vector3(p.x,-.6,p.y)
            var b:=Vector3(q.x,-.6,q.y)
            var up:=Vector3.UP*6.4
            wall_faces.append_array(PackedVector3Array([a,b,b+up,a,b+up,a+up]))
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
    if district=="woodland":
        var foliage := label.to_lower()
        obj.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
        if "soil" in foliage:
            obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            obj.visibility_range_end=0. # The two triangles under the grass also define the pitch.
        elif "grass" in foliage or "lawn" in foliage:
            obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            obj.visibility_range_end=29.
            obj.lod_bias=.46
        elif "hedge" in foliage or "修剪球" in foliage:
            obj.visibility_range_end=86.
            obj.lod_bias=.33
        else:
            obj.visibility_range_end=337.
            obj.lod_bias=.30
        if "leaf" in foliage and not ("litter" in foliage or "palm" in foliage or "cycad" in foliage):
            var hedge:="hedge" in foliage or "修剪球" in foliage
            obj.mesh=crowns.build(obj.mesh,hedge)
            obj.lod_bias=.83
        if "litter" in foliage:
            obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            obj.visibility_range_end=41.
    elif district == "canopy":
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
    elif district in ["halls","innovation","market","residence_east","avenue","stadium","park","gardens","gate"]:
        if "单车" in label or "非机动车" in label or "电动车" in label or "外机" in label or "空调" in label:
            obj.visibility_range_end=92.
            obj.lod_bias=.45
        elif "勾花网" in label:
            obj.visibility_range_end=236.
            obj.lod_bias=.52
        elif "黄字" in label or "零散秋叶" in label:
            obj.visibility_range_end=68.
        elif "日思日睿" in label:
            obj.lod_bias=2.0
        elif (obj.transform*obj.get_aabb()).size.length()<3.:
            obj.visibility_range_end=108.
        if obj.get_aabb().size.y<.02 and absf(obj.transform.basis.y.y)>.97:
            obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    if obj.visibility_range_end > 0:
        obj.visibility_range_end_margin = 3.0
    if visited.has(obj.mesh): return
    visited[obj.mesh] = true
    for s in obj.mesh.get_surface_count():
        var mat := obj.mesh.surface_get_material(s) as StandardMaterial3D
        if not mat: continue
        mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
        var title := mat.resource_name
        if (" leaf" in title or title.begins_with("leaf") or district=="woodland") and mat.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
            mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
            mat.alpha_scissor_threshold = 0.38 if title.begins_with("G13") else 0.37
            mat.cull_mode = BaseMaterial3D.CULL_DISABLED
            mat.metallic = 0.0
            mat.metallic_specular = 0.12
            mat.emission_energy_multiplier = 0.048 if title.begins_with("G13") else 0.105
            mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
        elif title=="HUBU · 实拍柏油":
            mat.metallic_specular=.16
        elif title.begins_with("J16 ") and mat.normal_enabled:
            mat.metallic_specular=.12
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
    if district=="woodland":
        # A large AABB would keep thousands of grass blades alive across the map.
        scale_m=13.0 if obj.visibility_range_end<45. else 25.0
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
    target.gi_mode = first.gi_mode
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


func wall_patches(obj: MeshInstance3D) -> void:
    # Use triangles from the large opaque walls, never an enclosing box
    # across a courtyard. Keep windows and the gaps between buildings open.
    var bounds:=obj.transform*obj.get_aabb()
    if bounds.size.y<6. or maxf(bounds.size.x,bounds.size.z)<8.: return
    var solid:=PackedVector3Array()
    for s in obj.mesh.get_surface_count():
        var mat:=obj.mesh.surface_get_material(s) as StandardMaterial3D
        if not mat or mat.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED: continue
        if "玻璃" in mat.resource_name or "窗" in mat.resource_name: continue
        var arrays:=obj.mesh.surface_get_arrays(s)
        var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
        var idx:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
        for i in range(0,idx.size(),3):
            var a:=obj.transform*vertices[idx[i]]
            var b:=obj.transform*vertices[idx[i+1]]
            var c:=obj.transform*vertices[idx[i+2]]
            var normal:=(b-a).cross(c-a)
            if normal.length_squared()<900. or absf(normal.y)>.025: continue
            # Inset very slightly to avoid hiding details at the wall silhouette.
            var center:=(a+b+c)/3.
            for point: Vector3 in [a,b,c]: solid.append(point.lerp(center,.018))
    if not solid.is_empty(): occluder(solid)


func gate_leaf(obj: MeshInstance3D) -> void:
    # The central two wrought-iron leaves have their own authored hinges.
    var hinge:=AnimatableBody3D.new()
    hinge.name="EastHinge" if str(obj.name).begins_with("v2186 ") else "WestHinge"
    hinge.transform=obj.transform
    hinge.collision_mask=0
    child(root,hinge)
    obj.owner=null
    obj.get_parent().remove_child(obj)
    obj.transform=Transform3D.IDENTITY
    child(hinge,obj)
    var plate:=BoxShape3D.new()
    plate.size=obj.get_aabb().size
    collision_shape(hinge,plate,Transform3D(Basis.IDENTITY,obj.get_aabb().get_center()))


func collide(obj: MeshInstance3D) -> void:
    var key := str(obj.name)
    var frame := obj.transform
    if district=="woodland":
        var plant := key.to_lower()
        if "soil" in plant:
            # Keep the thin planted beds at the authored height.
            triangle_shape(frame*obj.mesh.get_faces(),bodies)
        elif "bark" in plant:
            var extents := frame*obj.get_aabb()
            if "hedge" in plant or "修剪球" in plant:
                if extents.size.y>.42:
                    var block := CylinderShape3D.new()
                    block.radius=clampf(minf(extents.size.x,extents.size.z)*.325,.16,.71)
                    block.height=extents.size.y
                    collision_shape(bodies,block,Transform3D(Basis.IDENTITY,extents.get_center()))
            else:
                trunk(obj.position,clampf(extents.size.y*.021,.138,.315))
        return
    if district == "canopy":
        if "枝" in key and not "Hedge" in key:
            trunk(obj.position,0.203 if "Magnolia" in key else 0.306)
        return
    if district=="stadium" and "勾花网" in key:
        # One solid thin panel per mesh. Do not collide with the individual wires.
        var bounds:=obj.get_aabb()
        var scaled:=bounds.size*frame.basis.get_scale().abs()
        box_at(frame.orthonormalized(),bounds.get_center()*frame.basis.get_scale().abs(),scaled.max(Vector3.ONE*.062))
        return
    if district=="park" and "日思日睿" in key:
        # The carved lettering alone has many tiny triangles. Keep the silhouette.
        collision_shape(bodies,obj.mesh.create_convex_shape(true,true),frame)
        return
    if district in ["halls","innovation","market","residence_east","avenue","park"]:
        if "单车" in key or "电动车" in key or "非机动车" in key:
            var box:=obj.get_aabb()
            if box.size.length()<3.4:
                var dims:=box.size*frame.basis.get_scale().abs()
                var pose:=frame.orthonormalized()
                pose.origin=frame*box.get_center()
                box_at(pose,Vector3.ZERO,dims*Vector3(.91,.9,.90))
                return
        if "实拍印刷面" in key or "黄字" in key: return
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
    if district=="market": max_y=11.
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
            continue # Physical boundary now includes the gate forecourt.
        buffer.append(a)
        buffer.append(b)
        buffer.append(c)
    if not buffer.is_empty(): cells[coords] = buffer

