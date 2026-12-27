"""Build the original clothed Kai campus GLB with MakeHuman CC0 system data.
Run from the Godot root with the two data archives as arguments. No plug-ins executed.
"""
from pathlib import Path
import io, zipfile, json, sys, struct, re
from collections import defaultdict
import numpy as np

SUIT, SNEAKERS, HAIR = 'male_casualsuit06', 'shoes05', 'short01'
BROW = 'eyebrow012'
SOURCE = zipfile.ZipFile(sys.argv[1])
ITEMS = zipfile.ZipFile(sys.argv[2])
# A commit-pinned source ZIP and a branch ZIP differ in their top-level directory.
base_files = [n for n in SOURCE.namelist() if n.endswith('/makehuman/data/3dobjs/base.obj')]
if len(base_files) != 1:
    raise ValueError('Expected one MakeHuman hm08 base.obj in the source archive')
ROOT = base_files[0][:-len('3dobjs/base.obj')]
def source(name):
    return SOURCE.read(ROOT+name)
def asset(name):
    matches=[n for n in ITEMS.namelist() if n.endswith('/'+name)]
    if len(matches)!=1: raise ValueError((name,matches))
    return ITEMS.read(matches[0])

maps=Path('build/urban/maps')
if '--prepare' in sys.argv:
    maps.mkdir(exist_ok=True,parents=True)
    for datafile in ['young_lightskinned_male_diffuse3.png', SUIT+'_ao.png']:
        (maps/datafile).write_bytes(asset(datafile))
    sys.exit(0)

def obj(data,group=None):
    points,tex,faces=[],[],[]
    g=None
    for l in data.decode('utf8',errors='ignore').splitlines():
        if l.startswith('v '): points.append(list(map(float,l.split()[1:4])))
        elif l.startswith('vt '): tex.append(list(map(float,l.split()[1:3])))
        elif l.startswith('g '): g=l.split()[1]
        elif l.startswith('f ') and (group is None or g==group):
            faces.append([(int(i.split('/')[0])-1,int(i.split('/')[1])-1) for i in l.split()[1:]])
    return np.array(points),np.array(tex),faces

body, uv, body_faces = obj(source('3dobjs/base.obj'),'body')
# Mix adult body, muscle, head and chin targets on the authored human topology.
for key, amount in {
    'macrodetails/asian-male-young':.83, 'macrodetails/caucasian-male-young':.17,
    'macrodetails/universal-male-young-maxmuscle-averageweight':.54,
    'macrodetails/universal-male-young-maxmuscle-maxweight':.09,
    'macrodetails/universal-male-young-averagemuscle-maxweight':.045,
    'macrodetails/proportions/male-young-averagemuscle-averageweight-idealproportions':.18,
    'eyebrows/eyebrows-trans-up':.17,'head/head-rectangular':.16, 'chin/chin-width-incr':.18,
    'chin/chin-prominent-incr':.095,'chin/chin-bones-incr':.16,
    'forehead/forehead-temple-incr':.045, 'head/head-age-incr':.25,
    'cheek/l-cheek-bones-incr':.11, 'cheek/r-cheek-bones-incr':.11,
    'cheek/l-cheek-volume-decr':.09,'cheek/r-cheek-volume-decr':.09,
    'nose/nose-scale-depth-incr':.085, 'mouth/mouth-angles-up':.14,
    'head/head-trans-backward':.09,
    'measure/measure-shoulder-dist-incr':.09,
}.items():
    d=np.loadtxt(io.BytesIO(source('targets/'+key+'.target')))
    if d.size: body[d[:,0].astype(int)] += amount*d[:,1:]

rig=json.loads(source('rigs/default.mhskel'))
weights=json.loads(source('rigs/default_weights.mhw'))['weights']
def joint(k,end='head'):
    return body[rig['joints'][rig['bones'][k][end]]].mean(axis=0)


# Merge twist and face helpers into a general-purpose articulated human rig.
from scipy.spatial.transform import Rotation
from scipy.sparse import coo_matrix, csr_matrix
from scipy.sparse.csgraph import connected_components

parents, original, aliases = {}, {}, {}
def bone(name, parent, pivot, *members):
    parents[name] = parent
    original[name] = joint(pivot) if isinstance(pivot,str) else pivot
    for member in members: aliases[member]=name
    if isinstance(pivot,str): aliases[pivot]=name

bone('Hips', None, (joint('upperleg01.L')+joint('upperleg01.R'))*.5,
     'root','pelvis.L','pelvis.R','spine05')
bone('Spine','Hips','spine04')
bone('Spine1','Spine','spine02','spine03')
bone('Chest','Spine1','spine01','breast.L','breast.R')
bone('Neck','Chest','neck01','neck02','neck03')
bone('Head','Neck','head')
bone('Jaw','Head','jaw')
for side, suffix in [('Left','.L'),('Right','.R')]:
    def limb(key, parent, *keys):
        bone(side+key, parent if parent in ('Hips','Chest','Head') else side+parent,
             *(k+suffix for k in keys))
    limb('Eye','Head','eye')
    limb('UpperLid','Head','orbicularis03')
    limb('LowerLid','Head','orbicularis04')
    limb('Shoulder','Chest','clavicle','shoulder01')
    limb('UpperArm','Shoulder','upperarm01','upperarm02')
    limb('LowerArm','UpperArm','lowerarm01','lowerarm02')
    limb('Hand','LowerArm','wrist',*['metacarpal'+str(i) for i in range(1,5)])
    for i, finger in enumerate(['Thumb','Index','Middle','Ring','Little'],1):
        for j in range(1,4):
            limb(finger+str(j), 'Hand' if j==1 else finger+str(j-1),f'finger{i}-{j}')
    limb('UpperLeg','Hips','upperleg01','upperleg02')
    limb('LowerLeg','UpperLeg','lowerleg01','lowerleg02')
    limb('Foot','LowerLeg','foot')
    limb('Toes','Foot','toe2-1')
    for key in weights:
        if key.startswith('toe') and key.endswith(suffix): aliases[key] = side+'Toes'
names=list(parents)
def normalise(matrix):
    matrix=matrix.clip(0,1)
    sums=matrix.sum(axis=1,keepdims=True)
    matrix[sums[:,0]<1e-9,0]=1
    return matrix/matrix.sum(axis=1,keepdims=True)
def weights_for(size,table):
    out=np.zeros((size,len(names)))
    for src, values in table.items():
        i=names.index(aliases.get(src,'Head'))
        for v,w in values: out[int(v),i]+=float(w)
    return normalise(out)
base_weights=weights_for(len(body),weights)

# Fit each garment and accessory to the morphed source cage. Delete masks
# prevent skin projecting through the fabric, including while crouching.
hidden=set()
def fit(key):
    template,tex,faces=obj(asset(key+'.obj'))
    desc,_,deletes=asset(key+'.mhclo').decode().partition('delete_verts')
    for a,b in re.findall(r'(\d+)(?:\s*-\s*(\d+))?',deletes):
        hidden.update(range(int(a),int(b or a)+1))
    scale=np.ones(3)
    for ax,a,b,d in re.findall(r'([xyz])_scale\s+(\d+)\s+(\d+)\s+([\d.]+)',desc):
        i='xyz'.index(ax)
        scale[i]=abs(body[int(a),i]-body[int(b),i])/float(d)
    mapping=[]
    for line in desc.split('verts 0')[-1].splitlines():
        points=line.split()
        if not points or not points[0].isdigit(): continue
        if len(points)==1: points=points*3+[1,0,0,0,0,0]
        assert len(points)==9
        mapping.append(list(map(float,points)))
    assert len(mapping)==len(template)
    data=np.array(mapping)
    ids=data[:,:3].astype(int)
    blend=data[:,3:6,None]
    result=(body[ids]*blend).sum(axis=1)+data[:,6:]*scale
    w=normalise((base_weights[ids]*blend).sum(axis=1))
    if key==SNEAKERS:
        w=weights_for(len(result),json.loads(asset(key+'.mhw'))['weights'])
    if key in (HAIR,BROW,'high-poly'):
        w.fill(0)
        if key=='high-poly':
            w[result[:,0]>0,names.index('LeftEye')]=1
            w[result[:,0]<=0,names.index('RightEye')]=1
        else: w[:,names.index('Head')]=1
    if key==BROW:
        result[:,2]+=.014
    if key==HAIR:
        # Slightly lower the front hairline without lowering the sideburns.
        crown = np.clip((result[:,1]-7.30)/.98,0.,1.)
        fringe=np.clip(result[:,2]/1.18,0.,1.)
        result[:,0]*=1.+.033*crown
        result[:,1]+=.079*crown-fringe*(.102+.072*result[:,0])
        result[:,2]+=.076*crown+.06*fringe
    return result,tex,faces,w

def islands(vertices,faces):
    edges=np.array([(a[0],b[0]) for f in faces for a,b in zip(f,f[1:]+f[:1])])
    adj=coo_matrix((np.ones(len(edges)),edges.T),shape=(len(vertices),)*2)
    count,labels=connected_components(adj,directed=False)
    return count,labels

items={n:fit(n) for n in (SUIT,SNEAKERS,HAIR,BROW,'high-poly','eyelashes01')}
items['body']=body,uv,[f for f in body_faces if not all(i in hidden for i,u in f)],base_weights


# Rebind the A-pose to a neutral upright stance. All local rotation axes are
# the game axes. The rest matrices retain actual shoulder/knee/hip spacing.
def unit(x): return np.array(x)/max(np.linalg.norm(x),1e-12)
def align(a,b):
    a,b=unit(a),unit(b)
    v=np.cross(a,b)
    return Rotation.from_rotvec(unit(v)*np.arctan2(np.linalg.norm(v),a.dot(b))).as_matrix()

neutral, pose = {}, {}
for key,parent in parents.items():
    if parent is None:
        neutral[key],pose[key]=original[key],np.eye(3)
        continue
    neutral[key]=neutral[parent]+pose[parent]@(original[key]-original[parent])
    pose[key]=pose[parent]
    for name,sign in [('Left',1),('Right',-1)]:
        dest={'UpperArm':('LowerArm',[sign*.093,-1,-.02]),
              'LowerArm':('Hand',[sign*.013,-1,.035]),
              'UpperLeg':('LowerLeg',[0,-1,0]),
              'LowerLeg':('Foot',[0,-1,0])}
        if not key.startswith(name): continue
        kind=key[len(name):]
        if kind in dest:
            child,target=dest[kind]
            pose[key]=align(pose[parent]@(original[name+child]-original[key]),target)@pose[parent]
        elif kind=='Foot': pose[key]=np.eye(3)
        elif kind=='Hand':
            axis=original[name+'Middle1']-original[key]
            pose[key]=align(pose[parent]@axis,[-sign*.065,-1,.05])@pose[parent]
            # Knuckles in a relaxed hand, thumb forward and little finger back.
            across=pose[key]@(original[name+'Index1']-original[name+'Little1'])
            angle=np.arctan2(across[0],across[2])
            pose[key]=Rotation.from_rotvec([0,-angle-sign*.16,0]).as_matrix()@pose[key]

def skin(points,w):
    result=np.zeros_like(points)
    for i,key in enumerate(names):
        mask=w[:,i]>1e-8
        if np.any(mask):
            moved=(points[mask]-original[key])@pose[key].T+neutral[key]
            result[mask]+=moved*w[mask,i,None]
    return result
for key,(v,t,f,w) in items.items(): items[key]=skin(v,w),t,f,w
feet=items[SNEAKERS][0]
bottom=feet[:,1].min()
height=items[HAIR][0][:,1].max()-bottom
origin=np.array([0,bottom,neutral['Hips'][2]])
axes=np.array([-1,1,-1])*1.823/height
def world(x): return (x-origin)*axes
# Trim the inner shoulder loops above the cuffs. Leave a deep overlap inside
# each sleeve for abduction, cross-body reach and running.
verts,tex,faces,ww=items['body']
centers=world(verts[np.array(faces)[:,:,0]].mean(axis=1))
cover=(np.abs(centers[:,0])>.134)&(centers[:,1]>1.327)&(centers[:,1]<1.426)
items['body']=verts,tex,[face for face,c in zip(faces,cover) if not c],ww
rest={k:world(j) for k,j in neutral.items()}


# One subdivision of authored skin and clothes, with face-varying UVs and
# the same interpolation for skin weights. Never merge across UV seams.
def subdivide(v,t,f,w):
    faces=np.array(f)
    n,m=len(v),len(t)
    verts,uvs=faces[:,:,0],faces[:,:,1]
    def incidence(rows,cols,size):
        return coo_matrix((np.ones(len(rows)),(rows,cols)),shape=size).tocsr()
    def average(a):
        return a.multiply(1./np.maximum(1,a.sum(axis=1).A)).tocsr()
    def pairs(loops):
        edge=np.stack([loops,np.roll(loops,-1,axis=1)],axis=-1).reshape(-1,2)
        flat,inverse=np.unique(np.sort(edge,axis=1),axis=0,return_inverse=True)
        return flat,inverse.reshape(-1,4)
    edges,inv=pairs(verts)
    e2,inv2=pairs(uvs)
    face_ix=np.repeat(np.arange(len(f)),4)
    face_v=incidence(face_ix,verts.ravel(),(len(f),n))
    edge_f=incidence(inv.ravel(),face_ix,(len(edges),len(f)))
    edge_v=incidence(np.repeat(np.arange(len(edges)),2),edges.ravel(),(len(edges),n))
    rims=edge_f.sum(axis=1).A.ravel()==1
    border=edge_v[rims].T.tocsr()
    bmask=border.sum(axis=1).A.ravel()>0
    count=np.maximum(edge_v.sum(axis=0).A.T,1)
    def smooth(x):
        center=average(face_v)@x
        mid=average(edge_v)@x
        edge=.5*(mid+average(edge_f)@center)
        edge[rims]=mid[rims]
        old=(average(face_v.T)@center+2*(average(edge_v.T)@mid)+(count-3)*x)/count
        old[bmask]=.5*(x+average(border)@mid[rims])[bmask]
        return np.vstack([old,center,edge])
    def quads(src,lookup,num):
        centers=np.repeat((num+np.arange(len(f)))[:,None],4,axis=1)
        after=num+len(f)+lookup
        return np.stack([src,after,centers,np.roll(after,1,axis=1)],axis=-1).reshape(-1,4)
    out=np.stack([quads(verts,inv,n),quads(uvs,inv2,m)],axis=-1)
    tex=np.vstack([t,t[uvs].mean(axis=1),t[e2].mean(axis=1)])
    return smooth(v),tex,out,normalise(smooth(w))

class BinaryModel:
    def __init__(self):
        self.bin=bytearray()
        self.data={
            'asset':{'version':'2.0','generator':'HUBU / Kai character build',
                     'copyright':'Original campus character. MakeHuman CC0 base, morphs and system assets.'},
            'scene':0,'scenes':[{'nodes':[0]}],
            'nodes':[{'name':'Kai','children':[1]}],
            'meshes':[],'materials':[],'textures':[],'images':[],
            'accessors':[],'bufferViews':[]}
        self.tex={}
        self.total=0
    def add(self,kind,item):
        arr=self.data[kind]
        arr.append(item)
        return len(arr)-1
    def view(self,raw):
        while len(self.bin)%4:self.bin.append(0)
        idx=self.add('bufferViews',{'buffer':0,'byteOffset':len(self.bin),'byteLength':len(raw)})
        self.bin.extend(raw)
        return idx
    def accessor(self,data,kind='VEC3',component=5126,bounds=False):
        array=np.asarray(data,dtype={5126:'<f4',5123:'<u2',5125:'<u4'}[component])
        idx=self.view(array.tobytes())
        desc={'bufferView':idx,'componentType':component,'count':len(array),'type':kind}
        if bounds:
            desc.update(min=array.min(axis=0).tolist(),max=array.max(axis=0).tolist())
        return self.add('accessors',desc)
    def texture(self,name):
        if name not in self.tex:
            data=asset(name) if not isinstance(name,Path) else name.read_bytes()
            image=self.add('images',{'name':Path(name).stem,'mimeType':'image/png',
                                      'bufferView':self.view(data)})
            self.tex[name]=self.add('textures',{'source':image})
        return {'index':self.tex[name]}
    def material(self,name,diffuse,color,rough,normal=None,ao=None,alpha=None,orm=None):
        pbr={'baseColorTexture':self.texture(diffuse),'baseColorFactor':[*color,1.0],
             'metallicFactor':0.,'roughnessFactor':rough}
        mat={'name':name,'pbrMetallicRoughness':pbr}
        if normal: mat['normalTexture']={**self.texture(normal[0]),'scale':normal[1]}
        if ao: mat['occlusionTexture']={**self.texture(ao),'strength':.66}
        if alpha is not None: mat.update(alphaMode='MASK',alphaCutoff=alpha,doubleSided=True)
        if name=='Lashes':
            mat.pop('alphaCutoff',None)
            mat['alphaMode']='BLEND'
            pbr['baseColorFactor'][3]=.92
        if orm: pbr['metallicRoughnessTexture']=self.texture(orm)
        return self.add('materials',mat)
    def rig(self):
        inv=[]
        for key,parent in parents.items():
            node={'name':key,'translation':(rest[key]-(rest[parent] if parent else 0)).tolist()}
            index=self.add('nodes',node)
            if parent:
                self.data['nodes'][names.index(parent)+1].setdefault('children',[]).append(index)
            bind=np.eye(4)
            bind[3,:3]=-rest[key]
            inv.append(bind.ravel())
        self.data['skins']=[{'name':'CampusHuman','joints':list(range(1,len(names)+1)),
                             'skeleton':1,'inverseBindMatrices':self.accessor(inv,'MAT4')}]
    def surface(self,label,items,mat,refine=False):
        v,t,f,w=subdivide(*items) if refine else items
        v=world(v)
        pairs,lookup=np.unique(np.array(f).reshape(-1,2),axis=0,return_inverse=True)
        triangles=lookup.reshape(-1,4)[:,[0,1,2,0,2,3]].reshape(-1,3)
        base=pairs[triangles,0]
        x,y,z=v[base].transpose(1,0,2)
        face_norm=np.cross(y-x,z-x)
        normals=np.zeros_like(v)
        for i in range(3): np.add.at(normals,base[:,i],face_norm)
        normals/=np.maximum(np.linalg.norm(normals,axis=1,keepdims=True),1e-12)
        tex=t[pairs[:,1]].copy()
        tex[:,1]=1-tex[:,1]
        vid=pairs[:,0]
        influences=w[vid]
        bind=(-influences).argsort(axis=1)[:,:4]
        blend=normalise(np.take_along_axis(influences,bind,axis=1))
        attrs={'POSITION':self.accessor(v[vid],bounds=True),
               'NORMAL':self.accessor(normals[vid]),
               'TEXCOORD_0':self.accessor(tex,'VEC2'),
               'JOINTS_0':self.accessor(bind,'VEC4',5123),
               'WEIGHTS_0':self.accessor(blend,'VEC4')}
        p={'attributes':attrs,'indices':self.accessor(triangles.ravel(),'SCALAR',5125),'material':mat}
        mid=self.add('meshes',{'name':label,'primitives':[p]})
        node=self.add('nodes',{'name':label,'mesh':mid,'skin':0})
        self.data['nodes'][0]['children'].append(node)
        self.total+=len(triangles)
        print(f'{label:16s} {len(pairs):5d} verts {len(triangles):6d} tris')
    def write(self,dst):
        self.data['buffers']=[{'byteLength':len(self.bin)}]
        header=json.dumps(self.data,ensure_ascii=True,separators=(',',':')).encode()
        header+=b' '*(-len(header)%4)
        self.bin+=b'\x00'*(-len(self.bin)%4)
        dst.parent.mkdir(exist_ok=True,parents=True)
        with dst.open('wb') as file:
            file.write(struct.pack('<4sII',b'glTF',2,28+len(header)+len(self.bin)))
            for kind,chunk in [(b'JSON',header),(b'BIN\x00',self.bin)]:
                file.write(struct.pack('<I4s',len(chunk),kind))
                file.write(chunk)
        print(dst, 'triangles',self.total,'bones',len(names),'bytes',dst.stat().st_size)


model=BinaryModel()
model.rig()
skin_mat=model.material('Warm skin','young_lightskinned_male_diffuse3.png',[.85,.729,.65],1.,(maps/'dermis_n.png',.67),orm=maps/'dermis_orm.png')
model.surface('FaceAndBody',items['body'],skin_mat,True)
v,t,f,w=items[SUIT]
count,labels=islands(v,f)
assert count==2
for title,index,color,rough in [('CarbonTee',0,[.032,.038,.048],.99),
                                 ('IndigoDenim',1,[.195,.222,.264],.94)]:
    m=model.material(title,maps/'carbon.png' if index==0 else SUIT+'_diffuse.png',color,rough,
                     (SUIT+'_normal.png',1.04),maps/'outfit_orm.png',orm=maps/'outfit_orm.png')
    model.surface(title,(v,t,[q for q in f if labels[q[0][0]]==index],w),m,True)
for name,key,filename,color,rough,alpha in [
        ('Trainers',SNEAKERS,SNEAKERS+'_diffuse.png',[.92,.92,.92],.71,None),
        ('DarkCrop',HAIR,HAIR+'_diffuse.png',[.34,.32,.34],.62,.25),
        ('Brows',BROW,BROW+'.png',[.52,.46,.40],.86,.32),
        ('BrownEyes','high-poly','brown_eye.png',[.645,.67,.663],.25,.48),
        ('Lashes','eyelashes01','eyelashes01.png',[.13,.12,.10],.77,.35)]:
    m=model.material(name,filename,color,rough,alpha=alpha)
    model.surface(name,items[key],m)
model.write(Path('assets/models/characters/kai.glb'))
