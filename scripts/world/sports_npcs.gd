extends Node3D

enum Phase { IDLE, MENU, SHOOT, RACE, RESULT }
enum Venue { COURT, TRACK }
const STUDENTS := [
    {
        "name":"阿泽", "place":"一期篮球场", "position":Vector3(354.9,.036,-229.45),
        "radius":3.2, "yaw":.45, "shirt":Color("ee8545"),
        "challenge":"限时投篮", "hello":"等人凑半场呢。要不要先比比投篮？",
        "lines":["三号场傍晚最抢手，下课得跑着来占场。","刚才那记空心球，连隔壁场的同学都叫好了！","投完这组就去风华园，你想吃什么？"]
    },
    {
        "name":"小林", "place":"一号体育场", "position":Vector3(189.45,-.055,-63.45),
        "radius":3.7, "yaw":-1.35, "shirt":Color("46c9b5"),
        "challenge":"绕圈计时", "hello":"我来掐表。跟着金色标记跑一圈，怎么样？",
        "lines":["体测那天我起跑太快，最后半圈全靠室友喊加油。","弯道出来就是直道，到那儿再加速。","晚自习前来跑两圈，正好赶得上看日落。"]
    }
]
const SHOT_SECONDS := 15.
const SHOT_COOLDOWN := .48
const SWEEP_SECONDS := 1.05
const HIT_HALF_WIDTH := .115
const CHECK_RADIUS := 4.5
const RESULT_SECONDS := 3.
const FIELD_CENTER := Vector2(265.,-79.)
const FIELD_ANGLE := deg_to_rad(-24.)
const HALF_STRAIGHT := 42.2
const LANE_RADIUS := 41.38
const FIELD_LIMIT := 55. # Outer edge of the lanes plus room to recover a missed turn.

@onready var player = get_parent().player
@onready var hud = get_parent().hud
@onready var sound = $"../../Sound"
var students: Array[Node3D] = []
var phase := Phase.IDLE
var venue := -1
var line := ""
var elapsed := 0.
var made := 0
var attempts := 0
var last_shot := -1.
var points: Array[Vector2] = []
var next := 0
var marker: Node3D


func _ready() -> void:
    for config in STUDENTS:
        # Copy only Explorer/Avatar (Kai + ground contact), never its input or camera.
        var student: Node3D = player.model.duplicate()
        student.name = config.name
        student.position = config.position
        student.rotation.y = config.yaw
        add_child(student)
        var tee := student.find_child("CarbonTee",true,false) as MeshInstance3D
        if tee:
            var cloth := tee.get_active_material(0).duplicate() as StandardMaterial3D
            cloth.albedo_texture = null
            cloth.albedo_color = config.shirt
            tee.set_surface_override_material(0,cloth)
        students.append(student)


func active() -> bool:
    return phase != Phase.IDLE


func racing() -> bool:
    return phase == Phase.RACE


func nearby_student() -> int:
    if not player.is_on_floor() or player.crouching: return -1
    for i in students.size():
        var distance: float = player.global_position.distance_to(students[i].global_position)
        if distance <= STUDENTS[i].radius: return i
    return -1


func prompt(index: int) -> String:
    return "和%s交谈" % STUDENTS[index].name


func animate_students(dt: float) -> void:
    for i in students.size():
        var student = students[i]
        var offset: Vector3 = student.global_position-player.global_position
        if offset.length_squared() > 45.*45.: continue
        var facing: float = STUDENTS[i].yaw
        if venue == i and not racing() and offset.length_squared() > .01:
            facing = atan2(offset.x,offset.z)
        student.pose(0.,facing,dt,true,0.,false,INF)


func begin(index: int) -> void:
    venue = index
    phase = Phase.MENU
    line = STUDENTS[index].hello
    var offset: Vector3 = player.global_position-students[index].global_position
    player.face_override = atan2(offset.x,offset.z)
    player.velocity = Vector3.ZERO
    player.aim = false
    player.jump_queued = false
    player.remaining_jump = 0.
    player.model.motion.emote = &""
    students[index].motion.gesture(&"talk")
    hud.queue_redraw()


func close() -> void:
    if not active(): return
    clear_marker()
    students[venue].motion.emote = &""
    player.face_override = INF
    player.jump_queued = false
    player.aim = false
    phase = Phase.IDLE
    venue = -1
    elapsed = 0.
    attempts = 0
    made = 0
    last_shot = -1.
    line = ""
    points.clear()
    next = 0
    hud.queue_redraw()


func key(code: int) -> void:
    if code == KEY_ESCAPE:
        close()
        return
    match phase:
        Phase.MENU:
            match code:
                KEY_1:
                    var choices: Array = STUDENTS[venue].lines.duplicate()
                    if choices.size() > 1: choices.erase(line)
                    line = choices.pick_random()
                    if students[venue].motion.emote != &"talk":
                        students[venue].motion.gesture(&"talk")
                    sound.play("move")
                KEY_2:
                    elapsed = 0.
                    line = ""
                    if venue == Venue.COURT:
                        phase = Phase.SHOOT
                    else:
                        start_lap()
                    sound.play("ok")
                KEY_3: close()
        Phase.SHOOT:
            if code == KEY_SPACE and elapsed-last_shot >= SHOT_COOLDOWN:
                # 暂用 Kai 待机姿势和 HUD 出手反馈，在此替换为专属投篮动作。
                last_shot = elapsed
                attempts += 1
                var hit := absf(cursor()-.5) <= HIT_HALF_WIDTH
                if hit: made += 1
                var early := fmod(elapsed/SWEEP_SECONDS,1.) < .5
                line = "命中！" if hit else ("偏早了" if early else "偏晚了")
                sound.play("ok" if hit else "back")
        Phase.RESULT:
            if code in [KEY_ENTER,KEY_KP_ENTER,KEY_E]: close()
    hud.queue_redraw()


func cursor() -> float:
    return pingpong(elapsed/SWEEP_SECONDS,1.)


# Driven by Explorer's physics step, so losing window focus suspends both clocks.
# Return false only when normal movement should run this frame.
func tick(dt: float) -> bool:
    elapsed += dt
    match phase:
        Phase.SHOOT:
            if elapsed >= SHOT_SECONDS:
                finish("投中 %d / %d 球    ·    %d 分" % [made,attempts,made*2])
        Phase.RACE:
            var here: Vector2 = hud.point()
            var local := (here-FIELD_CENTER).rotated(-FIELD_ANGLE)
            if Vector2(maxf(absf(local.x)-HALF_STRAIGHT,0.),local.y).length() > FIELD_LIMIT:
                close()
                hud.announce("已离开体育场，计时取消")
                return false
            if here.distance_to(points[next]) <= CHECK_RADIUS:
                next += 1
                if next == points.size():
                    finish("完赛用时    %.2f 秒" % elapsed)
                else:
                    move_marker()
                    sound.play("move")
        Phase.RESULT:
            if elapsed >= RESULT_SECONDS:
                close()
                return false
    if phase != Phase.MENU: hud.queue_redraw()
    if racing(): return false
    player.travel(Vector2.ZERO,false,false,dt)
    return true


func finish(summary: String) -> void:
    clear_marker()
    line = summary
    phase = Phase.RESULT
    elapsed = 0.
    player.velocity = Vector3.ZERO
    sound.play("ok")


func start_lap() -> void:
    phase = Phase.RACE
    player.face_override = INF
    # Invert campus_surface.gdshader's field transform. Start on the west bend.
    for degrees in [-135,-90]:
        add_bend(-HALF_STRAIGHT,degrees)
    points.append(FIELD_CENTER+Vector2(0,-LANE_RADIUS).rotated(FIELD_ANGLE))
    for degrees in [-90,-45,0,45,90]:
        add_bend(HALF_STRAIGHT,degrees)
    points.append(FIELD_CENTER+Vector2(0,LANE_RADIUS).rotated(FIELD_ANGLE))
    for degrees in [90.,135.,180.,202.5]:
        add_bend(-HALF_STRAIGHT,degrees)
    # The map landing faces the football field. Point down the track once at start.
    var direction: Vector2 = points[0]-hud.point()
    player.yaw = atan2(-direction.x,-direction.y)
    # Only the next checkpoint needs a visible mesh. Reuse it for the whole lap.
    marker = Node3D.new()
    add_child(marker)
    var gold := StandardMaterial3D.new()
    gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    gold.albedo_color = hud.GOLD.lightened(.2)
    var ring := TorusMesh.new()
    ring.inner_radius = CHECK_RADIUS-.16
    ring.outer_radius = CHECK_RADIUS+.06
    var beacon := CylinderMesh.new()
    beacon.top_radius = .24
    beacon.bottom_radius = 0.
    beacon.height = .8
    for shape in [ring,beacon]:
        var mesh := MeshInstance3D.new()
        mesh.mesh = shape
        mesh.material_override = gold
        mesh.position.y = 2.6 if shape == beacon else 0.
        mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        marker.add_child(mesh)
    move_marker()


func add_bend(center_x: float, degrees: float) -> void:
    var local := Vector2(center_x,0.)+Vector2.RIGHT.rotated(deg_to_rad(degrees))*LANE_RADIUS
    points.append(FIELD_CENTER+local.rotated(FIELD_ANGLE))


func move_marker() -> void:
    marker.global_position = Vector3(points[next].x,.02,points[next].y)


func clear_marker() -> void:
    if marker:
        marker.queue_free()
        marker = null
