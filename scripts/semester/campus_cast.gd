extends Node3D

const Rules = preload("semester_config.gd")
const Config = preload("res://scripts/world/campus_config.gd")
const Atlas = preload("res://scripts/world/campus_atlas.gd")
const Props = preload("props.gd")
@onready var actions = get_parent().get_parent()
@onready var people = actions.people
@onready var ground = people.ground
var members := {}
var things := {}
var visitors: Array[String] = []
var ready_for_play := false

func clear() -> void:
    for q in members.values():
        people.roster.erase(q)
        q.actor.queue_free()
    for thing in things.values(): thing.queue_free()
    things.clear()
    members.clear()
    visitors.clear()
    ready_for_play = false

# Survey a small area around a known outdoor map landing. A valid floor alone
# could still be behind a wall, under a building, or across a bicycle door zone.
func site(stop: int, offset: Vector2, radius: float, visitor := false) -> Vector3:
    var origin: Vector3 = Atlas.STOPS[stop][2]
    var start := origin+Vector3(offset.x,0.,offset.y)
    var landing: Vector3 = ground.floor_at(origin,.32,.56)
    if not landing.is_finite(): return Vector3.INF
    for i in 112:
        var sample := start+Vector3.RIGHT.rotated(Vector3.UP,2.4*i)*sqrt(i)*.61
        if visitor and sample.distance_to(start)>3.5: break
        if sample.distance_to(origin)<3.9 or sample.distance_to(origin)>10.5: continue
        if visitor and sample.distance_to(origin)>8.4: continue
        if not Atlas.inside(Vector2(sample.x,sample.z)): continue
        var point: Vector3 = ground.floor_at(sample,.38,.40)
        if not point.is_finite() or point.y<-.035 or point.y>.34: continue
        if not ground.can_stand(point): continue
        var facing := (origin-point).slide(Vector3.UP).normalized()
        var approach: Vector3 = ground.floor_at(point+facing*1.45,.3,.4)
        if not approach.is_finite() or not ground.can_stand(approach): continue
        if not ground.open_line(approach+Vector3.UP,point+Vector3.UP): continue
        if not ground.open_line(origin+Vector3.UP,point+Vector3.UP): continue
        if not ground.open_line(origin+Vector3.UP*.32,point+Vector3.UP*.32): continue
        if not ground.open_line(point+Vector3.UP*1.5,point+Vector3.UP*6.): continue
        if not clear_of_people(point,radius): continue
        if not clear_approach(landing,approach): continue
        # The standing probe clears small ledges by design. At a level plaza
        # also sweep the player's feet over narrow seams in the pavement.
        if visitor and absf(approach.y-landing.y)<.01:
            var start_pose := Transform3D(Basis.IDENTITY,landing+Vector3.UP*.002)
            if actions.player.test_move(start_pose,approach-landing): continue
        if actions.rides.fleet.any(func(b): return b.at.distance_squared_to(point)<6.76): continue
        if actions.cups.any(func(c): return c.global_position.distance_to(point)<2.*Config.CHAT_RANGE): continue
        if actions.doors.any(func(d): return d.global_position.distance_to(point)<6.): continue
        # An E press at the edge of a visitor's range must not select the
        # notice board or a collectible in front of the visitor.
        if things.values().any(func(t): return t.position.distance_to(point)<2.*Config.CHAT_RANGE): continue
        return point
    return Vector3.INF

# Test a body-width corridor, not just visibility at eye height. Leave room
# for a visitor to stop in front without being closer to another E target.
func clear_approach(landing: Vector3, stop: Vector3) -> bool:
    var path := stop-landing
    if not ground.can_stand(landing+Vector3.UP*.22,path): return false
    for q in people.roster:
        if q.data.has("path"): continue
        var along := clampf((q.home-landing).dot(path)/maxf(.01,path.length_squared()),0.,1.)
        if q.home.distance_to(landing+path*along)<1.: return false
        if q.data.interactable and q.home.distance_to(stop)<2.5: return false
    var steps := ceili(path.length()/.48)
    var last := landing
    for i in range(1,steps+1):
        var p: Vector3 = ground.floor_at(landing.lerp(stop,float(i)/steps),.35,.35)
        if not p.is_finite() or absf(p.y-last.y)>.22: return false
        last = p
    return true

func clear_of_people(point: Vector3, radius: float) -> bool:
    for host in actions.sports.students:
        if point.distance_to(host.global_position)<4.6: return false
    for q in people.roster:
        var path: Vector3 = q.destination-q.home
        var along := clampf((point-q.home).dot(path)/maxf(.001,path.length_squared()),0.,1.)
        if point.distance_to(q.home+path*along)<radius: return false
    return true

func place(id: String, title: String, stop: int, point: Vector3, color: String, talks: bool) -> void:
    var offset: Vector3 = point-Atlas.STOPS[stop][2]
    var data := {"name":title,"stop":stop,"shirt":color,"yaw":atan2(offset.x,offset.z),
        "interactable":talks,"semester":id}
    members[id] = people.add_student(data,point)

func spawn() -> void:
    for id in Rules.CAST:
        var row: Array = Rules.CAST[id]
        var p := site(row[1],row[2],4.)
        if not p.is_finite():
            push_error("No safe position for "+id)
            continue
        place(id,row[0],row[1],p,row[3],true)
    members.kai.enabled = false
    for id in Rules.PROPS:
        var row: Array = Rules.PROPS[id]
        var p := site(row[1],row[2],3.)
        if not p.is_finite():
            push_error("No safe position for "+id)
            continue
        var prop := Props.create(id)
        add_child(prop)
        prop.position = p
        prop.look_at(Atlas.STOPS[row[1]][2]*Vector3(1,0,1)+Vector3.UP*p.y)
        prop.visible = id=="board"
        things[id] = prop
    var sites := Rules.SITES.duplicate()
    # A first side quest within walking distance of the original spawn.
    var first: Array = sites.pop_front()
    sites.shuffle()
    sites.push_front(first)
    var names := Rules.NAMES.duplicate()
    names.shuffle()
    for row in sites:
        if visitors.size()>=Rules.VISITORS: break
        var delta := Vector2(randf_range(-1.3,1.3),randf_range(-1.3,1.3))
        var p := site(row[0],row[1]+delta,5.,true)
        if not p.is_finite(): continue
        var index := visitors.size()
        var id := "visitor_%d"%index
        place(id,names[index%names.size()],row[0],p,Rules.SHIRTS.pick_random(),index<Rules.GIVERS)
        visitors.append(id)
    ready_for_play = true
