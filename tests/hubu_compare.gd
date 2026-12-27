extends SceneTree

# Match the Blender lens, sensor width and camera-to-world transform. No game HUD.
var stage: Node3D
var camera := Camera3D.new()

func _initialize() -> void:
    call_deferred("shoot")

func shoot() -> void:
    var requested := Array(OS.get_cmdline_user_args())
    if "campus-qa" in requested:
        root.unfocusable=true
        root.position=Vector2i(-5100,-4200)
        root.gui_disable_input=true
    requested.erase("campus-qa")
    var output := ProjectSettings.globalize_path("res://build/fieldwork/game")
    DirAccess.make_dir_recursive_absolute(output)
    stage = load("res://scenes/maps/hubu.tscn").instantiate()
    root.add_child(stage)
    stage.get_node("Explorer").hide()
    stage.get_node("Explorer").frozen=true
    stage.get_node("Guide").hide()
    stage.add_child(camera)
    camera.near = 0.065
    camera.far = 3000
    camera.keep_aspect = Camera3D.KEEP_WIDTH
    camera.current = true
    root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
    root.size = Vector2i(1145,790)
    var source = JSON.parse_string(FileAccess.get_file_as_string("res://tests/hubu_views.json"))
    for item in source:
        var id := str(int(item.id))
        if not requested.is_empty() and id not in requested: continue
        var a = item.a
        # Source aerial cameras sit kilometres above the boundary, beyond gameplay fog.
        stage.get_node("Daylight/WinterSky").environment.fog_enabled = item.ortho <= 0
        root.use_occlusion_culling = item.ortho <= 0
        camera.transform = Transform3D(Vector3(a[0],a[1],a[2]),Vector3(a[3],a[4],a[5]),Vector3(a[6],a[7],a[8]),Vector3(a[9],a[10],a[11]))
        if item.ortho > 0:
            camera.set_orthogonal(item.ortho, 1.0, 5500.0)
        else:
            camera.set_perspective(rad_to_deg(2.0*atan(18./item.lens)), 0.065, 850.0)
        for j in 18: await process_frame
        await RenderingServer.frame_post_draw
        var pic := root.get_texture().get_image()
        var err := pic.save_png(output+"/cam%02d.png"%int(id))
        print("Capture ", id, " ",pic.get_size(), " result ",err, " primitives ",int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)), " draws ", int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
        if err: quit(1); return
    quit()

