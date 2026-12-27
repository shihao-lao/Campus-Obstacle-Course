"""Retarget Quaternius UAL 1 Standard's in-place GLB to the campus student's proportions.
Run from the Godot project root with Python, NumPy and SciPy.
"""
from pathlib import Path
import json
import struct
import sys
import zipfile

import numpy as np
from scipy.spatial.transform import Rotation as R, Slerp

PACK = 'Universal Animation Library[Standard]/Unreal-Godot/UAL1_Standard.glb'
ANIMS = {
    'idle': 'Idle_Loop', 'walk': 'Walk_Loop', 'jog': 'Jog_Fwd_Loop', 'sprint': 'Sprint_Loop',
    'crouch': 'Crouch_Idle_Loop', 'creep': 'Crouch_Fwd_Loop',
    'takeoff': 'Jump_Start', 'air': 'Jump_Loop', 'land': 'Jump_Land',
    'amble': 'Walk_Formal_Loop', 'reach': 'Interact', 'collect': 'PickUp_Table',
    'dance': 'Dance_Loop', 'talk': 'Idle_Talking_Loop'
}


class Motion:
    def __init__(self, path):
        with zipfile.ZipFile(path) as archive:
            data = archive.read(PACK)
        if data[:4] != b'glTF':
            raise ValueError('Expected a binary glTF 2 file')
        size = struct.unpack_from('<I', data, 12)[0]
        self.g = json.loads(data[20:20+size])
        self.data = memoryview(data)[28+size:]
        self.nodes = self.g['nodes']
        self.clips = {a['name']: a for a in self.g['animations']}

    def array(self, index):
        a = self.g['accessors'][index]
        buf = self.g['bufferViews'][a['bufferView']]
        assert a['componentType'] == 5126 and 'byteStride' not in buf and buf['buffer'] == 0
        pos = a.get('byteOffset', 0) + buf.get('byteOffset', 0)
        n = a['count']
        width = {'VEC3':3, 'VEC4':4, 'SCALAR':1}[a['type']]
        return np.frombuffer(self.data, '<f4', count=n*width, offset=pos).reshape(n, width).astype(float)

    def sample(self, name):
        a = self.clips[name]
        tracks = {}
        length = max(float(self.array(s['input'])[-1,0]) for s in a['samplers'])
        times = np.linspace(0., length, round(length * 30.) + 1)
        for channel in a['channels']:
            target = channel['target']
            kind = target['path']
            if kind == 'scale':
                continue
            s = a['samplers'][channel['sampler']]
            assert s['interpolation'] == 'LINEAR'
            t = self.array(s['input']).ravel()
            v = self.array(s['output'])
            if len(t) == 1:
                samples = np.tile(v[0], (len(times), 1))
            elif kind == 'rotation':
                samples = Slerp(t, R.from_quat(v))(times.clip(t[0], t[-1])).as_quat()
            else:
                samples = np.column_stack([np.interp(times,t,c) for c in v.T])
            tracks[target['node'], kind] = samples
        points, turns = {}, {}
        def visit(i, x, r):
            node = self.nodes[i]
            name = node['name']
            offset = tracks.get((i,'translation'), node.get('translation', [0.,0.,0.]))
            rot = tracks.get((i,'rotation'), node.get('rotation', [0.,0.,0.,1.]))
            pos = x + r.apply(offset)
            ori = r * R.from_quat(rot)
            points[name], turns[name] = pos, ori
            for child in node.get('children', []):
                visit(child, pos, ori)
        for i in self.g['scenes'][0]['nodes']:
            visit(i, np.zeros((len(times),3)), R.identity(len(times)))
        return times, points, turns

def damp(rotation, amount):
    return R.from_rotvec(rotation.as_rotvec() * np.array(amount))


def point_limb(local, factor, advance):
    # Control lateral swing for a relaxed gait.
    # Preserve the source twist while rotating the limb's down axis.
    old = local.apply([0.,-1.,0.])
    goal = old.copy()
    goal[:,0] *= factor
    goal[:,2] -= advance
    goal /= np.linalg.norm(goal,axis=1,keepdims=True)
    cross = np.cross(old,goal)
    dot = (old*goal).sum(axis=1)
    return R.from_quat(np.column_stack([cross,1.+dot])) * local


def redirect(rot, target, mix):
    down = rot.apply([0.,-1.,0.])
    towards = np.broadcast_to(np.asarray(target),down.shape)
    d = down*(1.-mix)+towards*mix
    d /= np.maximum(1e-8,np.linalg.norm(d,axis=1,keepdims=True))
    change=R.from_quat(np.column_stack((np.cross(down,d),1.+(down*d).sum(axis=1))))
    return change * rot


def student_pose(m, name):
    """Retarget to Kai's upright bind pose (-Z forward, local -Y limbs).

    UAL has +Z forward, a pitched pelvis/foot, and a wider, bent stance.
    Work in global rotations first to avoid compounding parent differences.
    """
    t, p, r = m.sample(ANIMS[name])
    yaw = R.from_euler('y', 180, degrees=True)
    def turn(joint, axis, rest):
        return yaw * r[joint] * R.from_euler(axis, -rest, degrees=True) * yaw.inv()

    hips = (p['thigh_l'] + p['thigh_r']) * .5
    shoulders = (p['upperarm_l'] + p['upperarm_r']) * .5
    axis = shoulders - hips
    relaxed = name in ('idle','talk','reach','collect')
    trunk = turn('spine_03','x',0).as_euler('xyz')
    trunk[:,0] = -np.arctan2(axis[:,2],axis[:,1]) * .89
    trunk[:,1] *= .84
    trunk[:,2] = np.arctan2(axis[:,0],axis[:,1]) * .9
    chest = R.from_euler('xyz',trunk)
    pelvis = damp(turn('pelvis','x',14.46), [.48,.86,.63])
    if relaxed:
        pelvis = damp(pelvis, .50)
        chest = damp(chest, [.88,.53,.92])
    head = damp(turn('Head','x',14.), [.62,.82,.67])
    if name == 'idle':
        # Small chest and clavicle rise during inhalation, no root bob.
        breath = np.sin(2*np.pi*t/t[-1])
        chest = chest * R.from_euler('x',breath[:,None] * .015)
    delta = pelvis.inv() * chest
    look = chest.inv() * head
    parts = {
        'Hips': pelvis,
        'Spine': damp(delta,.29), 'Spine1': damp(delta,.34), 'Chest': damp(delta,.37),
        'Neck': damp(look,.48), 'Head': damp(look,.52),
    }
    for side,label,sign in [('l','Left',-1), ('r','Right',1)]:
        upper = turn('upperarm_'+side, 'z',180)
        lower = turn('lowerarm_'+side, 'z',180)
        wrist = turn('hand_'+side, 'z',180)
        bend = lower.inv()*wrist
        width = p['upperarm_'+side]-p['clavicle_'+side]
        rise = np.clip((width[:,1]+.017)*2.4, -.12, .27)
        if name == 'idle': rise += .011*breath
        collar = R.from_euler('z', sign * rise[:,None])
        parts[label+'Shoulder'] = collar
        if name in ('jog', 'sprint', 'idle', 'walk','amble'):
            running = name in ('jog','sprint')
            upper = chest * point_limb(chest.inv()*upper, .55 if running else .61, .09 if running else .035)
            lower = chest * point_limb(chest.inv()*lower, .48 if running else .62, .04)
            if name == 'idle':
                # Suppress the fighter's high guard and open the armpits.
                upper = damp(upper,[.55,.63,.92])
                lower = damp(lower,[.69,.6,.83])
            if name == 'jog':
                upper = damp(upper,[.78,.82,.88])
                lower = damp(lower,[.92,.82,.88])
        if name in ('takeoff','land','air'):
            # In a running jump the arms counterbalance the raised leg.
            # Keep UAL's timing, tuck the flared elbows into a forward swing.
            amount=np.full((len(t),1),.82)
            if name=='land': amount*=np.clip(1.-t[:,None]/.52,0.,1.)
            upper=redirect(upper,[sign*.23,-.79,-sign*.54],amount)
            lower=redirect(lower,[-sign*.1,-.46-sign*.47,-.75-sign*.26],amount)
        if name=='idle':
            upper=redirect(upper,[sign*.095,-1.,.054],.71)
            lower=redirect(lower,[sign*.009,-1.,-.143],.93)
        if name in ('sprint','jog'):
            upper=point_limb(upper,.69,.075)
            lower=point_limb(lower,.62,.044)
        if name in ('collect','reach') and side=='r':
            upper=redirect(upper,[sign*.18,-1.,.15],.64)
            lower=redirect(lower,[sign*.04,-1.,-.20],.72)
        # The artist's arms already have 5.3 and 0.75 degrees of abduction.
        # Keep a little clearance at the cuffs and avoid twisting the wrists.
        upper = upper * R.from_euler('z',-sign*.046)
        lower = lower * R.from_euler('z',sign*.023)
        parts[label+'UpperArm'] = collar.inv()*chest.inv()*upper
        parts[label+'LowerArm'] = upper.inv()*lower
        palm = .44 if name=='idle' else (.22 if name in ('walk','jog','sprint','amble') else 0.)
        parts[label+'Hand'] = damp(bend,[.52,.62,.65])*R.from_euler('y',-sign*palm)

        # Retain finger motion. The UAL mannequin closes its fists; reduce
        # MCP/IP flexion to relaxed curls except while running and grabbing.
        for idx,(src,dst) in enumerate([('index','Index'),('middle','Middle'),('ring','Ring'),('pinky','Little')]):
            loc = [p['hand_'+side]]+[p[f'{src}_0{j}_{side}'] for j in (1,2,3)]
            loc.append(p[f'{src}_04_leaf_{side}'])
            v = np.diff(np.stack(loc),axis=0)
            v /= np.maximum(1e-6,np.linalg.norm(v,axis=2,keepdims=True))
            angles=np.arccos((v[:-1]*v[1:]).sum(axis=2).clip(-1,1))
            grip = {'sprint':.79,'jog':.56,'collect':.78,'reach':.43,'dance':.36}.get(name,.205)
            for j,limit in enumerate((.38,.85,.56),1):
                curl=angles[j-1]*grip*limit + .015*idx
                spread = [-.14,-.045,.038,.179][idx] if j==1 else .0
                parts[label+dst+str(j)]=R.from_euler('x',spread)*R.from_euler('z',-sign*curl[:,None])
        for j,val in enumerate((.075,.19,.19),1):
            parts[label+'Thumb'+str(j)]=R.from_euler('x',np.full((len(t),1),-val))

        thigh = turn('thigh_'+side,'x',180)
        calf = turn('calf_'+side,'x',180)
        shoe = turn('foot_'+side,'x',120.71)
        if relaxed:
            thigh,calf,shoe = damp(thigh,[.39,.39,.27]),damp(calf,[.39,.39,.27]),damp(shoe,.44)
        elif name=='jog':
            thigh,calf,shoe = damp(thigh,[.75,.87,.9]),damp(calf,[.77,.87,.9]),damp(shoe,.78)
        elif name=='amble':
            thigh,calf,shoe = damp(thigh,.79),damp(calf,.79),damp(shoe,.75)
        parts[label+'UpperLeg'] = pelvis.inv() * thigh
        parts[label+'LowerLeg'] = thigh.inv() * calf
        parts[label+'Foot'] = calf.inv() * shoe
        toe = yaw*r['ball_'+side]*R.from_euler('xyz',[90,0,-180],degrees=True).inv()*yaw.inv()
        flex = (shoe.inv()*toe).as_matrix()
        parts[label+'Toes'] = R.from_euler('x',np.arctan2(flex[:,2,1],flex[:,1,1]).clip(0,.50)[:,None]*.52)
    # Metres. No forward root motion: the CharacterBody owns displacement.
    offset = yaw.apply(hips)*[.84,1.017,.64]
    offset[:,1] += .012
    if name in ('jog','sprint'):
        offset[:,1]=.862+(offset[:,1]-.862)*.67
    return t, offset, parts


def bake(archive, destination):
    m = Motion(archive)
    lines = ['[gd_resource type="AnimationLibrary" format=3]', '']
    for name, origin in ANIMS.items():
        t, pos, parts = student_pose(m, name)
        loop = name not in ('takeoff','land','reach','collect')
        lines += ['[sub_resource type="Animation" id="Animation_'+name+'"]',
                  'resource_name = "'+origin+'"', f'length = {t[-1]:.8f}',
                  f'loop_mode = {int(loop)}', 'step = 0.033333333']
        seq = [('Hips',pos)] + [(k,rot.as_quat()) for k,rot in parts.items()]
        for i,(path,v) in enumerate(seq):
            if loop:
                v[-1] = v[0]
            if i:
                for j in range(1,len(v)):
                    if np.dot(v[j],v[j-1]) < 0:
                        v[j] *= -1.
            assert np.isfinite(v).all()
            data = np.column_stack([t,np.ones(len(t)),v]).ravel()
            values = ', '.join(format(x,'.7g') if abs(x)>1e-7 else '0' for x in data)
            kind = 'rotation_3d' if i else 'position_3d'
            prefix = f'tracks/{i}/'
            lines += [prefix+s for s in [f'type = "{kind}"', 'imported = false', 'enabled = true',
                      f'path = NodePath("Kai/Kai/Skeleton3D:{path}")','interp = 1','loop_wrap = '+str(loop).lower(),
                      'keys = PackedFloat32Array('+values+')']]
        lines.append('')
        print(f'{name:<10s} {t[-1]:.3f}s {len(t)} keys  {origin}')
    lines += ['[resource]', '_data = {', ',\n'.join(
        f'&"{key}": SubResource("Animation_{key}")' for key in ANIMS), '}', '']
    destination.parent.mkdir(exist_ok=True, parents=True)
    destination.write_text('\n'.join(lines),encoding='utf-8')


if __name__ == '__main__':
    bake(sys.argv[1],Path('assets/animations/student.tres'))
