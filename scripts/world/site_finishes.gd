@tool
extends Node3D

# This layer is reversible. Turn it off to see the original model's planning colours.
@export var detailed_surfaces := true:
    set(value):
        detailed_surfaces=value
        if is_node_ready(): apply_surfaces()

const SURFACE = preload("res://assets/materials/campus_surface.tres")
const FINISHES = {
    "Base.001": [0, "afa99e"], "Street.001": [1, "676b6c"],
    "Lawn.001": [2, "8b9e60"], "Reserved.001": [2, "899965"],
    "Sport.001": [3, "497f55"], "Court.001": [6, "307666"],
    "Porcelain": [4, "e0caaa"], "Chalk": [4, "eae1d1"],
    "Reveal": [5, "486776"], "Boundary.001": [1, "9d9b8e"],
    "Site.001": [1, "9da987"], "Pitch.001": [0, "d3cec0"]
}

func _ready() -> void:
    apply_surfaces()


func apply_surfaces() -> void:
    var finishes := {}
    for inst: MeshInstance3D in find_children("*","MeshInstance3D",true,false):
        if not inst.mesh: continue
        for i in inst.mesh.get_surface_count():
            var mat := inst.mesh.surface_get_material(i)
            if not mat or not FINISHES.has(mat.resource_name): continue
            var key := mat.resource_name
            if not finishes.has(key):
                var shader := SURFACE.duplicate() as ShaderMaterial
                shader.set_shader_parameter("kind",FINISHES[key][0])
                shader.set_shader_parameter("tint",Color(FINISHES[key][1]))
                finishes[key]=shader
            inst.set_surface_override_material(i,finishes[key] if detailed_surfaces else null)

