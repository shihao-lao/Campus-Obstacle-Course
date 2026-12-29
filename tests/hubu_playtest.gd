extends SceneTree

# Deterministic 60 Hz checks. Uses the same scene, collision world and UI as F5.
# godot --headless --fixed-fps 60 -s tests/hubu_playtest.gd -- campus-qa
const Atlas = preload("res://scripts/world/campus_atlas.gd")
const DT := 1./60.
var app
var p
var panel
var checks := 0
var failures := 0
var metres := 0.


func _initialize() -> void:
    call_deferred("run")


func check(ok: bool, message: String) -> void:
    checks+=1
    if not ok:
        failures+=1
        printerr("FAIL ",message)


func point() -> Vector2:
    return Vector2(p.position.x,p.position.z)


func frames(count: int) -> void:
    for _i in count: await physics_frame


func keyboard(code: Key, pressed: bool) -> void:
    var event := InputEventKey.new()
    event.keycode=code
    event.physical_keycode=code
    event.pressed=pressed
    Input.parse_input_event(event)
    Input.flush_buffered_events()


func tap(code: Key) -> void:
    keyboard(code,true)
    keyboard(code,false)


func button(at: Vector2, key: MouseButton, pressed: bool) -> void:
    var event := InputEventMouseButton.new()
    event.button_index=key
    event.position=at
    event.global_position=at
    event.pressed=pressed
    root.push_input(event,true)


func click(at: Vector2, key := MOUSE_BUTTON_LEFT) -> void:
    button(at,key,true)
    button(at,key,false)


func motion(at: Vector2, change: Vector2) -> void:
    var event := InputEventMouseMotion.new()
    event.relative=change
    event.screen_relative=change
    event.position=at
    event.global_position=at
    root.push_input(event,true)


func inventory() -> void:
    var count := 0
    var objects := 0
    var batches := 0
    var materials := {}
    var textures := {}
    var missing := 0
    var empty := 0
    var invalid := 0
    var tris := 0
    var terrain := 0
    var meshes := {}
    for scene in app.find_children("*","Node3D",true,false):
        if not scene.has_meta("source_objects"): continue
        count+=1
        var n := 0
        for obj in scene.find_children("*","GeometryInstance3D",true,false):
            var mesh: ArrayMesh
            var copies := 1
            if obj is MeshInstance3D: mesh=obj.mesh
            elif obj is MultiMeshInstance3D:
                mesh=obj.multimesh.mesh
                copies=obj.multimesh.instance_count
                batches+=1
                check(copies==obj.poses.size(),"linked poses "+str(obj.name))
                for pose in obj.poses:
                    if absf(pose.basis.determinant())<.0000001: invalid+=1
            else: continue
            if mesh==null:
                empty+=1
                continue
            if not meshes.has(mesh):
                var triangles := 0
                for i in mesh.get_surface_count():
                    var m=mesh.surface_get_material(i)
                    if m==null:
                        missing+=1
                        continue
                    var n_idx: int = mesh.surface_get_array_index_len(i)
                    triangles+=int((n_idx if n_idx>0 else mesh.surface_get_array_len(i))/3.0)
                    materials[m.resource_name]=true
                    if m is StandardMaterial3D:
                        for tex in [m.albedo_texture,m.normal_texture,m.roughness_texture,m.emission_texture,m.ao_texture]:
                            if tex!=null: textures[tex.resource_path]=true
                meshes[mesh]=triangles
            tris+=copies*meshes[mesh]
            if not obj.has_meta("door_panel"): n+=copies
        for shape in scene.find_children("*","CollisionShape3D",true,false):
            if shape.shape is ConcavePolygonShape3D: terrain+=shape.shape.get_faces().size()/3
        check(n==scene.get_meta("source_objects"),"GLB instance count "+str(scene.name))
        objects+=n
    print("Geometry: %d districts, %d objects, %d batches, %d surfaces by name, %d file textures, %d triangles before LOD, %d collision triangles" % [
        count,objects,batches,materials.size(),textures.size(),tris,terrain])
    check(count==19 and objects==10442 and batches>0,"v019 visible mesh instances")
    check(tris==103760242,"v019 triangle count "+str(tris))
    check(empty==0 and missing==0 and invalid==0,"valid meshes, material slots and transforms")
    check(materials.size()>=555 and textures.size()>=410,"surface resources linked")
    check(app.find_children("*","OccluderInstance3D",true,false).size()>=80,"occlusion meshes")
    check(panel.PLAN.get_size()==Vector2(1920,1418),"original campus diagram")
    var plan=app.get_node("Landscape").plan
    check(plan.trees.size()>6000 and plan.entrances.size()/6==plan.entrance_names.size(),"supplemental planting layout")
    check(app.get_node("Landscape").find_children("*","MultiMeshInstance3D",true,false).size()>100,"landscape instantiated")


func character_inventory() -> void:
    var avatar: Node3D=p.model
    var actual: Node=avatar.get_node("Kai")
    var rigs:=avatar.find_children("*","Skeleton3D",true,false)
    var geometry:=avatar.find_children("*","MeshInstance3D",true,false)
    check(actual.scene_file_path=="res://assets/models/characters/kai.glb","Kai GLB instance in live player "+actual.scene_file_path)
    check(rigs.size()==1 and rigs[0]==avatar.skeleton and geometry.size()==8,"a single rig with eight surfaces")
    var total:=0
    var pbr:=0
    var labels: Array[StringName]=[]
    var owned:=true
    for mesh: MeshInstance3D in geometry:
        owned=owned and mesh.skin!=null and mesh.get_node(mesh.skeleton)==avatar.skeleton
        owned=owned and mesh.mesh is ArrayMesh and mesh.is_visible_in_tree()
        labels.append(mesh.name)
        var material:=mesh.get_active_material(0) as StandardMaterial3D
        check(material!=null and material.albedo_texture!=null,"diffuse on "+str(mesh.name))
        if material and material.normal_enabled and material.normal_texture!=null and material.roughness_texture!=null:
            pbr+=1
        total+=mesh.mesh.surface_get_array_index_len(0)/3
    check(owned and total>100000 and pbr==3,"active skinned mesh set and PBR channels")
    for part in [&"FaceAndBody",&"CarbonTee",&"IndigoDenim",&"DarkCrop",&"Brows",&"BrownEyes",&"Lashes",&"Trainers"]:
        check(part in labels,"body part "+str(part))
    var anim=avatar.motion
    var valid:=true
    for index in range(1,anim.clip.get_track_count()):
        var path: NodePath=anim.clip.track_get_path(index)
        var target:=avatar.get_node_or_null(NodePath(path.get_concatenated_names()))
        valid=valid and target==avatar.skeleton and target.find_bone(path.get_subname(0))==anim.joints[index-1]
    check(valid,"all sampled animation paths resolve to the visible rig")
    print("Avatar ",actual.scene_file_path," rigs=",rigs.size()," bones=",avatar.skeleton.get_bone_count()," skinned=",geometry.size()," triangles=",total," complete PBR=",pbr)


func user_controls() -> void:
    app.arrive(2)
    await frames(20)
    for code in [KEY_W,KEY_A,KEY_S,KEY_D]:
        var before := point()
        keyboard(code,true)
        await frames(42)
        keyboard(code,false)
        await frames(11)
        var dir := (point()-before).rotated(p.yaw)
        var v: Vector2 = {KEY_W:Vector2.UP,KEY_S:Vector2.DOWN,KEY_A:Vector2.LEFT,KEY_D:Vector2.RIGHT}[code]
        check(dir.dot(v)>.92 and absf(dir.dot(v.orthogonal()))<.06,"physical key "+OS.get_keycode_string(code)+" "+str(dir))
    keyboard(KEY_W,true)
    await frames(11)
    check(absf(p.speed-p.walk_speed)<.05,"walking speed")
    keyboard(KEY_SHIFT,true)
    await frames(16)
    check(absf(p.speed-p.run_speed)<.05,"sprint speed")
    keyboard(KEY_W,false)
    keyboard(KEY_SHIFT,false)
    await frames(20)
    var ground: float=p.position.y
    var top := ground
    tap(KEY_SPACE)
    for j in 56:
        await physics_frame
        top=maxf(top,p.position.y)
        if j==8: tap(KEY_SPACE)
    check(top-ground> .88 and top-ground <1.18,"jump with no double jump "+str(top-ground))
    check(p.is_on_floor() and absf(p.position.y-ground)<.045,"landing after jump")
    var y: float = p.yaw
    var pitch_before: float = p.pitch
    motion(Vector2(500,300),Vector2(80,-41))
    await frames(2)
    check(absf(p.yaw-y)>.1 and p.pitch>pitch_before+.06,"mouse orbit")
    var length: float=p.camera_distance
    click(Vector2(310,290),MOUSE_BUTTON_WHEEL_UP)
    check(p.camera_distance<length,"wheel zoom")
    click(Vector2(310,290),MOUSE_BUTTON_WHEEL_DOWN)
    button(Vector2(310,290),MOUSE_BUTTON_RIGHT,true)
    await frames(15)
    check(p.aim and p.arm<2.38,"right mouse close view")
    button(Vector2(310,290),MOUSE_BUTTON_RIGHT,false)
    await frames(18)
    check(p.arm>3.6,"camera recovery")
    p.position.y=-10.
    await frames(18)
    check(point().distance_to(Atlas.stop_point(Atlas.START))<.1 and p.is_on_floor(),"fall recovery")
    app.arrive(3)
    tap(KEY_R)
    await frames(20)
    check(point().distance_to(Atlas.stop_point(Atlas.START))<.1,"manual reset")
    print("Player: jump %.3fm, move/sprint/orbit/aim/respawn exercised" % (top-ground))


func extended_controls() -> void:
    # Drive the actual input path on the football pitch.
    app.arrive(6)
    p.relocate(Vector3(222,.15,-78.5),-1.48,-.1)
    await frames(27)
    var anim = p.model.motion
    var start := point()
    var angle: float=p.model.rotation.y
    for code in [KEY_LEFT,KEY_RIGHT]:
        keyboard(code,true)
        await frames(17)
        var side:=&"turn_left" if code==KEY_LEFT else &"turn_right"
        check(anim.state==side and absf(angle_difference(angle,p.model.rotation.y))>.42,"stationary turn "+str(side))
        keyboard(code,false)
        await frames(21)
        angle=p.model.rotation.y
    check(point().distance_to(start)<.02,"stationary turns hold position")
    keyboard(KEY_W,true)
    await frames(4)
    check(p.speed>.4 and p.speed<p.walk_speed-.6,"ramped acceleration")
    keyboard(KEY_D,true)
    await frames(14)
    check(absf(p.speed-p.walk_speed)<.04,"normalized diagonal")
    keyboard(KEY_D,false)
    keyboard(KEY_X,true)
    await frames(22)
    check(absf(p.speed-p.walk_speed)<.04 and anim.state==&"walk","X leaves walk unchanged")
    tap(KEY_Z)
    await frames(18)
    check(absf(p.speed-p.walk_speed)<.04 and anim.state==&"walk","Z leaves walk unchanged")
    tap(KEY_Z)
    keyboard(KEY_SHIFT,true)
    await frames(24)
    check(absf(p.speed-p.run_speed)<.05 and anim.state==&"sprint","X leaves Shift run unchanged")
    keyboard(KEY_X,false)
    await frames(12)
    check(anim.state==&"sprint","sprint band")
    check(p.camera.fov>62. and p.camera.fov<=65.1,"sprint FOV "+str(p.camera.fov))
    keyboard(KEY_W,false)
    keyboard(KEY_SHIFT,false)
    await frames(5)
    check(p.speed>1. and p.speed<p.run_speed,"braking momentum")
    await frames(11)
    check(anim.state==&"brake" and anim.stop_weight>.04,"weight transfer under braking")
    await frames(16)
    check(anim.state==&"idle" and p.speed<.01,"settle")
    check(absf(p.camera.fov-61.)<.65,"FOV settles "+str(p.camera.fov))
    var shoulder: float=(p.camera.global_position-p.global_position).dot(p.camera.global_basis.x)
    check(shoulder>.34 and shoulder<.40 and p.model.visible,"offset third person camera")
    button(Vector2(470,340),MOUSE_BUTTON_RIGHT,true)
    await frames(18)
    check(p.arm<2.4 and p.camera.fov<51.,"smooth optical focus")
    for code in [KEY_S,KEY_A,KEY_D]:
        var prev := point()
        keyboard(code,true)
        await frames(34)
        var wish: Vector2={KEY_S:Vector2.DOWN,KEY_A:Vector2.LEFT,KEY_D:Vector2.RIGHT}[code]
        check(anim.direction.dot(wish)>.96 and (point()-prev).rotated(p.yaw).dot(wish)>.69, "strafe or back-step "+str(code))
        check(absf(angle_difference(p.model.rotation.y,p.yaw))<.06,"focus holds facing")
        keyboard(code,false)
        await frames(15)
    button(Vector2(470,340),MOUSE_BUTTON_RIGHT,false)
    app.arrive(0)
    await frames(18)
    print("Input: two pivots, normalized diagonal, walk, Shift run, stop, backpedal and both side steps")


func motion_controls() -> void:
    app.arrive(2)
    await frames(24)
    var anim = p.model.motion
    var base: Vector3 = p.position
    var rest_height: float = anim.hip_position.y
    check(anim.state==&"idle" and anim.joints.size()==52 and anim.rig.get_bone_count()==59, "independent joint rig and idle")
    for key in [&"collect",&"reach",&"amble",&"walk",&"jog",&"sprint",&"creep",&"crouch",&"idle",&"talk",&"dance",&"takeoff",&"land",&"air"]:
        var anim_clip: Animation = anim.CLIPS.get_animation(key)
        var valid := anim_clip!=null and anim_clip.get_track_count()==53
        if valid:
            for index in range(1,53):
                valid = valid and anim_clip.track_get_path(index)==anim.clip.track_get_path(index)
                valid = valid and anim_clip.track_get_key_count(index)>10
        check(valid,"complete pose tracks "+str(key))
    tap(KEY_T)
    await frames(18)
    check(anim.state==&"talk","talk gesture")
    await frames(180)
    check(anim.state==&"idle","talk returns to idle")
    tap(KEY_G)
    await frames(75)
    check(anim.state==&"dance" and base.distance_to(p.position)<.01,"looping in-place dance")
    var at: float = anim.elapsed
    tap(KEY_M)
    await frames(10)
    check(is_equal_approx(at,anim.elapsed),"M map pauses motion")
    tap(KEY_M)
    tap(KEY_G)
    await frames(14)
    check(anim.state==&"idle","toggle dance")
    tap(KEY_G)
    await frames(14)
    keyboard(KEY_W,true)
    await frames(30)
    check(anim.state==&"walk" and anim.emote==&"" and absf(p.speed-p.walk_speed)<.04,"walk interrupts dance")
    keyboard(KEY_SHIFT,true)
    await frames(24)
    check(anim.state==&"sprint" and absf(p.speed-p.run_speed)<.05,"Shift starts running")
    keyboard(KEY_SHIFT,false)
    await frames(24)
    check(anim.state==&"walk" and absf(p.speed-p.walk_speed)<.04,"release Shift resumes walk")
    tap(KEY_Z)
    await frames(19)
    check(anim.state==&"walk" and absf(p.speed-p.walk_speed)<.04,"Z cannot toggle jog")
    keyboard(KEY_W,false)
    await frames(24)
    keyboard(KEY_CTRL,true)
    await frames(27)
    check(anim.state==&"crouch" and p.crouching and anim.hip_position.y<rest_height-.2,"crouched pose")
    check(p.capsule.height<p.standing_height and is_equal_approx(p.get_node("Body").position.y*2.,p.capsule.height),"capsule feet stay anchored")
    keyboard(KEY_W,true)
    await frames(28)
    check(anim.state==&"creep" and absf(p.speed-p.crouch_speed)<.04,"crouch walk")
    keyboard(KEY_W,false)
    await frames(15)
    var roof := StaticBody3D.new()
    var shape := CollisionShape3D.new()
    var box := BoxShape3D.new()
    box.size=Vector3(1.5,.1,1.5)
    shape.shape=box
    roof.add_child(shape)
    # The former 1.63 m clearance now fits Kai standing. Verify both cases.
    roof.position=p.position+Vector3.UP*1.68
    app.add_child(roof)
    await frames(3)
    keyboard(KEY_CTRL,false)
    await frames(5)
    check(not p.crouching and p.is_on_floor(),"stand beneath 1.63 m ceiling")
    keyboard(KEY_CTRL,true)
    await frames(12)
    var gap: float = (p.standing_height+p.capsule.height)*.5
    roof.position=p.position+Vector3.UP*(gap+box.size.y*.5)
    await frames(3)
    check(p.crouching and not p.can_stand(),"clearance between standing and crouching heights")
    keyboard(KEY_CTRL,false)
    tap(KEY_SPACE)
    await frames(11)
    check(p.crouching and p.is_on_floor(),"no standing or jumping through low ceiling")
    roof.queue_free()
    await frames(21)
    check(not p.crouching and is_equal_approx(p.capsule.height,p.standing_height),"stand once clear")
    var states: Array = []
    var lowest := 0.
    var peak := 0.
    var old: float = anim.hip_position.y
    tap(KEY_SPACE)
    for j in 85:
        await physics_frame
        if not anim.state in states: states.append(anim.state)
        peak=maxf(peak,absf(anim.hip_position.y-old))
        old=anim.hip_position.y
        if p.is_on_floor():
            for shoe in anim.soles:
                lowest=minf(lowest,anim.sole_bottom(shoe))
    check(states==[&"takeoff",&"air",&"land",&"idle"],"jump phases "+str(states))
    check(peak<.065 and lowest>-.002,"soft landing and contact %.3f %.3f"%[peak,lowest])
    tap(KEY_G)
    await frames(8)
    app.arrive(0)
    await frames(15)
    check(anim.state==&"idle" and not p.crouching,"reset pose on teleport")
    keyboard(KEY_W,true)
    keyboard(KEY_SHIFT,true)
    await frames(35)
    tap(KEY_SPACE)
    var resume: Array = []
    var contact_min := 0.
    var origin: float = p.position.y
    var previous: float = anim.hip_position.y
    var moving_peak := 0.
    for j in 66:
        await physics_frame
        if not anim.state in resume: resume.append(anim.state)
        moving_peak = maxf(moving_peak,absf(anim.hip_position.y-previous))
        previous = anim.hip_position.y
        for shoe in anim.soles:
            contact_min = minf(contact_min,anim.sole_bottom(shoe)+p.position.y-origin)
    keyboard(KEY_W,false)
    keyboard(KEY_SHIFT,false)
    check(&"land" in resume and resume[-1]==&"sprint","land back into sprint "+str(resume))
    check(moving_peak<.095 and contact_min>-.055,"running jump contact %.3f step %.3f"%[contact_min,moving_peak])
    await frames(24)
    check(anim.state==&"idle" and anim.emote==&"","stop after moving landing")
    app.arrive(0)
    await frames(12)
    print("Motion: 14 clips, 52 animated joints, walk, jog, sprint, crouch, emotes and jump ",states," max hip step %.3fm"%peak)


func map_controls() -> void:
    tap(KEY_M)
    await frames(2)
    check(app.page==1 and panel.visible and p.frozen,"M opens map")
    var original := point()
    var h: float=p.yaw
    keyboard(KEY_W,true)
    await frames(18)
    keyboard(KEY_W,false)
    motion(Vector2(310,270),Vector2(20,17))
    check(original.distance_to(point())<.001 and h==p.yaw,"map locks the character")
    click(Vector2(550,380),MOUSE_BUTTON_WHEEL_UP)
    check(panel.zoom>1.,"zoom in map")
    var start: Vector2=panel.focus
    button(Vector2(500,300),MOUSE_BUTTON_LEFT,true)
    motion(Vector2(458,278),Vector2(-42,-22))
    button(Vector2(458,278),MOUSE_BUTTON_LEFT,false)
    check(panel.focus.distance_to(start)>20. and not app.hud.target.is_finite(),"map dragging")
    tap(KEY_C)
    check(panel.zoom>=2.7 and panel.sheet().has_point(panel.screen(Atlas.pixel(original))),"locate me")
    tap(KEY_HOME)
    check(panel.zoom==1.,"fit map")
    click(panel.screen(Vector2(824,479)))
    check(app.hud.target.is_finite() and panel.selected==-1,"custom waypoint on main campus")
    click(Vector2(500,340),MOUSE_BUTTON_RIGHT)
    check(not app.hud.target.is_finite(),"remove map marker")
    click(panel.screen(Vector2(1660,1060)))
    check(not app.hud.target.is_finite() and not panel.note.is_empty(),"no false travel in inset")
    click(panel.section(1).get_center())
    check(panel.tab==1 and panel.row(17).has_area() and not panel.row(3).has_area(),"new sites tab")
    tap(KEY_TAB)
    check(panel.tab==0 and panel.row(3).has_area(),"keyboard switch back")
    click(panel.row(3).get_center())
    check(panel.selected==3 and app.hud.target==Atlas.stop_point(3),"select library by mouse")
    tap(KEY_M)
    check(app.page==0 and not p.frozen and app.hud.target.is_finite(),"M resumes with marker")
    tap(KEY_M)
    click(panel.travel_button().get_center())
    check(app.page==0 and point().distance_to(Atlas.stop_point(3))<.1,"mouse travel")
    for i in Atlas.STOPS.size():
        tap(KEY_M)
        if i<9: tap(KEY_1+i)
        else:
            tap(KEY_0)
            for _j in i-9: tap(KEY_DOWN)
            check(panel.tab==1 and panel.row(i).has_area(),"tab tracks "+str(i))
        check(panel.selected==i,"key selects destination "+str(i))
        tap(KEY_ENTER)
        await frames(22)
        var xy := point()
        check(app.page==0 and not p.frozen and p.is_on_floor() and xy.distance_to(Atlas.stop_point(i))<.12 and p.arm>2.6,"safe landing "+str(i))
        check(Atlas.inside(xy) and xy.distance_to(Atlas.world(Atlas.pixel(xy)))<2.,"map roundtrip "+str(i))
    var worst := 0.
    var stations := 0
    for x in range(-460,460,18):
        for z in range(-615,460,18):
            var local:=Vector2(x,z)
            if not Atlas.inside(local): continue
            stations+=1
            worst=maxf(worst,local.distance_to(Atlas.world(Atlas.pixel(local))))
    print("World -> image -> world: %d stations, largest round-trip error %.4fm" % [stations,worst])
    check(worst<.2,"inverse map calculation")
    tap(KEY_ESCAPE)
    check(p.frozen and app.page==2,"pause")
    check(app.hud.Action.size()==6,"pause menu includes settings and return to title")
    click(app.hud.menu_box(2).get_center())
    check(app.page==2 and app.hud.quality==2,"change quality in pause menu")
    click(app.hud.menu_box(2).get_center())
    click(app.hud.menu_box(2).get_center())
    check(app.hud.quality==1,"return to standard quality")
    click(app.hud.menu_box(1).get_center())
    check(app.page==1 and panel.visible,"pause menu opens the campus plan")
    tap(KEY_ESCAPE)
    tap(KEY_ESCAPE)
    click(app.hud.menu_box(0).get_center())
    check(app.page==0 and not p.frozen,"resume by mouse")
    tap(KEY_ESCAPE)
    tap(KEY_ESCAPE)
    check(not p.frozen and app.page==0,"unpause")
    print("Map: %d landings, position, zoom, drag, inset rejection, marker, travel and pause exercised"%Atlas.STOPS.size())


func start_at(at: Vector3) -> void:
    p.moving=false
    p.frozen=false
    p.relocate(at,0.)
    await frames(18)
    p.frozen=true


func reach(target: Vector2, sprint := true) -> bool:
    var last := point()
    for t in 1600:
        var wish := target-point()
        if wish.length()<.16: return true
        var prev := point()
        p.yaw=atan2(-wish.x,-wish.y)
        p.travel(Vector2.UP,sprint,false,DT)
        p.follow(DT)
        metres+=prev.distance_to(point())
        await physics_frame
        if t%24==23:
            if last.distance_to(point())<.025: break
            last=point()
    return false


func route(name: String, start: Vector3, destinations: Array, sprint := true) -> void:
    var begin := metres
    await start_at(start)
    for destination in destinations:
        var arrived := await reach(destination,sprint)
        check(arrived,name+" blocked at "+str(p.position)+" going to "+str(destination))
        if not arrived: return
    print("Route ",name," %.1fm" % (metres-begin)," finish=",p.position)


func routes() -> void:
    var door := Atlas.stop_point(3)
    await route("B dorm to library",Atlas.STOPS[0][2],[Vector2(389.5,-270.35),Vector2(372.85,-260.4),Vector2(361.7,-253.65),Vector2(354.75,-249.25),Vector2(343.2,-253.62),Vector2(324,-235),Vector2(320,-230),Vector2(282,-212),Vector2(241,-215),Vector2(227,-211.8),Vector2(141,-121.4),Vector2(116,-153),Vector2(91,-159),Vector2(81,-151),door])
    await route("stone to library",Atlas.STOPS[Atlas.START][2],[Vector2(119,-146),Vector2(91,-159),Vector2(81,-151),door])
    await route("court to path",Atlas.STOPS[2][2],[Vector2(345,-241),Vector2(343.2,-253.62)])
    await route("gym to path",Atlas.STOPS[1][2],[Vector2(372.85,-260.4)])
    await route("plaza to track",Atlas.STOPS[5][2],[door,Vector2(81,-151),Vector2(91,-159),
        Vector2(116,-153),Vector2(141,-121.4),Vector2(157,-101),Vector2(190,-104),
        Vector2(194.28,-108.62),Vector2(196.764,-103.16),Vector2(199.248,-97.7),
        Vector2(216,-84),Vector2(230,-77),Vector2(271,-55),Atlas.stop_point(6)])
    await route("library stairs",Atlas.STOPS[3][2],[Vector2(81,-151),Vector2(91,-159),Vector2(96.3,-162.8),Vector2(105.4,-176),Vector2(114.28,-186.6),Vector2(117.5,-190.45),Vector2(121.8,-195.45)],false)
    check(absf(p.position.y-4.62)<.12,"library entrance level")
    check(await reach(Vector2(115.1,-187.6),false) and await reach(Vector2(104,-174.2),false) and p.position.y<.3,"stairs descent")
    await route("external staircase",Vector3(380.24,.18,-271.13),[Vector2(375.34,-267.9)],false)
    check(p.position.y>3.8,"gym upper level")
    await route("history museum",Atlas.STOPS[4][2],[Vector2(137.36,-158.14),Vector2(139.92,-161.22),Vector2(144.41,-166.58)],false)
    await route("curb and B gate",Atlas.STOPS[0][2],[Vector2(412.25,-279.53),Vector2(413.42,-277.43)],false)
    await route("teaching block",Atlas.STOPS[7][2],[Vector2(-189.42,25.75)],false)
    await route("Taoli",Atlas.STOPS[8][2],[Vector2(-123.8,348.36)],false)
    await route("football",Atlas.STOPS[6][2],[Vector2(232,-76),Vector2(265,-79)])
    var north := Transform3D(Basis(Vector3.UP,deg_to_rad(-136.1)),Vector3(166.05,.09,-550.78))
    var net := north*Vector3(-9.1,0,0)
    var far_side := north*Vector3(-9.1,0,-5.)
    await start_at(north*Vector3(-9.1,0,5.))
    var crossed := await reach(Vector2(far_side.x,far_side.z))
    check(not crossed and point().distance_to(Vector2(net.x,net.z))<.75,"north net, stopped at "+str(p.position))
    await start_at(Atlas.STOPS[0][2])
    check(not await reach(Vector2(405,-294)) and point().distance_to(Vector2(405,-294))>3.,"storefront blocks approach")
    var blocked_yaw: float=p.yaw
    p.yaw=blocked_yaw+PI
    for i in 3: p.follow(DT)
    var short: float=p.arm
    check(short<.85,"camera retracts at wall "+str(short))
    p.yaw=blocked_yaw
    for i in 22: p.follow(DT)
    check(p.arm>3.4,"camera extends away from wall")
    await start_at(Atlas.STOPS[0][2])
    check(not await reach(Vector2(459,-312)) and Atlas.inside(point()),"campus perimeter")
    print("Camera: arm at shop %.2fm, accumulated horizontal travel %.1fm" % [short,metres])


func run() -> void:
    var entry: PackedScene = load(ProjectSettings.get_setting("application/run/main_scene"))
    check(entry == load("res://scenes/maps/hubu.tscn"),"launch directly into the imported map")
    app=entry.instantiate()
    root.add_child(app)
    p=app.player
    panel=app.guide
    await frames(30)
    inventory()
    character_inventory()
    await user_controls()
    await motion_controls()
    await extended_controls()
    await map_controls()
    if not "short" in OS.get_cmdline_user_args(): await routes()
    if failures > 0:
        print("HUBU PLAYTEST checks: %d failed: %d"%[checks,failures])
        quit(1)
        return
    tap(KEY_ESCAPE)
    var selected := [-1]
    app.hud.menu_action.connect(func(action): selected[0]=action,CONNECT_ONE_SHOT)
    click(app.hud.menu_box(app.hud.Action.QUIT).get_center())
    check(selected[0]==app.hud.Action.QUIT,"last menu button exits the game")
    check(app.menu.visible and app.menu.chosen==0,"quit defaults to cancel")
    tap(KEY_RIGHT)
    tap(KEY_ENTER)
    print("HUBU PLAYTEST checks: %d failed: %d"%[checks,failures])
    if failures > 0:
        quit(1)
        return
    # The game's actual quit handler must end this process.
    await process_frame
    await process_frame
    printerr("FAIL game still open after pressing Quit")
    quit(1)
