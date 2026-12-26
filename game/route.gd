extends RefCounted

const Places = preload("res://game/places.gd")
var grid := AStarGrid2D.new()
var points := PackedVector2Array()
var prev_from := Vector2i(999,999)
var prev_to := Vector2i(999,999)
var goal := Vector2.ZERO
var dots := []
var pin: Node3D

func setup(world: Node3D) -> void:
    grid.region = Rect2i(-232,-192,465,385)
    grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
    grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
    grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
    grid.update()
    for node in world.get_children():
        if not node is StaticBody3D:
            continue
        for shape in node.get_children():
            if not shape is CollisionShape3D or not shape.shape is BoxShape3D:
                continue
            var half: Vector3 = shape.shape.size * .5
            if half.y+shape.position.y < .16 or shape.position.y-half.y > 1.86:
                continue
            var center := Places.plane(shape.position)
            var extent := Places.plane(half)
            if absf(sin(shape.rotation.y))>.5:
                extent = Vector2(extent.y,extent.x)
            extent += Vector2(.65,.65)
            var start := Vector2i((center-extent).ceil())
            var end := Vector2i((center+extent).floor())
            grid.fill_solid_region(Rect2i(start,end-start+Vector2i.ONE).intersection(grid.region))
    for n in 32:
        var dot = world.dynamic(world,"tube",Vector3.ZERO,Vector3(.21,.039,.21),Color("ffb338"))
        dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        dot.visible = false
        dots.append(dot)
    pin = Node3D.new()
    world.add_child(pin)
    var cone = world.dynamic(pin,"cone",Vector3.ZERO,Vector3(.43,.48,.43),Color("ffbb31"))
    cone.rotation.x = PI
    world.dynamic(pin,"ball",Vector3(0,.3,0),Vector3(.41,.41,.41),Color("fff6b9"))
    pin.visible = false

func clear() -> void:
    for item in dots:
        item.visible = false
    pin.visible = false
    points.clear()
    prev_from = Vector2i(999,999)

func free_cell(p: Vector2) -> Vector2i:
    var center := Vector2i(p.round()).clamp(grid.region.position,grid.region.end-Vector2i.ONE)
    var best := center
    var dist := INF
    for radius in 10:
        for x in range(-radius,radius+1):
            for y in range(-radius,radius+1):
                var cell := center+Vector2i(x,y)
                if grid.region.has_point(cell) and not grid.is_point_solid(cell):
                    var d := p.distance_squared_to(Vector2(cell))
                    if d < dist:
                        dist = d
                        best = cell
        if is_finite(dist):
            break
    return best

func find(origin: Vector2, dest: Vector2) -> void:
    var start := free_cell(origin)
    var end := free_cell(dest)
    if prev_from==start and prev_to==end and goal==dest:
        return
    goal = dest
    prev_from = start
    prev_to = end
    points.clear()
    var cells := grid.get_id_path(start,end)
    for c in cells:
        points.append(Vector2(c))
    points.append(dest)
    var idx := 0
    var last := origin
    for p in points:
        if last.distance_to(p)>1.36 and p.distance_to(dest)>1.0:
            dots[idx].position = Places.xyz(p,.111)
            dots[idx].visible = true
            idx += 1
            last = p
            if idx>=dots.size():
                break
    for j in range(idx,dots.size()):
        dots[j].visible = false

func next_turn(pos: Vector2) -> Vector2:
    for p in points:
        if p.distance_to(pos)>1.48:
            return p
    return goal
