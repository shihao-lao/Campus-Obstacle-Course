extends SceneTree

# Fixed camera views of the actual playable scene. No separate preview model.
var game
var p
var cine := Camera3D.new()
var dst := ""
var before := false
var failed := false
func _initialize():
    call_deferred("run")

func key(code: Key, pressed: bool):
    var event := InputEventKey.new()
    event.keycode=code
    event.physical_keycode=code
    event.pressed=pressed
    Input.parse_input_event(event)
    Input.flush_buffered_events()

func shot(title: String, delay := 18):
    for j in delay: await RenderingServer.frame_post_draw
    var photo := root.get_texture().get_image()
    var err := photo.save_png(dst+"/"+title+".png")
    print("View ",title," ",photo.get_size()," saved=",err==OK)
    failed = failed or err!=OK

func aim(angle: float, distance: float, height: float, center: float):
    var focus: Vector3=p.global_position+Vector3.UP*center
    cine.position=p.global_position+Vector3.UP*height+Vector3(sin(angle),0,cos(angle))*distance
    cine.look_at(focus)
    cine.current=true

func run():
    if DisplayServer.get_name()=="headless" or not "campus-qa" in OS.get_cmdline_user_args():
        quit(2)
        return
    root.unfocusable=true
    root.position=Vector2i(-5100,-4200)
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("shots="): dst=arg.trim_prefix("shots=")
        if arg=="before": before=true
    if dst.is_empty():
        quit(2)
        return
    DirAccess.make_dir_recursive_absolute(dst)
    game=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
    root.add_child(game)
    current_scene=game
    p=game.player
    game.add_child(cine)
    cine.fov=41.
    cine.near=.04
    cine.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
    var rigs=p.model.find_children("*","Skeleton3D",true,false)
    var meshes=p.model.find_children("*","MeshInstance3D",true,false)
    var skinned:=0
    var primitive:=0
    for child in meshes:
        if child.skin!=null: skinned+=1
        if child.mesh is PrimitiveMesh: primitive+=1
    print("Actor ",p.model.get_path()," rigs=",rigs.size()," skinned=",skinned," primitives=",primitive," meshes=",meshes.size())
    for rig in rigs: print("Rig ",rig.get_path()," bones=",rig.get_bone_count())
    if not before:
        if (rigs.size()!=1 or skinned!=8 or primitive!=0 or p.model.get_node("Kai").scene_file_path!="res://assets/models/characters/kai.glb"): failed=true
        print("Asset ",p.model.get_node("Kai").scene_file_path,"  version ",ProjectSettings.get_setting("application/config/version"))
    await shot("spawn",56)
    var wide_camera: bool = not before and ProjectSettings.get_setting("application/config/version")!="0.5.2"
    if wide_camera:
        var size: Vector3 = p.model.skeleton.global_basis.get_scale()
        print("Kai scale=",size," body=",p.capsule.height," radius=",p.capsule.radius," camera=",p.camera_distance)
        if not size.is_equal_approx(Vector3(.77,.84,.77)) or not is_equal_approx(p.camera_distance,4.80):
            failed=true
        if not is_equal_approx(p.capsule.height,1.51) or not is_equal_approx(p.capsule.radius,.237):
            failed=true
    # Keep the gameplay camera active for these views, at identical inputs
    # in both releases. The close-ups below use a separate fixed lens.
    game.hud.minimal=true
    game.arrive(3)
    await shot("library",38)
    game.arrive(6)
    p.relocate(Vector3(283.33,.13,-41.61),-1.144,-.10)
    for j in 25: await physics_frame
    key(KEY_W,true)
    await shot("walking",60)
    key(KEY_SHIFT,true)
    await shot("sprint",70)
    if wide_camera and (not p.camera.current or absf(p.arm-5.)>.06 or absf(p.camera.fov-65.)>.12): failed=true
    print("Sprint arm=",p.arm," fov=",p.camera.fov," speed=",p.speed)
    key(KEY_SHIFT,false)
    key(KEY_W,false)
    await shot("rest",60)
    if wide_camera and (not p.camera.current or absf(p.arm-4.8)>.06 or absf(p.camera.fov-61.)>.12): failed=true
    print("Rest arm=",p.arm," fov=",p.camera.fov)
    # V019 added a tree between the old fixed back camera and the library.
    # Use the open paving at the actual park spawn for all four close-ups.
    game.arrive(5 if before else 9)
    var front := 2.64
    p.relocate(p.position,front-PI,-.1)
    for i in 24: await physics_frame
    for title in ["front","side","back","portrait"]:
        var side:float={"front":0., "side":-PI*.5, "back":-PI, "portrait":.31}[title]
        if title=="portrait": aim(front+side,.97,1.48,1.32)
        else: aim(front+side,2.86,1.12,.79)
        await physics_frame
        for h in ([1.37] if title=="portrait" else [.23,.85,1.37]):
            var ray:=PhysicsRayQueryParameters3D.create(p.global_position+Vector3.UP*h,cine.global_position,1,[p.get_rid()])
            var obstacle:Dictionary=p.get_world_3d().direct_space_state.intersect_ray(ray)
            if not obstacle.is_empty():
                print("FAIL blocked portrait view ",title," at ",obstacle.position)
                failed=true
        await shot(title)
    if not before:
        p.model.blink_clock=p.model.blink_interval
        await shot("blink",4)
    game.arrive(6)
    p.relocate(Vector3(283.33,.13,-41.61),-1.144,-.10)
    for j in 25: await physics_frame
    key(KEY_W,true)
    key(KEY_SHIFT,true)
    for k in 56:
        aim(.25,3.42,1.27,.94)
        await RenderingServer.frame_post_draw
    await shot("run",0)
    key(KEY_SHIFT,false)
    key(KEY_W,false)
    print("HUBU CHARACTER failed=",failed)
    quit(int(failed))
