extends Node3D

# Coordinates below are in the original table and sliding-door meshes.
# No additional layout, no nearest-object search through all campus meshes.
const Door = preload("res://scripts/world/library_door.gd")
const ArmReach = preload("res://scripts/player/arm_reach.gd")
const Court = preload("res://scripts/world/pickup_court.gd")
const Sports = preload("res://scripts/world/sports_npcs.gd")
const COFFEE = preload("res://scenes/props/coffee.tscn")
const TABLES := [Vector3(50.,.9,.165),Vector3(41.6,.9,-.55),Vector3(61.52,.9,.168)]
enum Step { FREE, APPROACH, PERFORM }
var step := Step.FREE
var cups: Array[Node3D]=[]
var doors: Array[Node3D]=[]
var court := Court.new()
var sports := Sports.new()
var rides := preload("res://scripts/world/campus_rides.gd").new()
var people := preload("res://scripts/world/campus_people.gd").new()
var voices := preload("res://scripts/world/campus_voices.gd").new()
var talk_target: Node3D
var waiting_for: Node3D
var semester := preload("res://scripts/semester/semester.gd").new()
var focus: Node3D
var anchor := Vector3.ZERO
var outward := Vector3.ZERO
var stand := Vector3.ZERO
var side := -1.
var prompt := ""
var requested := false
var picked := 0
var origins: Array[Transform3D]=[]
var elapsed := 0.
var committed := false
var delay := 0.
var ray := PhysicsRayQueryParameters3D.new()
var candidate := -INF
var left_arm: ArmReach
var wrist: int:
    get: return left_arm.wrist
@onready var player = $"../Explorer"
@onready var hud = $"../Guide/HUD"
@onready var rig: Skeleton3D = player.model.skeleton

func _ready() -> void:
    player.actions=self
    add_child(sports)
    add_child(court)
    add_child(people)
    add_child(rides)
    add_child(voices)
    add_child(semester)
    left_arm=ArmReach.new(rig,"Left")
    ray.collision_mask=5
    var library := $"../Library/Library"
    for i in 3:
        var item: MeshInstance3D=library.find_child("v%d *"%(1777+3*i),true,false)
        var door := Door.new()
        door.name="SlidingEntrance"
        door.bind(item,8.+8.*i,i!=1)
        doors.append(door)
    var tables: MeshInstance3D=$"../FoodStreet/Fenghua".find_child("v1845 *",true,false)
    for local in TABLES:
        var cup: Node3D=COFFEE.instantiate()
        add_child(cup,true)
        cup.global_transform=tables.global_transform*Transform3D(Basis.IDENTITY,local)
        cups.append(cup)
        origins.append(cup.transform)


func reset_session() -> void:
    cancel()
    voices.reset()
    for q in people.crowd: q.greet_after = 0.
    rides.reactions.reset()
    semester.reset_session()
    rides.reset_layout()
    player.stamina.restore(player.stamina.Rules.MAX_STAMINA)
    committed=false
    picked=0
    for i in cups.size():
        cups[i].transform=origins[i]
        cups[i].show()
    for i in doors.size():
        var door=doors[i]
        door.closed=0. if i==1 else 1.
        door.goal=door.closed
        door.apply_slide()


func set_prompt(value: String) -> void:
    if value==prompt: return
    prompt=value
    hud.queue_redraw()


func consider(node: Node3D, place: Vector3, approach: Vector3, hand: float) -> void:
    var actor: Vector3=player.global_position
    var diff:=place-actor
    if diff.y<.46 or diff.y>1.74: return
    diff.y=0.
    var distance:=diff.length()
    if distance>1.82 or distance<.10: return
    var towards:=diff/distance
    if -towards.dot(approach)<.44: return
    var facing:=towards.dot(-player.model.global_basis.z.normalized())
    var look:=towards.dot(-player.camera.global_basis.z)
    if facing<.13 or look<-.15: return
    var score:=facing*.72+look*.4-distance*.56
    if score<=candidate: return
    # Only the first unobstructed grip in a forward cone is eligible.
    ray.from=actor+Vector3.UP*1.19
    ray.to=place-towards*.2
    var hit:=get_world_3d().direct_space_state.intersect_ray(ray)
    if hit: return
    candidate=score
    focus=node
    anchor=place
    outward=approach
    side=hand


func choose() -> void:
    candidate=-INF
    focus=null
    if player.is_on_floor() and not player.crouching:
        for cup in cups:
            if cup.visible and player.global_position.distance_squared_to(cup.global_position)<5.:
                consider(cup,cup.global_position+Vector3.UP*.083,cup.global_basis.z,-1.)
        for door in doors:
            var local: Vector3=door.to_local(player.global_position)
            if absf(local.x)>3.4 or absf(local.z)>1.98 or not door.available(): continue
            var front:=local.z>-.045
            var normal: Vector3=door.global_basis.z*(1. if front else -1.)
            for grip in [-1.,1.]:
                var point: Vector3=door.contact(grip)
                if not front: point-=door.global_basis.z*.21
                consider(door,point,normal,grip)
    if focus==null:
        set_prompt("")
    elif focus is Door:
        set_prompt(focus.prompt())
    else:
        set_prompt("拾取沙湖咖啡")


func begin() -> void:
    if focus==null: return
    if player.speed>4.3:
        player.action_hint.emit("放慢脚步后再交互")
        return
    if focus is Door and focus.blocked(player.global_position):
        player.action_hint.emit("请先离开移门轨道")
        return
    step=Step.APPROACH
    set_prompt("")
    player.aim=false
    player.jump_queued=false
    player.model.motion.emote=&""
    committed=false
    elapsed=0.
    var right:=Vector3.UP.cross(outward)
    stand=anchor+outward*(.412 if focus is Door else .445)+right*(.14 if focus is Door else .102)
    player.face_override=atan2(outward.x,outward.z)


func cancel() -> void:
    clear_interaction()
    voices.quiet()
    rides.leave(true)
    semester.close()
    people.close()
    sports.close()
    court.leave()
    player.face_override=INF
    if player.model.motion.emote in [&"collect",&"reach"]: player.model.motion.emote=&""
    if step!=Step.FREE and committed and focus!=null and not focus is Door: focus.hide()
    step=Step.FREE
    focus=null
    requested=false
    player.jump_queued=false
    elapsed=0.
    delay=.16
    set_prompt("")


func free_walk() -> bool:
    return step==Step.FREE and not rides.current and not court.league.active and not people.speaker and not sports.active() and not semester.is_open()

func clear_interaction() -> void:
    talk_target = null
    waiting_for = null
    requested = false
    set_prompt("")

# Compare only eligible E targets. The F prompt remains independent.
func check_interaction() -> bool:
    choose()
    var pos: Vector3 = player.global_position
    var best := pos.slide(Vector3.UP).distance_to(anchor.slide(Vector3.UP)) if focus else INF
    var host := sports.nearby_student()
    if host>=0:
        var distance := pos.distance_to(sports.students[host].global_position)
        if distance<best:
            best = distance
            focus = null
        else: host = -1
    var person := people.nearby()
    if person:
        var distance := pos.distance_to(person.actor.global_position)
        if distance<best:
            best = distance
            host = -1
            focus = null
        else: person = null
    var prop := semester.nearby_prop(best)
    talk_target = null
    if prop=="":
        if person: talk_target = person.actor
        elif host>=0: talk_target = sports.students[host]
    # A press during a sidestep waits for that student only. Keep moving
    # normally, so stepping away before the catch-up cancels the request.
    var interact := requested or (waiting_for!=null and waiting_for==talk_target)
    waiting_for = null
    requested = false
    if interact and talk_target:
        var landing: bool = person and person.data.has("court") and court.jumps[person.data.court]>0.
        if landing or not rides.reactions.ready_to_talk(talk_target):
            waiting_for = talk_target
            set_prompt("等%s站稳后交谈"%talk_target.get_meta("campus_name","同学"))
            return false
        clear_interaction()
        if host>=0: voices.quiet()
    if prop!="":
        focus = null
        set_prompt(semester.prompt(prop))
        if interact:
            voices.quiet()
            semester.interact(prop)
    elif person:
        var id: String = person.data.get("semester","") if person.data.interactable else ""
        set_prompt(semester.prompt(id) if id!="" else "和%s交谈"%person.data.name)
        if interact:
            set_prompt("")
            if id!="": semester.interact(id)
            else: people.begin(person)
    elif host>=0:
        set_prompt(sports.prompt(host))
        if interact:
            set_prompt("")
            sports.begin(host)
    else:
        if interact:
            if focus: begin()
            elif rides.candidate: player.action_hint.emit("按 F 骑上"+rides.candidate.spec.label)
            elif player.crouching: player.action_hint.emit("松开 Ctrl，站起来再交谈")
            elif not player.is_on_floor(): player.action_hint.emit("落地后再交互")
            elif cups.any(func(c):return c.visible and c.global_position.distance_to(pos)<2.35):
                player.action_hint.emit("站到桌子前，面向咖啡杯再按 E")
            elif doors.any(func(d):return d.global_position.distance_to(pos)<3.25):
                player.action_hint.emit("走到移门把手前，面向门把手再按 E")
            else: rides.explain_parking()
        return false
    return interact

func tick(dt: float) -> bool:
    for door in doors: door.tick(dt,player.global_position)
    delay=maxf(0.,delay-dt)
    if not court.league.help or not court.league.active: court.animate_nets(dt)
    if court.league.active:
        court.league.tick(dt)
        return true
    people.update(dt)
    if not rides.initialized: rides.register_fleet()
    semester.tick(dt)
    sports.animate_students(dt)
    rides.reactions.update(rides,dt)
    court.tick(dt)
    voices.update(dt)
    var toggle := rides.requested
    rides.requested = false
    if rides.current:
        clear_interaction()
        if toggle: rides.request_exit()
        player.stamina.ride(dt)
        rides.drive(dt)
        return true
    if step!=Step.FREE or not player.moving or delay>0. or player.crouching or not player.is_on_floor() or people.speaker or sports.active():
        rides.candidate = null
    if semester.is_open() or people.speaker:
        clear_interaction()
        rides.candidate = null
        player.travel(Vector2.ZERO,false,false,dt)
        return true
    if sports.active():
        clear_interaction()
        return sports.tick(dt)
    if step==Step.FREE:
        if player.moving and (delay<=0. or requested):
            if delay<=0. and not player.crouching and player.is_on_floor():
                var shown := rides.candidate
                rides.candidate = rides.nearest()
                if toggle and rides.candidate and rides.candidate==shown:
                    clear_interaction()
                    voices.quiet()
                    rides.mount(shown)
                    return true
            if toggle: rides.explain_parking()
            if check_interaction(): return true
        else: clear_interaction()
        requested=false
        if step==Step.FREE: return false
    elapsed+=dt
    player.jump_queued=false
    if step==Step.APPROACH:
        var offset:=Vector2(stand.x-player.position.x,stand.z-player.position.z)
        var distance:=offset.length()
        if elapsed>1.34:
            player.action_hint.emit("靠近正面再试")
            cancel()
            return false
        var axes: Vector2=offset.normalized().rotated(player.yaw)*minf(1.70,distance*9.)/player.walk_speed
        if distance<.034: axes=Vector2.ZERO
        player.travel(axes,false,false,dt)
        if distance<.075 and player.speed<.13 and absf(angle_difference(player.model.rotation.y,player.face_override))<.095:
            elapsed=0.
            step=Step.PERFORM
            player.model.motion.interact(&"reach" if focus is Door else &"collect",1.54 if focus is Door else .94)
        return true
    player.travel(Vector2.ZERO,false,false,dt)
    if focus is Door: open_door()
    else: collect()
    return true

func open_door() -> void:
    var blend:=smoothstep(.07,.39,elapsed)*(1.-smoothstep(.47,.72,elapsed))
    left_arm.reach_to(anchor,blend)
    if elapsed>=.42 and not committed:
        committed=true
        if not focus.toggle(player.global_position): player.action_hint.emit("门口有人，已停止关门")
    if elapsed>=1.3: cancel()


func collect() -> void:
    var blend:=smoothstep(.045,.254,elapsed)*(1.-smoothstep(.30,.47,elapsed))
    left_arm.reach_to(anchor,blend)
    if elapsed>=.267 and not committed:
        committed=true
        picked+=1
    if committed:
        var grip: Vector3=rig.global_transform*(rig.get_bone_global_pose(wrist)*Vector3(.016,-.087,-.017))
        focus.global_position=anchor.lerp(grip,smoothstep(.267,.35,elapsed))-Vector3.UP*.083
        if elapsed>=.715: focus.hide()
    if elapsed>=.91:
        player.action_hint.emit("已收好沙湖咖啡    %d / %d"%[picked,cups.size()])
        cancel()
