@tool
extends RefCounted

# Blender tree crowns are made of thousands of separate textured leaf cards.
# Ordinary edge collapse removes islands one at a time: the distant crown
# becomes transparent. Keep the original near indices and complete UV islands
# at each smaller level, compensating for their reduced projected area.
var linked := {}


func build(source: ArrayMesh, hedge: bool) -> ArrayMesh:
    if linked.has(source): return linked[source]
    linked[source]=source
    if source.get_surface_count()!=1: return source
    var a:=source.surface_get_arrays(0)
    var positions: PackedVector3Array=a[Mesh.ARRAY_VERTEX]
    var idx: PackedInt32Array=a[Mesh.ARRAY_INDEX]
    if idx.size()<12000 or a[Mesh.ARRAY_TEX_UV]==null: return source
    var normals: PackedVector3Array=a[Mesh.ARRAY_NORMAL]
    var uv: PackedVector2Array=a[Mesh.ARRAY_TEX_UV]
    var colors:=PackedColorArray()
    var tangent:=PackedFloat32Array()
    if a[Mesh.ARRAY_COLOR]!=null: colors=a[Mesh.ARRAY_COLOR]
    if a[Mesh.ARRAY_TANGENT]!=null: tangent=a[Mesh.ARRAY_TANGENT]
    # Index order varies by Godot version. Join the triangles by shared
    # vertices instead of assuming pairs or quads in the original order.
    var owner:=PackedInt32Array()
    owner.resize(positions.size())
    for i in owner.size(): owner[i]=i
    for i in range(0,idx.size(),3):
        var u:=idx[i]
        while u!=owner[u]: u=owner[u]
        for k in [i+1,i+2]:
            var v:=idx[k]
            while v!=owner[v]: v=owner[v]
            owner[v]=u
    var rank:=PackedInt32Array()
    rank.resize(owner.size())
    rank.fill(-1)
    var centers:=PackedVector3Array()
    var degrees:=PackedInt32Array()
    var serial:=0
    for i in owner.size():
        var u:=i
        while u!=owner[u]: u=owner[u]
        if rank[u]<0:
            rank[u]=serial
            serial+=1
            centers.append(Vector3.ZERO)
            degrees.append(0)
        var id:=rank[u]
        owner[i]=u
        centers[id]+=positions[i]
        degrees[id]+=1
    if serial<500: return source
    for k in serial: centers[k]/=float(degrees[k])
    var lods:={}
    # The keys are world-space error thresholds. Godot chooses by the
    # projected size, including camera zoom, instance scale and quality.
    var errors: Array=[.006,.019,.060] if hedge else [.025,.063,.143]
    var budgets: Array=[1500,345,83] if hedge else [4620,1490,410]
    var previous:=serial
    for level in errors.size():
        var step:=maxi(2,roundi(float(serial)/budgets[level]))
        if float(serial)/step>=previous*.8: continue
        var offset:=int(step/2.0)
        var remap:=PackedInt32Array()
        remap.resize(owner.size())
        var gain:=pow(float(step),.49)
        for i in owner.size():
            var island:=rank[owner[i]]
            if island%step!=offset: continue
            var center:=centers[island]
            remap[i]=positions.size()
            positions.append(center+(positions[i]-center)*gain)
            normals.append(normals[i])
            uv.append(uv[i])
            if not colors.is_empty(): colors.append(colors[i])
            if not tangent.is_empty():
                for k in 4: tangent.append(tangent[i*4+k])
        var kept:=PackedInt32Array()
        for i in idx:
            if remap[i]>0: kept.append(remap[i])
        if kept.is_empty() or kept.size()%3!=0: return source
        lods[errors[level]]=kept
        previous=roundi(float(serial)/step)
    a[Mesh.ARRAY_VERTEX]=positions
    a[Mesh.ARRAY_NORMAL]=normals
    a[Mesh.ARRAY_TEX_UV]=uv
    if not colors.is_empty(): a[Mesh.ARRAY_COLOR]=colors
    if not tangent.is_empty(): a[Mesh.ARRAY_TANGENT]=tangent
    var result:=ArrayMesh.new()
    result.resource_name=source.resource_name
    result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],lods)
    result.surface_set_name(0,source.surface_get_name(0))
    result.surface_set_material(0,source.surface_get_material(0))
    linked[source]=result
    return result
