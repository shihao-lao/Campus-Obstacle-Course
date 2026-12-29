extends Node3D

# The authored v019 door set is already modelled open. Separate only the
# front glazing, trim, push bar and vinyl by their original indexed faces.
# The frame, sensor, sill, lamp and rear glazing stay exactly where they were.
const OFFSET := 1.898
const TRAVEL := 1.248
const MOVING := ["F | 蓝玻璃","F | 铝合金","F | 钢梁","F | 门扇 · 蓝色防撞带","F | 包边 · 暖白"]
var panels: Array[AnimatableBody3D] = []
var closed := 0.
var goal := 0.
var center := 0.
var original_triangles := 0
var moving_triangles := 0

func bind(source: MeshInstance3D, local_x: float, start_closed: bool) -> void:
    source.add_child(self)
    position=Vector3(local_x,4.62,0.)
    center=local_x
    var frame:=ArrayMesh.new()
    var left:=ArrayMesh.new()
    var right:=ArrayMesh.new()
    var old:=source.mesh
    for i in old.get_surface_count():
        var data:=old.surface_get_arrays(i)
        var material:=old.surface_get_material(i)
        var vertices: PackedVector3Array=data[Mesh.ARRAY_VERTEX]
        var indices: PackedInt32Array=data[Mesh.ARRAY_INDEX]
        var parts: Array[PackedInt32Array]=[PackedInt32Array(),PackedInt32Array(),PackedInt32Array()]
        var moves:=material.resource_name in MOVING
        for j in range(0,indices.size(),3):
            var a:=vertices[indices[j]]
            var b:=vertices[indices[j+1]]
            var c:=vertices[indices[j+2]]
            var part:=0
            if moves and minf(a.z,minf(b.z,c.z))>-.105 and maxf(a.y,maxf(b.y,c.y))<7.76:
                part=1 if (a.x+b.x+c.x)/3.<center else 2
                moving_triangles+=1
            original_triangles+=1
            for v in 3: parts[part].append(indices[j+v])
        for part in 3:
            if parts[part].is_empty(): continue
            data[Mesh.ARRAY_INDEX]=parts[part]
            var mesh: ArrayMesh=[frame,left,right][part]
            mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
            mesh.surface_set_material(mesh.get_surface_count()-1,material)
    assert(moving_triangles>0 and left.get_surface_count()==right.get_surface_count())
    source.mesh=frame
    for j in 2:
        var x:=(-1. if j==0 else 1.)*OFFSET
        var body:=AnimatableBody3D.new()
        body.name="Left" if j==0 else "Right"
        body.sync_to_physics=false
        body.collision_layer=1
        body.collision_mask=0
        add_child(body)
        var shape:=CollisionShape3D.new()
        var glass:=BoxShape3D.new()
        glass.size=Vector3(1.30,3.10,.10)
        shape.shape=glass
        shape.position=Vector3(0.,1.56,-.045)
        body.add_child(shape)
        var surface:=MeshInstance3D.new()
        surface.mesh=left if j==0 else right
        surface.position=-position-Vector3.RIGHT*x
        surface.set_meta("door_panel",true)
        body.add_child(surface)
        panels.append(body)
    closed=1. if start_closed else 0.
    goal=closed
    apply_slide()


func apply_slide() -> void:
    var extent:=OFFSET-TRAVEL*smoothstep(0.,1.,closed)
    panels[0].position.x=-extent
    panels[1].position.x=extent


func blocked(actor: Vector3) -> bool:
    var local:=to_local(actor)
    return absf(local.x)<1.65 and absf(local.z+.045)<.46 and absf(local.y)<2.


func tick(dt: float, actor: Vector3) -> void:
    if is_equal_approx(closed,goal): return
    if goal>closed and blocked(actor): goal=0.
    closed=move_toward(closed,goal,dt/.81)
    apply_slide()


func toggle(actor: Vector3) -> bool:
    if goal<.5 and blocked(actor): return false
    goal=0. if goal>.5 else 1.
    return true


func contact(side: float) -> Vector3:
    var x:=.171+TRAVEL*(1.-smoothstep(0.,1.,closed))
    return to_global(Vector3(side*x,1.17,.075))

func available() -> bool:
    return is_equal_approx(closed,goal)

func prompt() -> String:
    return "打开图书馆移门" if goal>.5 else "关闭图书馆移门"
