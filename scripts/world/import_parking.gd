@tool
extends "res://scripts/world/import_district.gd"

# Keep the original batches. Each index points at its own detachable box on
# Architecture, including the halls' parking strips that used triangle soups.
func collide(obj: MeshInstance3D) -> void:
    var label := obj.mesh.resource_name
    if not ("自行车" in label or "单车" in label or "两轮车" in label or "电动车" in label or "踏板车" in label):
        super.collide(obj)
        return
    var bounds := obj.get_aabb()
    var pose := obj.transform.orthonormalized()
    pose.origin = obj.transform*bounds.get_center()
    box_at(pose,Vector3.ZERO,bounds.size*obj.basis.get_scale().abs()*Vector3(.91,.90,.90))
    obj.set_meta("parking_boxes",[bodies.get_child(-1).name])
    obj.add_to_group("campus_parking",true)


func batch(items: Array) -> void:
    var boxes := []
    if items.front().has_meta("parking_boxes"):
        for item in items: boxes.append(item.get_meta("parking_boxes")[0])
    super.batch(items)
    if not boxes.is_empty():
        var batch_node := root.get_child(-1)
        batch_node.set_meta("parking_boxes",boxes)
        batch_node.add_to_group("campus_parking",true)
