"""Read-only scene inventory. Run with Blender --factory-startup --disable-autoexec."""
from pathlib import Path
from collections import Counter
import json
import bpy
import numpy as np
from mathutils import Vector

OUT = Path("build/fieldwork")
OUT.mkdir(parents=True, exist_ok=True)
scene = bpy.context.scene
dg = bpy.context.evaluated_depsgraph_get()


def vec(v):
    return [round(float(x), 6) for x in v]


def label(x):
    return x.name if x else None


def flat_array(group, name, dtype, cols):
    data = np.empty(len(group) * cols, dtype=dtype)
    if data.size:
        group.foreach_get(name, data)
    return data.reshape((-1, cols))


def examine(mesh):
    mesh.calc_loop_triangles()
    xyz = flat_array(mesh.vertices, "co", "f", 3)
    tri = flat_array(mesh.loop_triangles, "vertices", "i", 3)
    a, b, c = xyz[tri].transpose((1, 0, 2))
    cross = np.cross(b-a, c-a)
    area = np.linalg.norm(cross, axis=1)
    # Outward volume is conclusive only for watertight components.
    volume = np.einsum("ij,ij->i", cross, a).sum(dtype=float) / 6
    loops = flat_array(mesh.loops, "edge_index", "i", 1).ravel()
    counts = np.bincount(loops, minlength=len(mesh.edges))
    mats = flat_array(mesh.polygons, "material_index", "i", 1)
    return dict(vertices=len(xyz), faces=len(mesh.polygons), triangles=len(tri),
                uv=[layer.name for layer in mesh.uv_layers], smooth=sum(p.use_smooth for p in mesh.polygons),
                colors=[v.name for v in mesh.color_attributes],
                mat_faces={str(k):int(v) for k,v in enumerate(np.bincount(mats.ravel())) if v},
                has_custom_normals=mesh.has_custom_normals, degenerate=int((area<1e-10).sum()),
                boundary_edges=int((counts==1).sum()), non_manifold=int((counts>2).sum()),
                down=int((cross[:,2]<-0.9*area).sum()), up=int((cross[:,2]>0.9*area).sum()),
                signed_volume=round(float(volume), 6))


def socket_value(i):
    if i.is_linked:
        return [f"{link.from_node.name}.{link.from_socket.name}" for link in i.links]
    v = getattr(i, "default_value", None)
    if type(v) in (bool, str, int, float, type(None)):
        return v
    try:
        return vec(v)
    except Exception:
        return str(v)


def node_info(n):
    rec = dict(type=n.type, name=n.name, inputs={i.name:socket_value(i) for i in n.inputs if
               i.is_linked or (i.enabled and (n.type!='BSDF_PRINCIPLED' or i.name in
               ['Base Color','Metallic','Roughness','Transmission Weight','Alpha',
               'Emission Strength','Emission Color','IOR','Specular IOR Level']))})
    for attr in ['operation','blend_type','vector_type','projection','extension','space','uv_map']:
        if hasattr(n, attr):
            rec[attr] = getattr(n,attr)
    if hasattr(n,'image'):
        rec['image'] = label(n.image)
    if hasattr(n, "color_ramp"):
        rec['ramp'] = [[e.position, vec(e.color)] for e in n.color_ramp.elements]
    return rec


meshes, objs, cams = {}, [], []
for o in scene.objects:
    ev = o.evaluated_get(dg)
    world = ev.matrix_world
    rec = dict(name=o.name, type=o.type, data=label(o.data), parent=label(o.parent),
               groups=[c.name for c in o.users_collection], render=not o.hide_render, visible=o.visible_get(),
               origin=vec(world.translation), transform=[vec(v) for v in world],
               determinant=round(world.determinant(), 6),
               mods=[m.type for m in o.modifiers], materials=[label(m.material) for m in o.material_slots])
    if o.type in ['MESH', 'CURVE','FONT','SURFACE']:
        corners = np.array([world @ Vector(c) for c in ev.bound_box])
        rec.update(lo=vec(corners.min(0)), hi=vec(corners.max(0)))
        mesh_key = o.data.name if o.type=='MESH' and not o.modifiers else 'eval:'+o.name
        if mesh_key not in meshes:
            mesh = ev.to_mesh()
            meshes[mesh_key] = examine(mesh)
            ev.to_mesh_clear()
        rec['mesh'] = mesh_key
    if o.type == 'CAMERA':
        rec.update(lens=o.data.lens, sensor=o.data.sensor_width, mode=o.data.type, scale=o.data.ortho_scale,
                   shift=[o.data.shift_x,o.data.shift_y], sensor_fit=o.data.sensor_fit, clip=o.data.clip_end)
        cams.append(rec)
    if o.type == 'LIGHT':
        rec.update(kind=o.data.type, energy=o.data.energy, color=vec(o.data.color))
    objs.append(rec)

mats = {m.name:dict(color=vec(m.diffuse_color), rough=m.roughness, metal=m.metallic,
         cull=m.use_backface_culling, users=m.users,
         nodes=[] if not m.node_tree else [node_info(n) for n in m.node_tree.nodes])
         for m in bpy.data.materials}
images = {i.name:dict(file=bpy.path.basename(i.filepath), packed=bool(i.packed_file), users=i.users,
          size=list(i.size), channels=i.channels, source=i.source, space=i.colorspace_settings.name,
          accessible=bool(i.packed_file or Path(bpy.path.abspath(i.filepath)).is_file())) for i in bpy.data.images}
groups = {c.name:[len(c.objects),c.hide_viewport,c.hide_render] for c in bpy.data.collections}
visible = [x for x in objs if 'mesh' in x and x['visible'] and x['render']]
summary = dict(file_version=bpy.data.version, blender=bpy.app.version_string, units=scene.unit_settings.system,
        scale=scene.unit_settings.scale_length, types=Counter(x['type'] for x in objs),
        active_camera=label(scene.camera), resolution=[scene.render.resolution_x,scene.render.resolution_y],
        engine=scene.render.engine, color=[scene.view_settings.view_transform,scene.view_settings.look,
        scene.view_settings.exposure], world=label(scene.world), groups=len(groups), images=len(images),
        packed=sum(i['packed'] for i in images.values()), materials=len(mats), meshes=len(meshes),
        actions=len(bpy.data.actions), armatures=len(bpy.data.armatures), libraries=len(bpy.data.libraries),
        parents=sum(bool(x['parent']) for x in objs), visible_meshes=len(visible),
        nodes=Counter(n['type'] for m in mats.values() for n in m['nodes']),
        mirrors=sum(x['determinant']<0 for x in visible), modifiers=Counter(m for x in visible for m in x['mods']),
        bounds=[vec(np.min([r['lo'] for r in visible],axis=0)),vec(np.max([r['hi'] for r in visible],axis=0))],
        totals={k:sum(meshes[x['mesh']][k] for x in visible) for k in ['vertices','faces','triangles','degenerate']},
        unique={k:sum(x[k] for x in meshes.values()) for k in ['vertices','faces','triangles','degenerate']})
world_nodes = [node_info(n) for n in scene.world.node_tree.nodes] if scene.world and scene.world.node_tree else []
full = dict(summary=summary, groups=groups, meshes=meshes, objects=objs, cameras=cams, materials=mats,
            images=images, world_nodes=world_nodes)
(OUT/"inventory.json").write_text(json.dumps(full, ensure_ascii=False, indent=1), encoding='utf8')
print("HUBU",json.dumps(summary,ensure_ascii=False, indent=2))
print("Missing files", [k for k, i in images.items() if not i['accessible']])
print("Collections", groups)
print("Export parameters", list(bpy.ops.export_scene.gltf.get_rna_type().properties.keys()))

