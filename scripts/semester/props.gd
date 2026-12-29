extends RefCounted

# Small interaction props in campus metres. Their labels use the existing HUD.
static func piece(root: Node3D, size: Vector3, at: Vector3, color: String) -> void:
    var box := BoxMesh.new()
    box.size = size
    var mesh := MeshInstance3D.new()
    mesh.mesh = box
    mesh.position = at
    var paint := StandardMaterial3D.new()
    paint.albedo_color = Color(color)
    mesh.material_override = paint
    root.add_child(mesh)

static func create(id: String) -> Node3D:
    var root := Node3D.new()
    match id:
        "board":
            for x in [-.56,.56]:
                piece(root,Vector3(.06,1.87,.07),Vector3(x,.935,0.),"385451")
            piece(root,Vector3(1.46,.98,.09),Vector3(0.,1.35,0.),"16564d")
            piece(root,Vector3(1.58,.05,.26),Vector3(0.,1.86,0.),"163a37")
            for i in 3:
                var x := (i-1)*.42
                piece(root,Vector3(.34,.61,.018),Vector3(x,1.34,-.052),"efe9d6")
                piece(root,Vector3(.26,.052,.01),Vector3(x,1.55,-.067),"d36b36")
                for line in 5:
                    piece(root,Vector3(.23,.012,.01),Vector3(x,1.44-.072*line,-.067),"3c6963")
        "keyring":
            piece(root,Vector3(.16,.024,.13),Vector3(0.,.026,0.),"ec9937")
            for x in [-.047,.04]:
                piece(root,Vector3(.032,.026,.18),Vector3(x,.023,.13),"fcde93")
                piece(root,Vector3(.067,.026,.046),Vector3(x,.023,.19),"fcde93")
        "wallet":
            piece(root,Vector3(.26,.052,.19),Vector3(0.,.034,0.),"285989")
            piece(root,Vector3(.13,.02,.09),Vector3(.04,.065,.01),"ece6d4")
    return root
