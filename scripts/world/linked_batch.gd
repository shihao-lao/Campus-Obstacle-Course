@tool
extends MultiMeshInstance3D

# The headless renderer does not serialize a GPU MultiMesh buffer. Preserve the
# original Blender poses on the node as well, so clean CLI imports work identically.
@export_storage var poses: Array[Transform3D] = []

func _enter_tree() -> void:
    if multimesh == null or poses.is_empty(): return
    for i in poses.size():
        multimesh.set_instance_transform(i, poses[i])

