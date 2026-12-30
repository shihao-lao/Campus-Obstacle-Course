extends RefCounted

const SIZES := [Vector2i(960,540),Vector2i(1280,720),Vector2i(1600,900),Vector2i(1920,1080),Vector2i(2560,1440),Vector2i(3840,2160)]
const CAPS := [30,60,90,120,144,0]
const DEFAULT := {"quality":1,"full":0,"resolution":1,"vsync":1,"cap":2,
    "master":80,"music":65,"fx":60,"ambient":0,"sensitivity":100,"invert":0,"enabled":1}
const LIMITS := {"quality":2,"full":1,"resolution":5,"vsync":1,"cap":5,"master":100,
    "music":100,"fx":100,"ambient":100,"sensitivity":200,"invert":1,"enabled":1}
var values := DEFAULT.duplicate()
var path := "user://campus.cfg"
var saved := false

func read() -> void:
    var file:=ConfigFile.new()
    saved=file.load(path)==OK
    if not saved: return
    for k in DEFAULT:
        var n=file.get_value("options",k,DEFAULT[k])
        if n is int: values[k]=clampi(n,20 if k=="sensitivity" else 0,LIMITS[k])
    # Older saves wrote 45 even if the player never touched the ambience slider.
    if not file.has_section_key("meta","version") and values.ambient==45:
        values.ambient=DEFAULT.ambient

func write() -> bool:
    var file:=ConfigFile.new()
    file.set_value("meta","version",1)
    for k in values: file.set_value("options",k,values[k])
    saved=file.save(path)==OK
    return saved

func apply(app, resize: bool) -> void:
    if values.music==0: values.enabled=0
    app.set_quality(values.quality)
    app.player.look_sensitivity=.0022*float(values.sensitivity)/100.
    app.player.invert_y=bool(values.invert)
    app.sound.mix(values)
    if not app.gui: return
    Engine.max_fps=CAPS[values.cap]
    DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if values.vsync else DisplayServer.VSYNC_DISABLED)
    if resize: display(app.get_window())

func display(window: Window) -> void:
    var pixels: Vector2i=SIZES[values.resolution]
    if values.full:
        window.mode=Window.MODE_FULLSCREEN
        # Fullscreen keeps the monitor timing and native UI, scaling only the 3D world.
        var native:=DisplayServer.screen_get_size(window.current_screen)
        window.scaling_3d_scale=clampf(float(pixels.y)/native.y,.25,2.)
    else:
        window.mode=Window.MODE_WINDOWED
        window.scaling_3d_scale=1.
        var work:=DisplayServer.screen_get_usable_rect(window.current_screen)
        var fit:=minf(1.,minf(float(work.size.x-24)/pixels.x,float(work.size.y-56)/pixels.y))
        window.size=Vector2i(Vector2(pixels)*fit).max(Vector2i(960,540))
        window.position=work.position+(work.size-window.size)/2
