extends RefCounted

var rig: Skeleton3D
var pole: Vector3
var wrist: int
var elbow: int
var upper: int
var shoulder: int

func _init(skeleton: Skeleton3D, side: String) -> void:
    rig=skeleton
    pole=Vector3(-.85 if side=="Left" else .85,-.72,.08)
    wrist=rig.find_bone(side+"Hand")
    elbow=rig.find_bone(side+"LowerArm")
    upper=rig.find_bone(side+"UpperArm")
    shoulder=rig.find_bone(side+"Shoulder")

func reach_to(point: Vector3, influence: float, fingers := Vector3.ZERO) -> void:
    if influence<.001: return
    var a:=rig.get_bone_global_pose(upper)
    var b:=rig.get_bone_global_pose(elbow)
    var c:=rig.get_bone_global_pose(wrist)
    var palm := c.basis
    if not fingers.is_zero_approx():
        var axis := (palm*Vector3.DOWN).normalized()
        var orient := Quaternion(axis,fingers.normalized())
        palm = Basis(orient)*palm
    var goal:=rig.to_local(point)-palm*Vector3(.016,-.087,-.017)
    var segment:=goal-a.origin
    var first:=a.origin.distance_to(b.origin)
    var second:=b.origin.distance_to(c.origin)
    var axis:=segment.normalized()
    var d:=clampf(segment.length(),.075,first+second-.001)
    var along:=(first*first-second*second+d*d)/(2.*d)
    var spread:=sqrt(maxf(0.,first*first-along*along))
    var bend_axis:=pole.slide(axis).normalized()
    var bend:=axis*along+bend_axis*spread
    var u:=Basis(Quaternion((b.origin-a.origin).normalized(),bend.normalized()))*a.basis
    var l:=Basis(Quaternion((c.origin-b.origin).normalized(),(axis*d-bend).normalized()))*b.basis
    rotate_joint(upper,rig.get_bone_global_pose(shoulder).basis.inverse()*u,influence)
    rotate_joint(elbow,u.inverse()*l,influence)
    rotate_joint(wrist,l.inverse()*palm,influence)


func rotate_joint(index: int, target: Basis, weight: float) -> void:
    var start:=rig.get_bone_pose_rotation(index)
    rig.set_bone_pose_rotation(index,start.slerp(target.get_rotation_quaternion(),weight).normalized())
