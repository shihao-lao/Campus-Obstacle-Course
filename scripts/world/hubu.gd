extends Node3D

const Atlas = preload("res://scripts/world/campus_atlas.gd")
const HUD = preload("res://scripts/systems/exploration_hud.gd")
const Preferences = preload("res://scripts/systems/settings_manager.gd")
enum Page { WALK, MAP, PAUSE, HOME, TOUR }
@onready var menu := $Guide/MainMenu
@onready var camera := $MenuCamera
@onready var curtain := $Guide/Curtain
@onready var sound := $Sound
var prefs := Preferences.new()
var switching := false
var qa := false
var selection := 0
@onready var player := $Explorer
@onready var hud := $Guide/HUD
@onready var guide := $Guide/Map
@onready var env: Environment = $Daylight/WinterSky.environment
@onready var sun: DirectionalLight3D = $Daylight/Sun
var page := Page.WALK
var gui := false
var focused := true
var saved_interpolation := false


func _enter_tree() -> void:
    # Only the moving character and its camera interpolate. The campus stays static.
    saved_interpolation = get_tree().physics_interpolation
    get_tree().physics_interpolation = true


func _ready() -> void:
    get_window().title=ProjectSettings.get_setting("application/config/name")+"    ·    Kai "+ProjectSettings.get_setting("application/config/version")
    hud.player = player
    hud.menu_action.connect(handle_menu)
    guide.close_requested.connect(close_map)
    guide.jump_to.connect(arrive)
    guide.marked.connect(mark)
    guide.cleared.connect(func(): hud.target = Vector2.INF)
    player.recovered.connect(func(): hud.announce("已返回香樟街"))
    player.action_hint.connect(hud.announce)
    # Alpha-tested leaves fill whole SDFGI voxels and turn the narrow lane into
    # a dark tunnel. Keep leaf shadows, exclude the crowns from the GI volume.
    for branch in $CamphorLane/Canopy.find_children("*","GeometryInstance3D",true,false):
        branch.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
    menu.camera=camera
    menu.command.connect(handle_title)
    menu.cue.connect(sound.play)
    qa=OS.get_cmdline_user_args().has("campus-qa")
    gui=DisplayServer.get_name()!="headless" and not qa
    if gui:
        get_tree().auto_accept_quit=false
        get_window().close_requested.connect(close_game)
        get_window().focus_exited.connect(on_focus.bind(false))
        get_window().focus_entered.connect(on_focus.bind(true))
        focused = get_window().has_focus()
    get_window().size_changed.connect(update_antialiasing)
    if qa:
        set_quality(1)
        show_page(Page.WALK)
    else:
        prefs.read()
        prefs.apply(self,prefs.saved)
        show_page(Page.HOME)
        print("HUBU TITLE ready  frozen=",player.frozen,"  camera=",camera.current,"  menu=",menu.visible)


func on_focus(value: bool) -> void:
    focused = value
    player.aim = false
    sync_controls()


func sync_controls() -> void:
    player.frozen = page != Page.WALK or switching or not focused
    player.jump_queued = false
    player.aim = false
    hud.mouse_filter = Control.MOUSE_FILTER_STOP if page == Page.PAUSE else Control.MOUSE_FILTER_IGNORE
    if gui:
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if player.frozen else Input.MOUSE_MODE_CAPTURED


func show_page(value: Page) -> void:
    if value!=Page.WALK: $CampusActions.sports.close()
    page=value
    var title:=page in [Page.HOME,Page.TOUR]
    menu.hide()
    player.visible=not title
    if title and not camera.current:
        camera.start($Guide/Shade)
        sound.title(true)
    elif not title:
        camera.stop()
        player.camera.make_current()
    guide.tour=page==Page.TOUR
    if page in [Page.MAP,Page.TOUR]:
        guide.open(hud.point(),player.yaw,Vector2.INF if title else hud.target)
        if title:
            guide.modulate.a=0.
            guide.create_tween().tween_property(guide,"modulate:a",1.,.22)
    else:
        guide.hide()
    if page==Page.HOME: menu.open(menu.Screen.TITLE,prefs.values,selection)
    hud.visible=page in [Page.WALK,Page.PAUSE]
    hud.paused=page==Page.PAUSE
    hud.hover=-1
    hud.queue_redraw()
    sync_controls()


func close_map() -> void:
    if page==Page.TOUR: sound.play("back")
    show_page(Page.HOME if page==Page.TOUR else Page.WALK)


func mark(point: Vector2, destination: String) -> void:
    if page==Page.TOUR: return
    hud.target=point
    hud.destination=destination


func arrive(index: int) -> void:
    if page==Page.TOUR:
        transition(false,index)
        return
    var stop: Array = Atlas.STOPS[index]
    player.relocate(stop[2],stop[3],stop[4])
    hud.target=Vector2.INF
    hud.timer=0.
    hud.announce("已到达  "+stop[0])
    show_page(Page.WALK)


func handle_menu(action: int) -> void:
    match action:
        HUD.Action.RESUME: show_page(Page.WALK)
        HUD.Action.MAP: show_page(Page.MAP)
        HUD.Action.QUALITY:
            set_quality((hud.quality+1)%3)
            prefs.values.quality=hud.quality
            if not qa: prefs.write()
        HUD.Action.SETTINGS: handle_title("settings")
        HUD.Action.HOME: handle_title("leave")
        HUD.Action.QUIT: handle_title("quit")


func handle_title(action: String) -> void:
    if switching: return
    if menu.visible and menu.screen==menu.Screen.TITLE:
        selection=menu.chosen
    if action!="start": sound.play("back" if action=="back" else "ok")
    match action:
        "start": transition(false)
        "tour": show_page(Page.TOUR)
        "prev","next": camera.step(-1 if action=="prev" else 1)
        "music":
            prefs.values.enabled=1-prefs.values.enabled
            if prefs.values.enabled and prefs.values.music==0: prefs.values.music=65
            menu.music_enabled=bool(prefs.values.enabled)
            sound.mix(prefs.values)
            if not qa: prefs.write()
        "apply":
            var resize: bool=prefs.values.full!=menu.options.draft.full or prefs.values.resolution!=menu.options.draft.resolution
            prefs.values=menu.options.draft.duplicate()
            prefs.apply(self,resize)
            menu.options.note="设置已应用" if qa or prefs.write() else "已应用，无法保存设置"
        "back":
            if page==Page.PAUSE:
                menu.hide()
                hud.show()
                hud.hover=-1
                hud.queue_redraw()
            else: show_page(Page.HOME)
        "end": transition(true)
        "exit": close_game()
        _:
            var screens={"settings":menu.Screen.SETTINGS,"controls":menu.Screen.CONTROLS,
                "about":menu.Screen.ABOUT,"leave":menu.Screen.LEAVE,"quit":menu.Screen.QUIT}
            hud.hide()
            menu.open(screens[action],prefs.values)


func transition(home: bool, index: int=-1) -> void:
    if switching: return
    switching=true
    sync_controls()
    if not home:
        sound.play("ok")
        sound.title(false)
    curtain.modulate.a=0.
    curtain.show()
    var cover:=create_tween()
    cover.tween_property(curtain,"modulate:a",1.,.52)
    await cover.finished
    selection=0
    if home:
        player.strolling=false
        player.camera_distance=player.DEFAULT_CAMERA_DISTANCE
        player.relocate(player.home,player.home_yaw)
        $CampusActions.reset_session()
        hud.help_time=9.
        hud.toast_time=0.
        hud.timer=0.
        hud.target=Vector2.INF
        hud.destination=""
        hud.show_fps=false
        hud.minimal=false
        show_page(Page.HOME)
    else:
        if index>=0:
            var stop: Array=Atlas.STOPS[index]
            player.relocate(stop[2],stop[3],stop[4])
            hud.announce("已到达  "+stop[0])
        show_page(Page.WALK)
        hud.hide()
    var uncover:=create_tween()
    uncover.tween_property(curtain,"modulate:a",0.,.62)
    await uncover.finished
    curtain.hide()
    switching=false
    hud.visible=page==Page.WALK
    sync_controls()


func update_antialiasing() -> void:
    if DisplayServer.get_name()=="headless": return
    var pixels := get_window().size
    var anti := Viewport.MSAA_DISABLED
    if hud.quality==2:
        anti=Viewport.MSAA_4X
    elif hud.quality==1 and pixels.x*pixels.y<=2500000:
        anti=Viewport.MSAA_2X
    # Keep native resolution and temporal AA on high-density displays.
    if get_viewport().msaa_3d!=anti: get_viewport().msaa_3d=anti


func set_quality(level: int) -> void:
    hud.quality=level
    if DisplayServer.get_name()=="headless": return
    var forward := RenderingServer.get_current_rendering_method()=="forward_plus"
    var window := get_viewport()
    update_antialiasing()
    window.use_taa = forward
    window.mesh_lod_threshold = [2.55,1.4,0.85][level]
    sun.directional_shadow_max_distance = [60.,96.,155.][level]
    sun.directional_shadow_blend_splits = level>0
    if forward:
        env.ssao_enabled=level>0
        env.ssil_enabled=level>0
        env.ssr_enabled=level==2
        env.sdfgi_enabled=level==2
    hud.queue_redraw()


func _input(event: InputEvent) -> void:
    if switching:
        get_viewport().set_input_as_handled()
        return
    if page==Page.WALK and $CampusActions.sports.active():
        if focused and event is InputEventKey and event.pressed and not event.echo:
            $CampusActions.sports.key(event.physical_keycode if event.physical_keycode else event.keycode)
        if event is InputEventKey or not $CampusActions.sports.racing():
            get_viewport().set_input_as_handled()
        return
    if not (event is InputEventKey and event.pressed and not event.echo): return
    var code: int=event.physical_keycode if event.physical_keycode else event.keycode
    if code==KEY_F11:
        if gui:
            prefs.values.full=0 if get_window().mode==Window.MODE_FULLSCREEN else 1
            prefs.display(get_window())
            prefs.write()
            if menu.visible and menu.screen==menu.Screen.SETTINGS:
                menu.options.draft.full=prefs.values.full
                menu.queue_redraw()
    elif menu.visible:
        menu.key(code)
    elif page in [Page.MAP,Page.TOUR]:
        if code in [KEY_M,KEY_ESCAPE]: close_map()
        else: guide.key(code)
    elif page==Page.PAUSE:
        if code in [KEY_ESCAPE,KEY_ENTER,KEY_KP_ENTER]:
            handle_menu(hud.hover if hud.hover>=0 and code!=KEY_ESCAPE else HUD.Action.RESUME)
        elif code==KEY_M: show_page(Page.MAP)
        elif code in [KEY_W,KEY_S,KEY_UP,KEY_DOWN]:
            hud.hover=posmod(maxi(0,hud.hover)+(1 if code in [KEY_S,KEY_DOWN] else -1),HUD.Action.size())
            hud.queue_redraw()
            sound.play("move")
    elif page==Page.WALK:
        match code:
            KEY_M: show_page(Page.MAP)
            KEY_ESCAPE: show_page(Page.PAUSE)
            KEY_F3: hud.show_fps=not hud.show_fps
            KEY_H: hud.minimal=not hud.minimal
            KEY_R: player.recover()
            _: return
    get_viewport().set_input_as_handled()


func close_game() -> void:
    if not sound.silent:
        switching=true
        sound.stop_all()
        # Allow the mixer to retire the active Vorbis playbacks before freeing resources.
        await get_tree().create_timer(.19).timeout
    get_tree().quit()


func _exit_tree() -> void:
    if gui: get_tree().auto_accept_quit=true
    get_tree().physics_interpolation=saved_interpolation
    if gui: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
