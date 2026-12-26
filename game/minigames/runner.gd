extends RefCounted

const SCENES = {
    "patrol":preload("res://game/minigames/patrol/patrol.tscn"),
    "seats":preload("res://game/minigames/library/library.tscn"),
    "meal":preload("res://game/minigames/cafeteria/cafeteria.tscn"),
    "defense":preload("res://game/minigames/defense/defense.tscn")
}
var game
var active
var key := ""
var ticket := 0

func start(app,id: String) -> void:
    if active or id not in SCENES: return
    game=app
    key=id
    var q=app.sim.quests
    ticket=q.tasks[id].ticket if q.active(id) else q.begin(id,{},false)
    app.mouse(true)
    app.ui.clear_screen("challenge")
    app.ui.notice_back.hide()
    app.ui.notice_timer=0
    app.route.clear()
    app.player().velocity.x=0
    app.player().velocity.z=0
    app.player().speed=0
    active=SCENES[id].instantiate()
    app.ui.overlay.add_child(active)
    active.capture_changed.connect(capture)
    active.finished.connect(finish)
    active.abandoned.connect(cancel)
    active.sound.connect(app.audio.play)
    active.stage_changed.connect(stage)
    if id=="patrol" and app.session.mode!="solo":
        active.classroom_action.connect(app.session.perform)
    var data: Dictionary=app.sim.data_for(id)
    data.practice=ticket==0
    active.begin(app.ui,data)

func stage(data: Dictionary) -> void:
    game.world.scenes.slide(game.world,data)
    if "slide" not in data: return
    game.player().model.hide()
    var camera: Camera3D=game.camera
    camera.fov=43
    camera.position=Vector3(-90.0,1.82,-116.18)
    camera.look_at(Vector3(-89.73 if data.mentor>=0 else -88.51,1.18,-119.89))

func capture(locked: bool) -> void:
    game.mouse(not locked)

func finish(result: Dictionary) -> void:
    if not active: return
    game.sim.complete_challenge(key,ticket,result)
    close()

func cancel() -> void:
    if not active: return
    var row: Dictionary=game.sim.quests.tasks[key]
    if row.ticket==ticket: game.sim.quests.cancel(key)
    close()

func close(resume_game := true) -> void:
    if not active: return
    active.ended=true
    active.hide()
    active.queue_free()
    active=null
    game.world.scenes.reset()
    if resume_game and game.session.active:
        game.camera.fov=65
        game.nav=""
        game.resume()
        game.follow(0)
    game=null
