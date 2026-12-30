extends Node3D

signal cursor_changed
const Game = preload("res://scripts/basketball/three_match.gd")
const Layer = preload("res://scripts/basketball/motion_layer.gd")
const Arm = preload("res://scripts/player/arm_reach.gd")
const HalfCamera = preload("res://scripts/basketball/half_camera.gd")
const Scoreboard = preload("res://scripts/basketball/scoreboard.gd")
const KIT = preload("res://shaders/court_jersey.gdshader")
const COLORS := ["06837b","10998a","107b78","d54923","df541c","b83d20"]
@onready var court = get_parent()
@onready var player = court.player
@onready var hud = court.hud
var active := false
var game: Game
var camera := HalfCamera.new()
var actors := []
var arms := []
var sideline_bikes: Array[MeshInstance3D] = []
var ball := Game.Ball.new()
var selection := 0
var last_score := 0
var prize := 0
var shoe_wait := 0.
var iron_wait := 0.
var camera_center := Vector2(0.,7.)
var help := false
var close_up := false

func _ready() -> void:
    visible = false
    add_child(ball)
    add_child(camera)
    game = Game.new(ball)
    game.practice_shot.connect(charge_practice_shot)

func charge_practice_shot() -> void:
    player.stamina.spend(player.stamina.Rules.SHOT_COST)

# Amortize character instantiation while approaching the court on foot.
func make_team(limit := 6) -> void:
    for i in range(actors.size(),mini(6,actors.size()+limit)):
        var actor = player.model.duplicate()
        actor.name = "Hooper"+str(i)
        actor.scale *= [1.127,1.1,1.195,1.12,1.15,1.21][i]
        add_child(actor)
        var shirt = actor.find_child("CarbonTee",true,false)
        var jersey := ShaderMaterial.new()
        jersey.shader = KIT
        jersey.set_shader_parameter("folds",shirt.get_active_material(0).normal_texture)
        jersey.set_shader_parameter("number",i%3+1)
        jersey.set_shader_parameter("team",Color(COLORS[i]))
        jersey.set_shader_parameter("trim",Color("efffe9") if i<3 else Color("fff3d3"))
        shirt.set_surface_override_material(0,jersey)
        var shorts = actor.find_child("IndigoDenim",true,false)
        var pants = shorts.get_active_material(0).duplicate()
        pants.albedo_texture = null
        pants.albedo_color = Color("163337") if i<3 else Color("311e24")
        pants.normal_scale = .48
        shorts.set_surface_override_material(0,pants)
        actor.motion.overlay = Layer.new(actor.skeleton)
        actor.motion.sprint_speed = Game.Rules.SKILLS[i%3][5]+.35
        actors.append(actor)
        arms.append([Arm.new(actor.skeleton,"Left"),Arm.new(actor.skeleton,"Right")])

func show_roam(value: bool) -> void:
    # The half-court sim has its own collision rules. A parked bicycle in
    # the lane should not appear to pass through the players. Leave its
    # campus position, collider and original visibility intact on return.
    if value:
        for bike in sideline_bikes:
            if is_instance_valid(bike): bike.show()
        sideline_bikes.clear()
    else:
        for bike in court.actions.rides.fleet:
            if not bike.visual or not bike.visual.visible: continue
            var at: Vector3 = court.to_local(bike.at)
            if absf(at.x)<court.RANGE.x and absf(at.z)<court.RANGE.y and absf(at.y)<1.:
                sideline_bikes.append(bike.visual)
                bike.visual.hide()
    for a in court.actors: a.visible = value
    for b in [court.main,court.practice,court.warmup]: b.visible = value
    court.actions.sports.students[0].visible = value
    player.model.visible = value
    player.velocity = Vector3.ZERO
    player.jump_queued = false
    player.aim = false
    player.remaining_jump = 0.
    player.load_time = 0.
    player.model.motion.preload_jump = 0.
    player.face_override = INF
    court.actions.requested = false
    court.actions.set_prompt("")

func enter(mode := Game.Mode.MATCH) -> void:
    make_team()
    court.visible = true
    active = true
    visible = true
    show_roam(false)
    selection = 0
    help = false
    game.mode = mode
    # Rotate the whole session, including its camera, so W always drives
    # toward the chosen rim. The simulation uses one court coordinate frame.
    rotation.y = PI if game.training and court.location(court.PLAYER).z<-.5 else 0.
    game.auto_play = false
    game.reset()
    for i in actors.size(): actors[i].visible = i<game.roster.size()
    last_score = 0
    prize = 0
    shoe_wait = 0.
    iron_wait = 0.
    camera_center = Vector2(0.,7.)
    camera.make_current()
    for p in game.roster: pose_start(p)
    follow(1.)
    reset_physics_interpolation()
    cursor_changed.emit()
    hud.queue_redraw()

func pose_start(p: Game.Hooper) -> void:
    var actor = actors[p.id]
    actor.position = game.world(p.pos)
    actor.rotation.y = atan2(p.face.x,-p.face.y)
    actor.motion.reset()

# A key-up can be lost to the help overlay or to a different window.
func interrupt_practice() -> void:
    if not active or not game.training: return
    game.pending = 0
    game.quick_release = false
    var p := game.roster[game.controlled]
    if p.move!=&"shoot" or p.released: return
    if p.height<=.001:
        p.start(&"idle",0.)
    elif p.timing<0.:
        p.timing = p.age

func leave() -> void:
    if not active: return
    if game.training:
        hud.announce("结束训练    我方 %d 分" % game.score[0])
    active = false
    help = false
    visible = false
    show_roam(true)
    player.camera.make_current()
    player.model.motion.reset()
    court.actions.delay = .18
    cursor_changed.emit()
    hud.queue_redraw()

func adjust(direction: int) -> void:
    var r := game.rules
    match selection:
        0: r.target = r.TARGETS[posmod(r.TARGETS.find(r.target)+direction,r.TARGETS.size())]
        1: r.difficulty = posmod(r.difficulty+direction,3)
        2: r.clock = r.CLOCKS[posmod(r.CLOCKS.find(r.clock)+direction,r.CLOCKS.size())]
        3: r.require_clear = not r.require_clear
    court.sound.play("move")

func shows_cursor() -> bool:
    return active and (help or game.phase in [Game.Phase.READY,Game.Phase.FINAL])

func play_or_restart() -> void:
    if game.phase==Game.Phase.FINAL:
        enter()
    elif game.phase==Game.Phase.READY:
        game.begin()
        court.sound.play("ok")
        cursor_changed.emit()

func show_help(value: bool) -> void:
    if value: interrupt_practice()
    help = value
    cursor_changed.emit()
    hud.queue_redraw()

func pointer(event: InputEventMouse) -> void:
    var click: bool = event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed
    var place := event.position
    if help:
        if click: show_help(false)
        return
    if game.phase==Game.Phase.FINAL:
        if not click: return
        var offset: Vector2 = place-hud.size*.5
        if Rect2(-170,146,340,56).has_point(offset):
            if offset.x<0.: play_or_restart()
            else: leave()
        return
    var local: Vector2 = place-Scoreboard.lobby_origin(hud)
    if Rect2(18,126,330,172).has_point(local):
        selection = clampi(floori((local.y-126.)/43.),0,3)
        if click: adjust(-1 if local.x<265. else 1)
        elif event is InputEventMouseButton and event.pressed:
            if event.button_index==MOUSE_BUTTON_WHEEL_UP: adjust(1)
            elif event.button_index==MOUSE_BUTTON_WHEEL_DOWN: adjust(-1)
        hud.queue_redraw()
    elif click:
        if Rect2(18,342,214,48).has_point(local): play_or_restart()
        elif Rect2(237,342,116,48).has_point(local): leave()
        elif Rect2(208,299,144,38).has_point(local): show_help(true)

func handle(event: InputEvent) -> void:
    if shows_cursor() and event is InputEventMouse:
        pointer(event)
        return
    if not event is InputEventKey or event.echo: return
    var code: int = event.physical_keycode if event.physical_keycode else event.keycode
    if event.pressed:
        if code==KEY_ESCAPE and help:
            show_help(false)
            return
        if code==KEY_ESCAPE or code==(KEY_B if game.training else KEY_V):
            leave()
            return
        if code==KEY_H:
            show_help(not help)
            return
        if help: return
        if code==KEY_T and game.training:
            enter(Game.Mode.SCRIMMAGE if game.mode==Game.Mode.PRACTICE else Game.Mode.PRACTICE)
            return
        if code==KEY_F: close_up = not close_up
    if help: return
    if game.phase in [Game.Phase.FINAL,Game.Phase.READY]:
        if not event.pressed: return
        if code in [KEY_ENTER,KEY_KP_ENTER]:
            play_or_restart()
        elif game.phase==Game.Phase.READY:
            match code:
                KEY_UP,KEY_W: selection = posmod(selection-1,4)
                KEY_DOWN,KEY_S: selection = posmod(selection+1,4)
                KEY_LEFT,KEY_A: adjust(-1)
                KEY_RIGHT,KEY_D: adjust(1)
        hud.queue_redraw()
        return
    game.key(code,event.pressed)

func tick(dt: float) -> void:
    if help:
        hud.queue_redraw()
        return
    game.move_input = Vector2(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),
        float(Input.is_physical_key_pressed(KEY_W))-float(Input.is_physical_key_pressed(KEY_S)))
    game.sprint = Input.is_key_pressed(KEY_SHIFT)
    game.walk = Input.is_physical_key_pressed(KEY_X)
    game.stance = Input.is_key_pressed(KEY_CTRL)
    var prev_owner := ball.owner_id
    var prev_speed := game.roster[game.controlled].speed
    var phase := game.phase
    game.tick(dt)
    if phase==Game.Phase.LIVE:
        if game.training:
            var p := game.roster[game.controlled]
            player.stamina.travel(dt,p.speed>.1 and not game.move_input.is_zero_approx(),game.sprint,false,true,court.actions.semester.carrying())
        else:
            player.stamina.spend(player.stamina.Rules.MATCH_COST*dt)
    if not game.training and phase!=game.phase and game.phase==Game.Phase.FINAL:
        if game.score[0]>game.score[1]:
            prize = court.actions.semester.progress.sports_result("match",1.)
        cursor_changed.emit()
    sound_effects(dt,prev_owner,prev_speed)
    for p in game.roster: pose(p,dt)
    follow(dt)
    hud.queue_redraw()

func sound_effects(dt: float, prev_owner: int, prev_speed: float) -> void:
    var mine := game.roster[game.controlled]
    iron_wait -= dt
    shoe_wait -= dt
    if game.phase in [Game.Phase.READY,Game.Phase.FINAL]: return
    if game.dribble_hit>0.:
        court.sound.dribble(game.roster[game.controlled].pos.distance_to(game.flat(ball.position))*.4,game.dribble_hit)
    if game.score[0]+game.score[1]!=last_score:
        last_score = game.score[0]+game.score[1]
        court.swish(court.to_local(ball.global_position).z,absf(ball.velocity.y))
        court.sound.court_hit(&"net",.94)
    if prev_owner<0 and iron_wait<=0. and game.phase!=Game.Phase.CHECK:
        if ball.rim_speed>.58:
            court.sound.court_hit(&"rim",clampf(ball.rim_speed*.16,.18,.81))
            iron_wait = .071
        elif ball.board_speed>.64:
            court.sound.court_hit(&"glass",clampf(ball.board_speed*.17,.3,.87))
            iron_wait = .06
    if ball.owner_id>=0 and prev_owner!=ball.owner_id:
        court.sound.court_hit(&"palm",.62 if game.phase==Game.Phase.LIVE else .28)
    if shoe_wait>0. or game.phase!=Game.Phase.LIVE: return
    for p in game.roster:
        var stopped := p.last_speed-p.speed>1.55 and p.last_speed>2.6
        var cross := p.cross_time>.31 or (p.contact_time>.379 and p.speed>1.8)
        if (stopped or cross) and p.height<=.001:
            var focus := .36 if p==mine and prev_speed>1.5 else .19
            court.sound.court_hit(&"shoe",focus/(1.+mine.pos.distance_to(p.pos)*.15),.89+p.id*.043)
            shoe_wait = .37
            break

func follow(dt: float) -> void:
    var track := game.flat(ball.position)
    if ball.owner_id<0 and game.phase==Game.Phase.LIVE:
        track += game.flat(ball.velocity)*clampf(ball.flight,0.,.145)
    var focus := game.roster[game.controlled].pos.lerp(track,.57)
    var center := Vector2(0.,7.).lerp(focus,.63 if close_up else .29)
    if game.phase==Game.Phase.READY: center = Vector2(-2.24,7.)
    camera_center = camera_center.lerp(center,1.-exp(-5.6*dt))
    camera.compose(game,camera_center,dt,close_up and game.phase!=Game.Phase.READY)

func pose(p: Game.Hooper, dt: float) -> void:
    var actor = actors[p.id]
    var facing := atan2(p.face.x,-p.face.y)
    actor.position = game.world(p.pos,p.height)
    actor.motion.direction = Vector2(-p.velocity.x,p.velocity.y).normalized().rotated(facing) if p.speed>.1 else Vector2.UP
    actor.motion.overlay.prepare(game,p,dt,actor.motion.phase)
    actor.pose(p.speed,facing,dt,p.height<.001,p.vertical,false,lerpf(.79,p.height,smoothstep(.0,1.28,-p.vertical)) if p.vertical<0. else INF)
    actor.motion.overlay.arms(p,game,actor,arms[p.id])

func draw(target) -> void:
    Scoreboard.draw(target,self)
