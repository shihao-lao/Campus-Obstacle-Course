"""Build district GLBs, keeping linked mesh data and Blender's evaluated corner normals.

Usage from project root, after inspect_scene.py:
blender -b --factory-startup --disable-autoexec <copy.blend> --python-exit-code 1 -P tools/hubu/export_scene.py
The original .blend is never saved. All surface textures are external to allow shared imports.
"""
from collections import defaultdict
from pathlib import Path
import json
import hashlib
import math
import re
import struct
import sys
import zlib
import bpy
import numpy as np

OUT = Path("assets/models/hubu")
MAPS = Path("assets/textures/hubu/surfaces")
WORK = Path("build/fieldwork")
for folder in (OUT, MAPS, WORK/"geometry"):
    folder.mkdir(exist_ok=True, parents=True)
inventory = json.loads((WORK/"inventory.json").read_text(encoding="utf8"))
deps = bpy.context.evaluated_depsgraph_get()
# Blender Z up -> glTF and Godot Y up, preserving the handedness and metre.
TO_Y = np.array([[1.,0.,0.,0.], [0.,0.,1.,0.], [0.,-1.,0.,0.], [0.,0.,0.,1.]])
material_cache = {}
textures = {}
notes = {}


def encode_png(pixels):
    """Lossless RGB(A). Blender image storage starts on the bottom scanline."""
    h,w,n = pixels.shape
    def chunk(kind, body):
        return struct.pack(">I",len(body)) + kind + body + struct.pack(">I",zlib.crc32(kind+body))
    body = b"".join(b"\x00" + row.tobytes() for row in pixels[::-1])
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">2I5B",w,h,8,6 if n==4 else 2,0,0,0)) +
            chunk(b"IDAT", zlib.compress(body, 6)) + chunk(b"IEND", b""))


def texture(data, kind, label):
    key = (kind,hashlib.sha256(data).hexdigest())
    if key not in textures:
        stem = re.sub('[^a-zA-Z0-9_]+','_',label.split('.png')[0]).strip('_').lower()
        dest = MAPS / f"{stem}_{kind}_{key[1][:8]}.png"
        if not dest.exists() or dest.read_bytes() != data:
            dest.write_bytes(data)
        textures[key] = '../../textures/hubu/surfaces/' + dest.name
    return textures[key]


def linear_image(image):
    w,h = image.size
    pix = np.empty(w*h*4, dtype='f')
    image.pixels.foreach_get(pix)
    return pix.reshape((h,w,4))


def bytes_rgb(rgb, srgb=False):
    rgb = rgb.clip(0.,1.)
    if srgb:
        rgb = np.where(rgb < 0.0031308, 12.92*rgb, 1.055*rgb**(1/2.4)-0.055)
    return (rgb*255+.5).astype('u1')


def original(image, kind):
    data = image.packed_file.data
    if not data.startswith(b"\x89PNG\r\n"):
        pix = linear_image(image)
        color = bytes_rgb(pix[:,:,:3],kind=='base')
        if pix[:,:,3].min()<1:
            color = np.dstack((color,bytes_rgb(pix[:,:,3])))
        data=encode_png(color)
    return texture(data,kind,image.name)


def bake_surface(material):
    """Bake v013's linear mix and brightness ramps, deriving tangent normals from the height signal."""
    if material.name in material_cache:
        return material_cache[material.name]
    nodes = {node.type:node for node in material.node_tree.nodes}
    shader = nodes['BSDF_PRINCIPLED']
    def socket(key):
        return shader.inputs[key].default_value
    rough, metal, alpha = (socket(k) for k in ('Roughness','Metallic','Alpha'))
    base = list(socket('Base Color'))[:3]
    files = {}
    if 'MIX_SHADER' in nodes:
        alpha = 1.-nodes['MIX_SHADER'].inputs[0].default_value
    if 'TEX_IMAGE' in nodes:
        imgs = [n.image for n in material.node_tree.nodes if n.type=='TEX_IMAGE']
        image = imgs[0]
        base = [1.,1.,1.]
        if 'NORMAL_MAP' in nodes:
            files.update(base=original(image,'base'),orm=original(imgs[1],'orm'),normal=original(imgs[2],'normal'))
            rough=metal=1.
            if 'MIX_RGB' in nodes:
                mix=nodes['MIX_RGB']
                f=mix.inputs[0].default_value
                base = [1.-f+f*x for x in mix.inputs[2].default_value[:3]]
        elif 'BUMP' in nodes:
            rgb=linear_image(image)[:,:,:3]
            lum=rgb@np.array([.2126,.7152,.0722],dtype='f')
            if 'MIX_RGB' in nodes:
                mix=nodes['MIX_RGB']
                assert mix.blend_type=='MIX'
                f=mix.inputs[0].default_value
                color=np.array(mix.inputs[1].default_value[:3],dtype='f')*(1.-f)+rgb*f
                files['base']=texture(encode_png(bytes_rgb(color,True)),'base',image.name)
            else:
                files['base']=original(image,'base')
            if 'MAP_RANGE' in nodes:
                remap=nodes['MAP_RANGE'].inputs
                r=remap[3].default_value+lum*(remap[4].default_value-remap[3].default_value)
                orm=np.stack([np.ones_like(r),r,np.full_like(r,metal)],axis=-1)
                files['orm']=texture(encode_png(bytes_rgb(orm)),'orm',image.name)
                rough=metal=1.
            bump=nodes['BUMP']
            strength=bump.inputs['Strength'].default_value*bump.inputs['Distance'].default_value
            # Periodic samples avoid a line at tiled UV seams. Width is the approximate metre span of a tile.
            span=2.0 if material.name.startswith(('F |','B |')) else 3.2
            if material.name=='G | brick': span=1.5
            gx=(np.roll(lum,1,1)-np.roll(lum,-1,1))*strength*lum.shape[1]/(2.*span)
            gy=(np.roll(lum,1,0)-np.roll(lum,-1,0))*strength*lum.shape[0]/(2.*span)
            ns=np.stack([gx,gy,np.ones_like(gx)],axis=-1)
            ns/=np.linalg.norm(ns,axis=-1,keepdims=True)
            files['normal']=texture(encode_png(bytes_rgb(ns*.5+.5)),'normal',image.name)
        else:
            files['base']=original(image,'base')
    meta = dict(base=base,alpha=alpha,metal=metal,rough=rough,files=files,
                emission=list(socket('Emission Color'))[:3],energy=socket('Emission Strength'),
                linked=shader.inputs['Emission Color'].is_linked, leaf=material.name.endswith(' leaf'),
                transmission=socket('Transmission Weight'))
    material_cache[material.name]=meta
    return meta


def attr(group,name,n,kind='f'):
    a=np.empty(len(group)*n,dtype=kind)
    group.foreach_get(name,a)
    return a.reshape(-1,n)


def sector(x):
    code=x['groups'][0][:3]
    return {'01 ':'grounds','02 ':'buildings','03 ':'buildings','04 ':'buildings',
            'G05':'canopy','G04':'lane','G06':'lane'}.get(code,
            {'B':'apartments','C':'courts','D':'retail','E':'retail','F':'library','G':'fenghua'}.get(code[0]))


class District:
    def __init__(self,key):
        self.key=key
        self.raw=bytearray()
        self.doc=dict(asset=dict(version='2.0',generator='HUBU v013 · static district export'),
                      scenes=[dict(name=key,nodes=[])],scene=0,buffers=[],bufferViews=[],accessors=[],
                      materials=[],images=[],textures=[],nodes=[],meshes=[])
        self.meshes={}
        self.materials={}
        self.maps={}
        self.groups={}
        self.total=0

    def buffer(self, rows, positions=False, indices=False):
        kind='SCALAR' if indices else 'VEC'+str(rows.shape[1])
        buff=rows.astype('<u4' if indices else '<f4',copy=False).tobytes()
        view=dict(buffer=0,byteOffset=len(self.raw),byteLength=len(buff),target=34963 if indices else 34962)
        slot=dict(bufferView=len(self.doc['bufferViews']),componentType=5125 if indices else 5126,
                  count=len(rows),type=kind)
        if positions:
            slot.update(min=rows.min(axis=0).tolist(),max=rows.max(axis=0).tolist())
        self.raw.extend(buff)
        self.doc['bufferViews'].append(view)
        self.doc['accessors'].append(slot)
        return len(self.doc['accessors'])-1

    def channel(self,path):
        if path not in self.maps:
            i=len(self.maps)
            self.maps[path]=i
            self.doc['images'].append(dict(uri=path))
            self.doc['textures'].append(dict(source=i))
        return dict(index=self.maps[path])

    def surface(self,mat):
        if mat.name in self.materials:
            return self.materials[mat.name]
        m=bake_surface(mat)
        pbr=dict(baseColorFactor=m['base']+[m['alpha']],metallicFactor=m['metal'],roughnessFactor=m['rough'])
        rec=dict(name=mat.name,doubleSided=not mat.use_backface_culling,pbrMetallicRoughness=pbr)
        files=m['files']
        if 'base' in files:
            pbr['baseColorTexture']=self.channel(files['base'])
        if 'normal' in files:
            rec['normalTexture']=self.channel(files['normal'])
        if 'orm' in files:
            pbr['metallicRoughnessTexture']=self.channel(files['orm'])
            rec['occlusionTexture']=self.channel(files['orm'])
        if m['leaf']:
            rec.update(alphaMode='MASK',alphaCutoff=.38)
        elif m['alpha']<.9999:
            rec['alphaMode']='BLEND'
        if m['energy']>0.:
            emission=m['base'] if m['linked'] else m['emission']
            rec['emissiveFactor']=[min(x*m['energy'],1.) for x in emission]
            if m['linked']:
                rec['emissiveTexture']=self.channel(files['base'])
            if m['energy']>1.:
                rec['emissiveFactor']=emission
                rec['extensions']={'KHR_materials_emissive_strength':dict(emissiveStrength=m['energy'])}
                self.doc['extensionsUsed']=['KHR_materials_emissive_strength']
        i=len(self.materials)
        self.materials[mat.name]=i
        self.doc['materials'].append(rec)
        return i

    def geometry(self,x,ob):
        key=(x['mesh'],tuple(x['materials']))
        if key in self.meshes:
            return self.meshes[key]
        ev=ob.evaluated_get(deps)
        mesh=ev.to_mesh()
        mesh.calc_loop_triangles()
        matidx=attr(mesh.loop_triangles,'material_index',1,'i').ravel()
        loops=attr(mesh.loop_triangles,'loops',3,'i')
        vid=attr(mesh.loops,'vertex_index',1,'i').ravel()
        verts=attr(mesh.vertices,'co',3)
        normals=attr(mesh.corner_normals,'vector',3)
        assert len(normals)==len(vid),x['mesh']
        # Mirror only the winding of closed inward roofing shells, never the building coordinates.
        topo=inventory['meshes'][x['mesh']]
        if not topo['boundary_edges'] and topo['signed_volume']<0:
            loops=loops[:,::-1]
            normals=-normals
        uv={layer.name:attr(layer.uv,'vector',2) for layer in mesh.uv_layers}
        color=None
        if 'Color' in mesh.color_attributes:
            ca=mesh.color_attributes['Color']
            color=attr(ca.data,'color',4)
            if ca.domain=='POINT': color=color[vid]
        main_uv=next((u.name for u in mesh.uv_layers if u.active_render),None)
        if not main_uv and uv: main_uv=next(iter(uv))
        record=dict(name=x['mesh'].replace('/','·'),primitives=[])
        if topo['degenerate']:
            a,b,c=verts[vid[loops]].transpose((1,0,2))
            keep=np.linalg.norm(np.cross(b-a,c-a),axis=1)>=1e-10
            loops,matidx=loops[keep],matidx[keep]
        if self.key in ('grounds','buildings','library','lane','courts','fenghua','apartments','retail'):
            np.savez(WORK/'geometry'/f"{x['idx']}.npz",verts=verts,tris=vid[loops],materials=matidx)
        for mi in sorted(set(matidx.tolist())):
            material=ev.material_slots[mi].material
            subset=loops[matidx==mi].ravel()
            # Key by source vertex AND discontinuous corner attributes. Seams and hard edges stay intact.
            cols=[vid[subset,None].view('f'),normals[subset]]
            tex='UVMap.001' if material.name.endswith('Bark collars') else main_uv
            if tex:
                cols.append(uv[tex][subset])
            use_color=color is not None and material.name.startswith('G13')
            if use_color:
                cols.append(color[subset])
            keys=np.ascontiguousarray(np.concatenate(cols,axis=1))
            _,unique,indices=np.unique(keys.view('V'+str(keys.strides[0])).ravel(),return_inverse=True,return_index=True)
            corners=subset[unique]
            pos=verts[vid[corners]]@TO_Y[:3,:3].T
            norm=normals[corners]@TO_Y[:3,:3].T
            norm[np.linalg.norm(norm,axis=1)<.1]=(0,1,0)
            attributes={'POSITION':self.buffer(pos,positions=True),'NORMAL':self.buffer(norm)}
            if tex:
                maps=uv[tex][corners].copy()
                maps[:,1]=1.-maps[:,1]
                attributes['TEXCOORD_0']=self.buffer(maps)
            if use_color:
                attributes['COLOR_0']=self.buffer(color[corners].clip(0.,1.))
            record['primitives'].append(dict(attributes=attributes,indices=self.buffer(indices,indices=True),
                                             material=self.surface(material)))
        result=(len(self.doc['meshes']),len(loops),x['idx'])
        self.meshes[key]=result
        self.doc['meshes'].append(record)
        ev.to_mesh_clear()
        return result

    def add(self,x):
        obj=bpy.data.objects[x['name']]
        mi,count,idx=self.geometry(x,obj)
        self.total+=count
        group=x['groups'][0]
        if group not in self.groups:
            self.groups[group]=len(self.doc['nodes'])
            self.doc['scenes'][0]['nodes'].append(self.groups[group])
            self.doc['nodes'].append(dict(name=group,children=[]))
        transform=TO_Y@np.array(obj.matrix_world)@TO_Y.T
        name=x['name'].replace('/','·').replace(':','_')
        node=dict(name=f"v{x['idx']:04d} {name}",mesh=mi,matrix=transform.T.ravel().tolist())
        self.doc['nodes'][self.groups[group]]['children'].append(len(self.doc['nodes']))
        self.doc['nodes'].append(node)
        notes[x['name']]=dict(sector=self.key,index=x['idx'],source=idx,triangles=count)

    def save(self):
        if not self.doc['images']:
            del self.doc['images'],self.doc['textures']
        self.doc['buffers']=[dict(byteLength=len(self.raw))]
        meta=json.dumps(self.doc,separators=(',',':'),ensure_ascii=False,allow_nan=False).encode()
        meta+=b' '*(-len(meta)%4)
        assert len(self.raw)%4==0
        dest=OUT/(self.key+'.glb')
        with dest.open('wb') as out:
            out.write(struct.pack('<4s3I4s',b'glTF',2,28+len(meta)+len(self.raw),len(meta),b'JSON'))
            out.write(meta)
            out.write(struct.pack('<I4s',len(self.raw),b'BIN\0'))
            out.write(self.raw)
        print(f'{self.key:16} {len(self.meshes):4} meshes, {self.total:8} triangles, {dest.stat().st_size/1e6:.2f} MB',flush=True)


sectors=defaultdict(list)
for i,ob in enumerate(inventory['objects']):
    if not ob['visible'] or not ob['render'] or ob['type']!='MESH':
        continue
    ob['idx']=i
    sectors[sector(ob)].append(ob)
for name,objects in sectors.items():
    if '--' in sys.argv and name not in sys.argv[sys.argv.index('--')+1:]:
        continue
    district=District(name)
    for ob in objects:
        district.add(ob)
    district.save()
if '--' not in sys.argv:
    (WORK/'export.json').write_text(json.dumps(dict(objects=notes,materials=material_cache),ensure_ascii=False,indent=1),encoding='utf8')
print('Shared images:',len(textures),'Materials:',len(material_cache),'Objects:',len(notes))

