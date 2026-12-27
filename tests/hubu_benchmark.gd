extends SceneTree

# Run without --fixed-fps. Capture actual time between rendered frames without PNG writes.
# Keep the shipped game pacing by default. Use 'uncapped' only for an explicit stress test.
# Example: godot -s tests/hubu_benchmark.gd -- campus-qa duration=5
const Atlas = preload("res://scripts/world/campus_atlas.gd")
var stage
var player
var sampling := false
var seconds := 4.0
var heading := 0.
var origin_yaw := 0.
var path := ""
var walked := 0.
var total := PackedFloat64Array()
var camera_height := 0.0

func _initialize() -> void:
    call_deferred("run")


func _physics_process(dt: float) -> bool:
    if not sampling: return false
    var prev: Vector3 = player.position
    walked += dt
    var angle := sin(walked*1.32)
    player.yaw=origin_yaw+angle*(.46 if path=="lane" else 1.29)
    player.pitch=camera_height+cos(walked*1.85)*.065
    var delta := Vector2.ZERO
    if path in ["lane","plaza","field","court","books"]:
        delta=Vector2(0,-1).rotated(player.yaw-heading)
    # Include the gameplay proximity checks and moving door update. The
    # replay supplies directions directly instead of reading physical keys.
    player.actions.tick(dt)
    player.travel(delta,path in ["lane","field","plaza"],false,dt)
    player.follow(dt)
    if prev.distance_to(player.position) > 2.: push_error("Unexpected movement in benchmark")
    return false


func stats(label: String, times: PackedFloat64Array) -> void:
    var sum := 0.
    var slow := 0
    for frame in times:
        sum+=frame
        if frame>1000./60.: slow+=1
    times.sort()
    var n := times.size()
    print("%s  n=%d elapsed=%.2fs mean=%.1f fps p95=%.2fms p99=%.2fms max=%.2fms over_16.67ms=%.2f%%" % [
        label,n,sum/1000.,n*1000./sum,times[floori(n*.95)],times[floori(n*.99)],times[n-1],100.*slow/n])


func run() -> void:
    if DisplayServer.get_name()=="headless":
        push_error("Benchmark needs a rendering device.")
        quit(2)
        return
    var params := OS.get_cmdline_user_args()
    if "campus-qa" in params:
        root.unfocusable=true
        root.position=Vector2i(-5100,-4200)
        root.gui_disable_input=true
    var quality := 1
    var include := PackedStringArray()
    for arg in params:
        if arg.begins_with("render_size="):
            var wh:=arg.trim_prefix("render_size=").split("x")
            root.borderless=true
            root.size=Vector2i(int(wh[0]),int(wh[1]))
            root.position=Vector2i(-5100,-4200)
        if arg.begins_with("duration="): seconds=clampf(float(arg.get_slice("=",1)),1.,15.)
        if arg.begins_with("quality="): quality=clampi(int(arg.get_slice("=",1)),0,2)
        if arg.begins_with("only="): include=arg.trim_prefix("only=").split(",")
    if "uncapped" in params:
        Engine.max_fps=0
        DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
    stage=load("res://scenes/maps/hubu.tscn").instantiate()
    root.add_child(stage)
    stage.set_quality(quality)
    player=stage.player
    print("HUBU | ",RenderingServer.get_video_adapter_name()," | ",root.size," | ",RenderingServer.get_current_rendering_method()," quality=",quality," msaa=",root.msaa_3d," cap=",Engine.max_fps," vsync_mode=",DisplayServer.window_get_vsync_mode())
    var routes := ["lane","gym","court","books","hall","plaza","field","teaching","taoli"]
    for index in routes.size():
        path=routes[index]
        if not include.is_empty() and not path in include: continue
        stage.arrive(index)
        player.moving=false
        # Warm up each scene to avoid charging one-time loading to walking time.
        for i in 60: await RenderingServer.frame_post_draw
        player.frozen=true
        player.moving=true
        origin_yaw=player.yaw
        heading=origin_yaw
        if path=="lane": heading=2.116
        if path=="court": heading=1.075
        if path=="field": heading=-1.152
        camera_height=player.pitch
        walked=0.
        var start_pos: Vector3 = player.position
        var frames := PackedFloat64Array()
        var max_draws := 0
        var max_tris := 0
        sampling=true
        var start := Time.get_ticks_usec()
        var prev := start
        while prev-start<seconds*1e6:
            await RenderingServer.frame_post_draw
            var now := Time.get_ticks_usec()
            frames.append((now-prev)*.001)
            prev=now
            max_draws=maxi(max_draws,int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
            max_tris=maxi(max_tris,int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
        sampling=false
        total.append_array(frames)
        stats(path,frames)
        print("  moved=%.2fm at %s draws<=%d primitives<=%d graphics=%.1fMiB" % [
            player.position.distance_to(start_pos),player.position,max_draws,max_tris,Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576.])
    if total.is_empty():
        quit(2)
        return
    stats("all",total)
    quit()
