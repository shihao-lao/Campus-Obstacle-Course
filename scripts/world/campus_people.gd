extends Node3D

const Config = preload("res://scripts/world/campus_config.gd")
const Atlas = preload("res://scripts/world/campus_atlas.gd")
const Ground = preload("res://scripts/world/campus_space.gd")
const MenuPanel = preload("res://scripts/systems/sports_panel.gd")

class Person:
    var data: Dictionary
    var actor: Node3D
    var home: Vector3
    var destination: Vector3
    var returning := false
    var wait := 0.
    var clock := 0.
    var yaw := 0.
    var speed := 0.
    var enabled := true
    var riding := false

var crowd: Array[Person] = []
# Keep the original population stable across sessions. The shared roster also
# contains this semester's guests, so contacts and prompts see the same people.
var roster: Array[Person] = []
var speaker: Person
var selected := 0
var elapsed := 0.
var line := ""
var spawned := false
@onready var ground := Ground.new(get_world_3d())
@onready var player = get_parent().player
@onready var hud = get_parent().hud

func occupied(p: Vector3, radius: float, skip: Person = null) -> bool:
    for q in roster:
        if q.enabled and q!=skip and p.distance_squared_to(q.actor.global_position)<radius*radius: return true
    return false

func spawn() -> void:
    spawned = true
    for row in Config.PEOPLE:
        var base: Vector3 = Atlas.STOPS[row.stop][2]+Vector3(row.at.x,0.,row.at.y)
        for i in 32:
            var p := ground.floor_at(base+Vector3.RIGHT.rotated(Vector3.UP,i*2.4)*sqrt(i)*.66,.55,.85)
            if not p.is_finite() or occupied(p,1.12) or not ground.can_stand(p): continue
            crowd.append(add_student(row,p))
            break

func add_student(row: Dictionary, p: Vector3) -> Person:
    var q := Person.new()
    q.data = row
    q.home = p
    var path: Vector2 = row.get("path",Vector2.ZERO)
    q.destination = p+Vector3(path.x,0.,path.y)
    q.yaw = row.get("yaw",atan2(-path.x,-path.y))
    q.wait = randf_range(.2,3.6)
    q.actor = player.model.duplicate()
    q.actor.position = p
    q.actor.rotation.y = q.yaw
    q.actor.visible = false
    add_child(q.actor)
    var shirt := q.actor.find_child("CarbonTee",true,false) as MeshInstance3D
    var mat := shirt.get_active_material(0).duplicate() as StandardMaterial3D
    mat.albedo_texture = null
    mat.albedo_color = Color(row.shirt)
    shirt.set_surface_override_material(0,mat)
    q.actor.blink_clock = randf_range(.0,3.)
    q.actor.motion.elapsed = randf_range(.0,1.3)
    roster.append(q)
    return q

func nearby() -> Person:
    if not player.is_on_floor() or player.crouching: return null
    var best: Person
    var radius := Config.CHAT_RANGE
    for q in roster:
        if not q.enabled or q.riding or not q.data.interactable or q.actor.has_meta("yielding"): continue
        var d: float = q.actor.global_position.distance_to(player.global_position)
        if d>=radius: continue
        if ground.open_line(player.global_position+Vector3.UP*1.2,q.actor.global_position+Vector3.UP*1.2):
            best = q
            radius = d
    return best

func walk(q: Person, dt: float) -> void:
    q.wait -= dt
    var from := q.actor.global_position
    var delta := ((q.home if q.returning else q.destination)-from).slide(Vector3.UP)
    var next := Vector3.INF
    var step := 0.
    if q.wait<=0. and delta.length()>.10:
        q.yaw = atan2(-delta.x,-delta.z)
        if absf(angle_difference(q.actor.rotation.y,q.yaw))>.65: return
        step = minf(move_toward(q.speed,Config.PED_SPEED,dt*3.)*dt,delta.length())
        next = ground.floor_at(from+delta.normalized()*step,.135,.17)
    if next.is_finite() and not occupied(next,.83,q) and next.distance_to(player.global_position)>.82 and ground.can_stand(from,next-from):
        q.actor.global_position = next
        q.speed = step/dt
    else:
        q.speed = 0.
        if q.wait<=0.:
            q.returning = not q.returning
            q.wait = randf_range(1.1,3.9)

func update(dt: float) -> void:
    if not spawned: spawn()
    for q in roster:
        var offset: Vector3 = q.actor.global_position-player.global_position
        var d := offset.length_squared()
        q.actor.visible = q.enabled and d<75.*75.
        if not q.actor.visible or q.riding: continue
        if q.actor.has_meta("yielding"):
            q.speed = 0.
            continue
        q.clock += dt
        if d>18.*18. and q.clock<.09: continue
        var step := minf(.1,q.clock)
        q.clock = 0.
        if q!=speaker and q.data.has("path"): walk(q,step)
        var yaw := atan2(offset.x,offset.z) if q==speaker else q.yaw
        q.actor.pose(0. if q==speaker else q.speed,yaw,step,true,0.,false,INF)
        if q!=speaker:
            var visible_player := d<18. and ground.open_line(q.actor.global_position+Vector3.UP,player.global_position+Vector3.UP)
            q.actor.watch_passage(-offset if visible_player else Vector3.ZERO,step)
    if speaker:
        elapsed += dt
        hud.queue_redraw()

func begin(q: Person) -> void:
    speaker = q
    selected = 0
    elapsed = 0.
    line = q.data.get("hello","")
    q.actor.motion.gesture(&"talk")
    var delta: Vector3 = player.global_position-q.actor.global_position
    player.face_override = atan2(delta.x,delta.z)
    player.velocity = Vector3.ZERO
    player.aim = false
    player.jump_queued = false
    player.remaining_jump = 0.
    player.load_time = 0.
    player.model.motion.emote = &""
    hud.queue_redraw()

func close() -> void:
    if not speaker: return
    speaker.actor.motion.emote = &""
    speaker = null
    player.face_override = INF
    get_parent().delay = .15
    hud.queue_redraw()

func dialogue_keys() -> Array:
    return [KEY_1,KEY_2,KEY_3]

func key(code: int) -> void:
    if code in [KEY_DOWN,KEY_S,KEY_UP,KEY_W]:
        selected = posmod(selected+(1 if code in [KEY_DOWN,KEY_S] else -1),3)
    if code in [KEY_ENTER,KEY_KP_ENTER]: code = dialogue_keys()[selected]
    if code in dialogue_keys(): selected = dialogue_keys().find(code)
    match code:
        KEY_ESCAPE,KEY_3: close()
        KEY_1:
            var lines: Array = speaker.data.lines.duplicate()
            if lines.size()>1: lines.erase(line)
            line = lines.pick_random()
        KEY_2:
            if get_parent().semester.progress.advance("clue"):
                line = "刚有人在校史馆外捡到一串钥匙，快去看看！"
            else: line = speaker.data.tip
    hud.queue_redraw()

func draw() -> void:
    MenuPanel.dialogue(hud,self,speaker.data,Color("176c61"))
