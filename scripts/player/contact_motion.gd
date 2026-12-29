extends RefCounted

# A short extra layer on top of the current stride, before the shoe solver.
# Keep the impulse in world coordinates while the student turns to look.
var away := Vector3.ZERO
var age := 0.
var duration := 0.
var force := 0.
var dip := 0.
var widen := 0.
var landing := false

func reset() -> void:
    age = 0.
    duration = 0.
    force = 0.
    dip = 0.
    widen = 0.

func react(direction: Vector3, amount: float, seconds: float, drop := false) -> void:
    away = direction.slide(Vector3.UP).normalized()
    force = clampf(amount,0.,1.)
    duration = seconds
    age = 0.
    landing = drop

func apply(m, dt: float) -> void:
    age += dt
    if age>=duration:
        reset()
        return
    var t := age/duration
    var load := smoothstep(0.,.19,t)*(1.-smoothstep(.19,.84,t))*force
    var catch := smoothstep(.06,.30,t)*(1.-smoothstep(.34,1.,t))*force
    var settle := smoothstep(.4,.69,t)*(1.-smoothstep(.69,1.,t))*force
    var local: Vector3 = m.rig.global_basis.orthonormalized().inverse()*away
    var side := local.x
    var pitch := -.35 if landing else .25*local.z-.09
    dip = load*(.146 if landing else .089)+settle*.018
    widen = .053*catch
    m.offset_bone(m.spine,Vector3(pitch*(load-.21*settle),side*.26*load,-side*.26*load))
    m.offset_bone(m.chest,Vector3(-.12*catch,-side*.13*catch,-side*.15*catch))
    m.offset_bone(m.neck,Vector3(.21*catch-.08*load,side*.21*catch,side*.25*catch))
    for i in 2:
        var sign_x := 1. if i else -1.
        var near := .5-.5*sign_x*side
        var arm: Array = m.limbs[i]
        var guard := near*maxf(0.,local.z) if not landing else -.36
        m.offset_bone(arm[3],Vector3((.19+.65*guard)*load-.19*settle,sign_x*.17*catch,sign_x*(.68-.47*near)*catch))
        m.offset_bone(arm[4],Vector3((.26+.54*guard)*catch,0.,0.))
