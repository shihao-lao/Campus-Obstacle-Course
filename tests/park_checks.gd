extends SceneTree

# V019 landmarks, moving gate, tree geometry and site edge.
const Atlas=preload("res://scripts/world/campus_atlas.gd")
var app
var player
var checks:=0
var failed:=0
var shots:=""
var dump:=""


func _initialize() -> void:
    call_deferred("run")


func check(ok:bool, message:String) -> void:
    checks+=1
    if ok: return
    failed+=1
    printerr("FAIL ",message)


func frames(n:int) -> void:
    for _j in n: await physics_frame


func press(code:Key, down:bool) -> void:
    var e:=InputEventKey.new()
    e.keycode=code
    e.physical_keycode=code
    e.pressed=down
    Input.parse_input_event(e)
    Input.flush_buffered_events()


func photo(label:String) -> void:
    if shots.is_empty() or DisplayServer.get_name()=="headless": return
    await RenderingServer.frame_post_draw
    check(root.get_texture().get_image().save_png(shots+"/"+label+".png")==OK,"write "+label)


func ray(a:Vector3,b:Vector3,mask:=1) -> Dictionary:
    var request:=PhysicsRayQueryParameters3D.create(a,b,mask)
    return player.get_world_3d().direct_space_state.intersect_ray(request)


func test_gate() -> void:
    var gate=app.get_node("MainGate")
    app.arrive(11)
    app.hud.toast_time=0.
    app.hud.help_time=0.
    await frames(50)
    # The two modelled gates have a narrow central seam. Cast through each panel.
    var door:Vector3=gate.center+Vector3.UP+gate.side*.64
    var other:Vector3=gate.center+Vector3.UP-gate.side*.64
    var into:Vector3=gate.inward
    print("Gate ",gate.center," inward ",into)
    check(gate.progress==0. and player.is_on_floor(),"original closed position")
    check(not ray(door-into*2.,door+into*2.).is_empty(),"gate physically closed")
    check(not ray(other-into*2.,other+into*2.).is_empty(),"second panel physically closed")
    await photo("gate_closed")
    var start:Vector3=player.position
    press(KEY_W,true)
    await frames(69)
    press(KEY_W,false)
    await frames(20)
    check(gate.progress==1. and player.is_on_floor(),"gate opens on approach")
    check(ray(door-into*2.,door+into*2.).is_empty(),"walkway clear")
    check(ray(other-into*2.,other+into*2.).is_empty(),"both panels clear")
    await photo("gate_open")
    press(KEY_W,true)
    press(KEY_SHIFT,true)
    # From this landing 110 ticks at 7.6 m/s stop inside the gate sensor.
    # Sprint until clear, with a hard timeout to catch a blocked path.
    for i in ceili(2.25*Engine.physics_ticks_per_second):
        if (player.position-gate.center).dot(into)>9.5: break
        await physics_frame
    press(KEY_W,false)
    press(KEY_SHIFT,false)
    await frames(220)
    var finish:Vector3=player.position
    print("Entry ",start," to ",finish," gate=",gate.progress)
    check((finish-gate.center).dot(into)>9. and player.is_on_floor(),"through the gate into campus")
    check(gate.progress==0.,"gate closes after leaving")
    check(not ray(door-into*2.,door+into*2.).is_empty(),"gate collider returned")
    player.yaw=wrapf(player.yaw+PI,-PI,PI)
    press(KEY_W,true)
    press(KEY_SHIFT,true)
    await frames(210)
    press(KEY_W,false)
    press(KEY_SHIFT,false)
    await frames(40)
    var depth:float=(player.position-gate.center).dot(into)
    print("Exit depth ",depth," arm ",player.arm)
    check(depth< -10. and depth> -12.1 and Atlas.inside(app.hud.point()),"outbound sprint and forecourt limit")
    check(player.is_on_floor(),"outer road collision")


func landmarks() -> void:
    var rock:=app.get_node("LibraryGardens").find_child("v12074 *",true,false) as MeshInstance3D
    check(rock!=null,"motto stone imported")
    if rock:
        var loc:=rock.global_transform*rock.get_aabb().get_center()
        var direction:=loc.direction_to(Vector3(125.1,loc.y,-140.4))
        check(not ray(loc+direction*3.,loc-direction*3.).is_empty(),"solid rock")
    var tree=app.get_node("LibraryGardens").find_child("Woodland",true,false)
    var trees:=0
    var soil:=0
    for plant in tree.find_children("*","GeometryInstance3D",true,false):
        if "Soil" in plant.name and plant.visibility_range_end==0.: soil+=1
        if not "CamphorA leaf" in plant.name: continue
        var mesh:ArrayMesh=plant.mesh if plant is MeshInstance3D else plant.multimesh.mesh
        if mesh.surface_get_array_index_len(0)==297204 and mesh._surfaces[0].get("lods",[]).size()>=6: trees+=1
    print("Tree batches with full 99068 triangles + 3 LODs: ",trees," grass substrate groups: ",soil)
    check(trees>=20 and soil>0,"leaf detail and pitch base")
    check(app.find_children("*","OccluderInstance3D",true,false).size()>80,"architectural occluders")
    var field:Vector2=app.get_node("CampusActions").sports.FIELD_CENTER
    check(Atlas.pixel(field).distance_to(Vector2(1020.,805.))<.15,"stadium aligned to new artwork")
    check(Atlas.pixel(Atlas.stop_point(6)).distance_to(Vector2(966.,841.))<.15,"race start marker on track")
    var error_m:=0.
    for x in range(185,412,4):
        for z in range(-181,27,4):
            var p:=Vector2(x,z)
            error_m=maxf(error_m,Atlas.world(Atlas.pixel(p)).distance_to(p))
    print("Stadium map worst round trip ",error_m," m")
    check(error_m<.25,"invertible map across the stadium and adjacent streets")
    var place:Vector2=app.hud.point()
    check(place.distance_to(Atlas.stop_point(Atlas.START))<.02,"actual spawn")
    for i in Atlas.STOPS.size():
        app.arrive(i)
        await frames(25)
        var point:Vector3=player.position
        var floor_hit:=ray(point+Vector3.UP*.16,point-Vector3.UP*.21)
        check(player.is_on_floor() and not floor_hit.is_empty(),"ground "+str(i))
        check(player.arm>3.1 and player.camera.current,"clear view "+str(i))
        check(Atlas.location(app.hud.point())==Atlas.STOPS[i][0] or i<9,"correct district "+str(i))
    player.position.y=-8.
    await frames(26)
    check(place.distance_to(app.hud.point())<.05 and player.is_on_floor(),"recover to park")


func dump_transforms() -> void:
    if dump.is_empty(): return
    var data:=FileAccess.open(dump,FileAccess.WRITE)
    var rendered:=DisplayServer.get_name()!="headless"
    var gpu_count:=0
    var max_error:=0.0
    for sector in app.find_children("*","Node3D",true,false):
        if not sector.has_meta("source_objects"): continue
        for geo in sector.find_children("*","GeometryInstance3D",true,false):
            if geo.has_meta("door_panel"): continue
            var poses:Array=[geo.global_transform]
            if geo is MultiMeshInstance3D:
                poses=[]
                if rendered:
                    for i in geo.multimesh.instance_count:
                        var actual:Transform3D=geo.multimesh.get_instance_transform(i)
                        var expected:Transform3D=geo.poses[i]
                        gpu_count+=1
                        max_error=maxf(max_error,actual.origin.distance_to(expected.origin))
                        for k in 3:
                            max_error=maxf(max_error,actual.basis[k].distance_to(expected.basis[k]))
                        poses.append(geo.global_transform*actual)
                else:
                    poses=geo.poses
            for pose:Transform3D in poses:
                var record:=PackedFloat32Array()
                for v in [pose.basis.x,pose.basis.y,pose.basis.z,pose.origin]:
                    record.append(v.x)
                    record.append(v.y)
                    record.append(v.z)
                data.store_buffer(record.to_byte_array())
    data.close()
    if rendered:
        print("Live MultiMesh transforms ",gpu_count," worst component vector error ",max_error)
        check(gpu_count>3000 and max_error<.0001,"uploaded transforms match stored transforms")


func run() -> void:
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("shots="): shots=arg.trim_prefix("shots=")
        if arg.begins_with("dump="): dump=arg.trim_prefix("dump=")
    if not shots.is_empty(): DirAccess.make_dir_recursive_absolute(shots)
    if DisplayServer.get_name()!="headless":
        root.unfocusable=true
        root.position=Vector2i(-5100,-4200)
        root.gui_disable_input=true
    app=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
    root.add_child(app)
    player=app.player
    await frames(26)
    dump_transforms()
    await landmarks()
    await test_gate()
    print("HUBU PARK checks: ",checks," failed: ",failed)
    quit(int(failed>0))
