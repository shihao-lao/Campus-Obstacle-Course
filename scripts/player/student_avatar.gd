extends Node3D

# The visual is the PackedScene referenced in explorer.tscn. The separate
# physics capsule has no render mesh. Fail loudly on a broken rig.
const Motion = preload("res://scripts/player/student_motion.gd")
@onready var skeleton: Skeleton3D = $Kai/Kai/Skeleton3D
var motion := Motion.new()
@onready var patches: Array[Decal]=[$GroundContact/Left,$GroundContact/Right]
@onready var shade: Decal=$GroundContact/BodyShade
var upper: Array[int]=[]
var lower: Array[int]=[]
var eyes: Array[int]=[]
var jaw: int
var clock := 0.
var blink_clock := 0.
var blink_interval := 3.27
var glance := Vector2.ZERO
var attention := 0.
var speaking := false

func _ready() -> void:
    assert(skeleton.get_bone_count()==59)
    for side in ["Left","Right"]:
        upper.append(skeleton.find_bone(side+"UpperLid"))
        lower.append(skeleton.find_bone(side+"LowerLid"))
        eyes.append(skeleton.find_bone(side+"Eye"))
    jaw=skeleton.find_bone(&"Jaw")
    motion.bind_rig(skeleton)
    for mesh: MeshInstance3D in $Kai.find_children("*","MeshInstance3D",true,false):
        # Layer 2 keeps floor-only contact shading off the shoes themselves.
        mesh.layers=2
        mesh.lod_bias=2.2
        var surface:=mesh.get_active_material(0) as StandardMaterial3D
        if surface:
            surface.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
            if mesh.name==&"FaceAndBody":
                surface.metallic_specular=.32
            if mesh.name==&"CarbonTee":
                surface.metallic_specular=.26
            if mesh.name==&"DarkCrop":
                surface.metallic_specular=.155
                surface.roughness=.76
                surface.albedo_color=Color(.78,.75,.73)
                surface.alpha_scissor_threshold=.38
            if mesh.name==&"Brows":
                surface.alpha_scissor_threshold=.35
                surface.metallic_specular=.16
            if mesh.name==&"BrownEyes":
                surface.roughness=.19
                surface.metallic_specular=.52
                surface.albedo_color=Color(.84,.86,.85)

func pose(speed: float, facing: float, dt: float, grounded: bool, vertical: float, crouching: bool, floor_distance: float) -> void:
    var delta_yaw := angle_difference(rotation.y,facing)
    var rate:=clampf(delta_yaw*(1.-exp(-dt*16.))/dt,-11.7,11.7)
    rotation.y=wrapf(rotation.y+rate*dt,-PI,PI)
    motion.turn_rate=rate
    motion.advance(speed,dt,grounded,vertical,crouching,floor_distance)
    animate_face(dt)
    ground_contact(grounded)

# A nearby passer-by is first followed with the eyes, then the head.
# Applied after the ordinary pose so the gaze never twists the whole body.
func watch_passage(offset: Vector3, dt: float) -> void:
    var look := 0.
    if offset.length_squared()<18. and absf(offset.y)<1.15:
        var local := global_basis.orthonormalized().inverse()*offset
        var angle := atan2(-local.x,-local.z)
        var range_weight := 1.-smoothstep(1.4,4.2,offset.length())
        look = clampf(angle,-.82,.82)*range_weight*(1.-smoothstep(1.55,2.12,absf(angle)))
    if absf(look)+absf(attention)<.001: return
    attention = lerpf(attention,look,1.-exp(-dt*7.))
    motion.offset_bone(motion.neck,Vector3(-.032*absf(attention),attention*.69,-.052*attention))
    glance.x += (clampf(look*.37,-.2,.2)-glance.x)*(1.-exp(-dt*21.))

func ground_contact(grounded: bool) -> void:
    # Very local diffuse occlusion under the load-bearing foot supplements
    # the sun's real-time cascaded shadows, including when inside a building.
    shade.visible=grounded
    shade.position=Vector3(motion.hip_position.x,0.,motion.hip_position.z)
    for i in 2:
        var leg=motion.feet.legs[i]
        var ankle:=skeleton.get_bone_global_pose(leg.foot)
        var sole:=ankle*Vector3(0.,-.086,-.065)
        var patch:=patches[i]
        var clearance: float=sole.y-leg.offset
        patch.visible=grounded and clearance<.174
        if not patch.visible: continue
        patch.position=Vector3(sole.x,leg.offset,sole.z)
        patch.rotation.y=atan2(ankle.basis.z.x,ankle.basis.z.z)
        patch.albedo_mix=.78*(1.-smoothstep(.006,.174,clearance))

func animate_face(dt: float) -> void:
    clock+=dt
    blink_clock+=dt
    if blink_clock>blink_interval+.18:
        blink_clock=0.
        blink_interval=3.5+sin(clock*.8)*1.18
    var t:=blink_clock-blink_interval
    var closed:=smoothstep(0.,.055,t)*(1.-smoothstep(.076,.174,t))
    # MakeHuman CC0 face-poseunits, closed upper lid and raised lower lid.
    var yaw:=clampf(motion.turn_rate*.015,-.16,.16)+sin(clock*1.4)*.024
    glance=glance.lerp(Vector2(yaw,.026+.01*sin(clock*1.9)),1.-exp(-dt*16.))
    var talking:=speaking or motion.state==&"talk"
    var open: float=(.018+.024*absf(sin(clock*11.))) if talking else 0.
    skeleton.set_bone_pose_rotation(jaw,Quaternion(Vector3.RIGHT,-open))
    for side in 2:
        skeleton.set_bone_pose_rotation(eyes[side],Quaternion.from_euler(Vector3(-glance.y,glance.x,0.)))
        skeleton.set_bone_pose_rotation(upper[side],Quaternion(Vector3.RIGHT,-.58*closed))
        skeleton.set_bone_pose_rotation(lower[side],Quaternion(Vector3.RIGHT,.284*closed))
