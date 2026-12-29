extends SceneTree

# Render the campus, supplied map, all destinations and pause menu.
# godot -s tests/hubu_walk.gd -- campus-qa
const Atlas=preload("res://scripts/world/campus_atlas.gd")
var path := ""
var app
var player
var requested := PackedStringArray()
var errors := 0


func _initialize() -> void:
    call_deferred("run")


func photo(title: String, delay := 28) -> void:
    if not requested.is_empty() and not title in requested: return
    for j in delay: await RenderingServer.frame_post_draw
    var picture := root.get_texture().get_image()
    var result := picture.save_png(path+"/"+title+".png")
    if result!=OK:
        errors+=1
        push_error("Could not write "+title)
    print("View ",title," ",picture.get_size()," saved=",result==OK)


func run() -> void:
    if DisplayServer.get_name()=="headless":
        quit(2)
        return
    root.gui_disable_input=true
    if "campus-qa" in OS.get_cmdline_user_args():
        root.unfocusable=true
        root.position=Vector2i(-5100,-4200)
    path=ProjectSettings.globalize_path("res://build/fieldwork/walk")
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("shots="): path=arg.trim_prefix("shots=")
        if arg.begins_with("only="): requested=arg.trim_prefix("only=").split(",")
    DirAccess.make_dir_recursive_absolute(path)
    app=load("res://scenes/maps/hubu.tscn").instantiate()
    root.add_child(app)
    current_scene=app
    player=app.player
    player.moving=false
    await photo("entry",52)
    app.show_page(1)
    await photo("map")
    app.guide.center_me()
    await photo("zoom")
    app.guide.choose(3)
    await photo("selected")
    app.show_page(0)
    await photo("towards")
    app.hud.help_time=0.
    for i in Atlas.STOPS.size():
        app.arrive(i)
        app.hud.toast_time=0.
        for j in 12: await physics_frame
        print("Stop ",i," ",player.position," arm=",player.arm)
        if not player.is_on_floor():
            errors+=1
            push_error("Invalid landing "+str(i))
        await photo("stop"+str(i))
    app.arrive(0)
    app.hud.toast_time=0.
    app.show_page(2)
    await photo("menu")
    app.show_page(0)
    if requested.is_empty() or "high" in requested:
        app.set_quality(2)
        await photo("high",75)
    if requested.is_empty() or "low" in requested:
        app.set_quality(0)
        await photo("low",40)
    app.set_quality(1)
    print("HUBU VISUAL failed: ",errors)
    quit(int(errors>0))

