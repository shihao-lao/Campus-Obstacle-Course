"""Build the playable boundary and planting data from v013's ground and road polygons.

Run in the project root after export_scene.py. Dependencies: numpy, shapely >= 2.
Only derived data is written. No hand-traced copies of buildings are used.
"""
from pathlib import Path
import sys
import json
import math
import random
import itertools
import numpy as np

work = Path('build/fieldwork')
sys.path.insert(0,str(work/'vendor'))
import shapely as sh

inv = json.loads((work/'inventory.json').read_text(encoding='utf8'))
export = json.loads((work/'export.json').read_text(encoding='utf8'))['objects']
objects = {ob['name']:ob for ob in inv['objects'] if ob['name'] in export}

def world_triangles(name):
    geo=np.load(work/'geometry'/f"{export[name]['source']}.npz")
    frame=np.array(objects[name]['transform'])
    return geo['verts'][geo['tris']] @ frame[:3,:3].T + frame[:3,3]

def area(name, max_height=100.):
    t=world_triangles(name)
    sel=(np.abs(np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0])[:,2])>1e-5) & (np.min(t[:,:,2],1)<max_height)
    return sh.union_all(sh.polygons(t[sel,:,:2]),grid_size=.001)

site=area('场地')
roads=area('道路')
lawn=area('绿地')
sports=area('运动场')
lots=area('宿舍项目用地')
pitches=area('球场')
shells={name:area(name) for name in objects if export[name]['sector']=='buildings' and not name.startswith('细部')}
facades=sh.union_all(list(shells.values()))


def segments(polygon):
    for piece in sh.get_parts(polygon):
        if piece.geom_type!='Polygon': continue
        for ring in [piece.exterior,*piece.interiors]:
            pts=list(ring.coords)
            for a,b in zip(pts,pts[1:]):
                if math.dist(a,b)>.18:
                    yield a,b


def build():
    rng=random.Random(13091931)
    # Preserve detailed streets, access to the vestibules, courts, plaza and stadium.
    core=sh.union_all([
        sh.Polygon([(302,258),(347,162),(400,185),(462,268),(446,322),(388,373),(325,304)]),
        sh.Polygon([(72,198),(146,129),(196,197),(141,261),(69,213)]),
        sh.LineString([(41,111),(112,187)]).buffer(9),
        # Preserve the view cones of the original two plaza cameras.
        sh.LineString([(119.81,148.04),(139.9,161.2)]).buffer(9.5),
        sh.LineString([(72.69,143.08),(110.5,185.1)]).buffer(9.5),
        sh.Point(38,110).buffer(6)
    ])
    protected=sh.union_all([core,facades,sports,pitches])
    walkable=site.buffer(-1.35)
    tree_space=walkable.difference(sh.union_all([core,facades.buffer(4.4),sports.buffer(.7),roads.buffer(1.6),pitches]))
    seat_space=walkable.difference(sh.union_all([core,facades.buffer(2.0),sports,roads.buffer(.88),pitches]))
    for geometry in (tree_space,seat_space,lawn,lots,roads):
        sh.prepare(geometry)
    trees,seats,lamps,entrances,streets,borders=[],[],[],[],[],[]
    entrance_names=[]
    occupied={}

    def place(bucket,p,angle,scale,variant,radius,outer=False):
        x,y=p
        ix,iy=math.floor(x/12),math.floor(y/12)
        for dx,dy in itertools.product((-1,0,1),repeat=2):
            for q,r in occupied.get((ix+dx,iy+dy),()):
                if math.dist(p,q)<radius+r: return False
        occupied.setdefault((ix,iy),[]).append((p,radius))
        h=-.175 if outer else -.06 if sh.contains_xy(lawn,x,y) else -.055 if sh.contains_xy(lots,x,y) else -.09
        bucket.extend((x,h,-y,angle,scale,variant))
        return True

    # Mark an entrance on a long wall facing the nearest road. No building is moved.
    for name,poly in shells.items():
        if objects[name]['materials']!=['Porcelain'] or core.intersects(poly) or poly.area<190: continue
        options=[]
        for a,b in segments(poly):
            if math.dist(a,b)<10.: continue
            mid=(np.array(a)+b)*.5
            vec=(np.array(b)-a)/math.dist(a,b)
            out=np.array([-vec[1],vec[0]])
            if poly.contains(sh.Point(mid+out*.1)): out*=-1.
            if facades.intersects(sh.LineString([mid+out*.42,mid+out*3.6])): continue
            if roads.intersects(sh.Point(mid+out*.4).buffer(.45)): continue
            if not site.contains(sh.Point(mid+out*2.4)): continue
            d=roads.distance(sh.Point(mid+out*2.))
            options.append((d-.08*math.dist(a,b),mid,out))
        if not options: continue
        _,mid,out=min(options,key=lambda entry:entry[0])
        # Local +Z points out from the wall, local +X is tangent.
        pos=mid+out*.28
        angle=math.atan2(out[0],-out[1])
        if place(entrances,pos,angle,1.,rng.randrange(3),2.42):
            title=name.split('_')[0].replace('&',' · ')
            entrance_names.append('' if '未命名' in title else title)

    # Derive positions from actual curb lines. Each side has its own rhythm and palette.
    for ring in sh.get_parts(roads.buffer(2.45,quad_segs=3).boundary):
        if ring.length<28: continue
        distance=rng.uniform(2.2,8.3)
        scheme=rng.random()
        while distance < ring.length-3:
            point=ring.interpolate(distance)
            vec=np.array(ring.interpolate(distance+1.).coords[0])-ring.interpolate(distance-1.).coords[0]
            yaw=math.atan2(vec[1],vec[0])
            p=point.coords[0]
            if sh.contains_xy(tree_space,*p) and rng.random()>.115:
                place(trees,p,yaw+rng.uniform(-1.7,1.7),rng.uniform(.76,1.07),
                      int(rng.random()<(.75 if scheme<.23 else .14)),3.95)
            distance+=rng.uniform(8.9,12.8)
    # Groups in lawns and beyond the silhouette soften the finite architectural model.
    for g in sh.get_parts(sh.union_all([lawn,lots])):
        if g.area<380: continue
        bounds=g.bounds
        for _ in range(int(g.area/410)+1):
            x,y=rng.uniform(bounds[0],bounds[2]),rng.uniform(bounds[1],bounds[3])
            if not g.contains(sh.Point(x,y)):continue
            for _ in range(rng.randint(2,5)):
                p=x+rng.uniform(-6,6),y+rng.uniform(-6,6)
                if sh.contains_xy(tree_space,*p) and g.contains(sh.Point(p)):
                    place(trees,p,rng.random()*math.tau,rng.uniform(.73,1.16),int(rng.random()<.32),3.75)
    for dist in [11.,28.]:
        for ring in sh.get_parts(site.buffer(dist).boundary):
            for at in np.arange(0.,ring.length,8.7 if dist==11. else 13.7):
                pos=ring.interpolate(at+rng.uniform(-1.3,1.3)).coords[0]
                place(trees,pos,rng.random()*math.tau,rng.uniform(1.0,1.52),int(rng.random()<.22),3.85,True)

    # Furnish rest points beside the paths, leaving 1.1+ metres of clear shoulder.
    for ring in sh.get_parts(roads.buffer(1.33,quad_segs=3).boundary):
        if ring.length<40:continue
        at=rng.uniform(7.,18.)
        while at<ring.length-4.:
            p=ring.interpolate(at).coords[0]
            if sh.contains_xy(seat_space,*p) and not protected.intersects(sh.Point(p).buffer(1.1)):
                vec=np.array(ring.interpolate(at+1.).coords[0])-ring.interpolate(at-1.).coords[0]
                yaw=math.atan2(vec[1],vec[0])
                # Choose the road-facing side of each seat.
                if not sh.contains_xy(roads,p[0]+math.sin(yaw)*2.,p[1]-math.cos(yaw)*2.): yaw+=math.pi
                if rng.random()<.37:
                    place(seats,p,yaw,1.,0,1.15)
                else:
                    place(lamps,p,yaw,1.,0,.32)
            at+=rng.uniform(24,38)
    lines=roads.buffer(-.22,join_style='mitre').simplify(.16).boundary.difference(core)
    for line in sh.get_parts(lines):
        pts=list(line.coords)
        for a,b in zip(pts,pts[1:]):
            if math.dist(a,b)>.35:
                streets.extend([a[0],-a[1],b[0],-b[1]])
    for a,b in segments(site.simplify(.05)):
        borders.extend([a[0],-a[1],b[0],-b[1]])
    # Leave the museum and library signs unobstructed from the square, including the
    # camera for the wide shot. Include the full area of the artist's paving mesh.
    avoid=sh.union_all([
        area('F / 广场 · 石铺装').buffer(3.),
        sh.Polygon([(72,139),(67,147),(90,186),(151,167),(127,147)]),
        sh.LineString([(-190.84,-24.33),(-178,-37)]).buffer(3.2),
        sh.LineString([(-124.50,-346.47),(-118,-365)]).buffer(3.2)
    ])
    trees=[n for i in range(0,len(trees),6) if not sh.contains_xy(avoid,trees[i],-trees[i+2]) for n in trees[i:i+6]]
    garden=Path('assets/environments/garden_plan.tres')
    with garden.open('w',encoding='utf8') as f:
        f.write('[gd_resource type="Resource" format=3]\n\n[ext_resource type="Script" path="res://scripts/world/garden_plan.gd" id="1_plan"]\n\n[resource]\nscript = ExtResource("1_plan")\n')
        f.write('entrance_names = PackedStringArray('+', '.join(json.dumps(label,ensure_ascii=False) for label in entrance_names)+')\n')
        for key,data in dict(trees=trees,seats=seats,lamps=lamps,streets=streets,borders=borders,entrances=entrances).items():
            stride=4 if key in ('streets','borders') else 6
            print(key,len(data)//stride)
            rows=[', '.join(str(round(float(v),4)) for v in data[i:i+stride]) for i in range(0,len(data),stride)]
            f.write(key+' = PackedFloat32Array(\n'+',\n'.join(rows)+'\n)\n')
    outline=['    Vector2(%.3f, %.3f)'%(x,-y) for x,y in list(site.exterior.coords)[:-1]]
    Path('scripts/world/campus_boundary.gd').write_text('extends RefCounted\n\n# Exterior of the evaluated site mesh. X/Z in metres.\nconst POINTS = [\n'+',\n'.join(outline)+'\n]\n',encoding="utf8")


if __name__=='__main__':
    build()

