"""메타휴먼 깎은 얼굴·긴 머리를 파수꾼 몸(warden3 blend)에 얹어 찍기. mh_render.py 안에서 WARDEN=경로 로 부름."""
import bpy, bmesh, math, os
from mathutils import Vector, Matrix
def build(sc, face, eL, eR, out, samples):
    path=os.environ['WARDEN']
    with bpy.data.libraries.load(path) as (src,dst):
        dst.objects=[n for n in src.objects]
    keep=[]
    for o in dst.objects:
        if o is None: continue
        if o.type in ('CAMERA','LIGHT') or o.name.startswith('Plane'): continue
        sc.collection.objects.link(o); keep.append(o)
    wb=[o for o in keep if o.name.startswith('Hero_Baldric')][0]
    for o in bpy.data.objects:
        if o.type=='MESH' and o.name.startswith('BodyMesh'): o.hide_render=True; o.hide_viewport=True
    # 파수꾼 몸의 눈·머리 너비
    names=[m.name for m in wb.data.materials]
    me=wb.data; M=wb.matrix_world
    eyes=[M@p.center for p in me.polygons if names[p.material_index].startswith('hero_mh_eyes')]
    we=sum(eyes,Vector())/len(eyes)
    sk=[M@v.co for v in me.vertices]
    skin_idx=names.index('hero_mh_skin')
    sv={i for p in me.polygons if p.material_index==skin_idx for i in p.vertices}
    xs=[abs(sk[i].x) for i in sv if abs(sk[i].z-we.z)<0.012 and abs(sk[i].y-we.y)<0.12]
    ww=max(xs)*2
    zneck=[b for b in bpy.data.objects if b.type=='ARMATURE' and b.name.startswith('Armature') or (b.type=='ARMATURE' and 'neck_01' in b.data.bones)][0]
    nb=zneck.matrix_world@zneck.data.bones['neck_01'].head_local
    # 메타휴먼 얼굴
    fe=Vector(((eL[0]+eR[0])/2,(eL[1]+eR[1])/2,(eL[2]+eR[2])/2))
    fv=[face.matrix_world@v.co for v in face.data.vertices]
    fx=[abs(p.x-fe.x) for p in fv if abs(p.z-fe.z)<0.012 and abs(p.y-fe.y)<0.12]
    fw=max(fx)*2
    s=ww/fw*float(os.environ.get('HSCALE','1.0'))
    print('warden eye',we,'head w',ww,'mh eye',fe,'w',fw,'scale',s)
    P=bpy.data.objects.new('mhP',None); sc.collection.objects.link(P)
    tops=[o for o in bpy.data.objects if o.parent is None and o not in keep and o is not P and o.type in ('EMPTY','MESH','CURVES','ARMATURE')]
    for o in tops:
        mw=o.matrix_world.copy(); o.parent=P; o.matrix_world=mw
    P.matrix_world=Matrix.Translation(we+Vector((0,float(os.environ.get('HY','0')),float(os.environ.get('HZ','0')))))@Matrix.Scale(s,4)@Matrix.Translation(-fe)
    bpy.context.view_layer.update()
    # 파수꾼 원래 머리 지우기
    bm=bmesh.new(); bm.from_mesh(me)
    cut=nb.z+float(os.environ.get('WCUT','0.03'))
    rm=[f for f in bm.faces if names[f.material_index] in ('hero_mh_skin','hero_mh_eyes','hero_mh_hair') and (M@f.calc_center_median()).z>cut]
    bmesh.ops.delete(bm,geom=rm,context='FACES'); bm.to_mesh(me); bm.free()
    # 메타휴먼: 목만 남는 높이를 찾아 그 아래를 자르고, 깃을 그 목 둘레로 새로 세움
    Mf=face.matrix_world; Mi=Mf.inverted()
    zj=we.z-float(os.environ.get('CHIN','0.112')); SK=float(os.environ.get('NECKSTR','1.5'))
    for v in face.data.vertices:
        p=Mf@v.co
        if p.z<zj:
            dz=zj-p.z; k=1-float(os.environ.get('NTHIN','0.3'))*min(1.0,dz/0.03)
            p.x=p.x*k; p.y=we.y+0.075+(p.y-(we.y+0.075))*k
            p.z=zj-dz*SK; v.co=Mi@p
    for o in bpy.data.objects:   # 눈썹·속눈썹 등 다른 얼굴 조각은 그대로
        pass
    W=[Mf@v.co for v in face.data.vertices]
    for zz in [nb.z+0.01*i for i in range(-2,12)]:
        bf=[p for p in W if abs(p.z-zz)<0.003 and p.y<we.y+0.07]; bb=[p for p in W if abs(p.z-zz)<0.003 and p.y>=we.y+0.07]
        print('Z %.3f front w %.3f back w %.3f ymin %.3f ymax %.3f'%(zz,max([abs(p.x) for p in bf] or [0]),max([abs(p.x) for p in bb] or [0]),min([p.y for p in bf+bb] or [0]),max([p.y for p in bf+bb] or [0])))
    zc=nb.z+float(os.environ.get('NCUT','0.012'))
    bm=bmesh.new(); bm.from_mesh(face.data)
    rm=[f for f in bm.faces if all((Mf@v.co).z<zc-0.008 for v in f.verts)]
    bmesh.ops.delete(bm,geom=rm,context='FACES'); bm.to_mesh(face.data); bm.free()
    old=bpy.data.objects.get('collar')
    cmat=[m for m in bpy.data.materials if m.name.startswith('w_coat') and not m.name.startswith('w_coat_in')][0]
    amat=[m for m in bpy.data.materials if m.name.startswith('w_alloy')][0]
    if old: bpy.data.objects.remove(old)
    CUPZ=float(os.environ.get('CUP','0.045'))
    z0=nb.z-0.05; z1=zc+CUPZ
    band=[p for p in W if zc-0.01<p.z<zc+float(os.environ.get('BANDZ','0.012'))]
    ncx=0.0; cy=sum(p.y for p in band)/len(band)
    U=48; RA=[0.0]*U
    for p in band:
        an=math.atan2(p.y-cy,p.x-ncx); k=int(((an+2*math.pi)%(2*math.pi))/(2*math.pi)*U)%U
        RA[k]=max(RA[k],math.hypot(p.x-ncx,p.y-cy))
    for it in range(4): RA=[max(RA[i],(RA[i-1]+RA[(i+1)%U])/2) for i in range(U)]
    RMAX=float(os.environ.get('RMAX','0.072')); RA=[min(r,RMAX) for r in RA]
    tr=bpy.data.objects.get('trims')
    if tr:   # 옛 깃 테두리 고리 지우기
        bm2=bmesh.new(); bm2.from_mesh(tr.data); M2=tr.matrix_world
        dv=[v for v in bm2.verts if (M2@v.co).z>nb.z-0.03 and abs((M2@v.co).x)<0.13]
        bmesh.ops.delete(bm2,geom=dv,context='VERTS'); bm2.to_mesh(tr.data); bm2.free()
    print('collar radii',[round(r,3) for r in RA[::6]])
    rx=1.0; ry=1.0
    bm=bmesh.new(); U,V=48,8; g=[]
    for j in range(V+1):
        t=j/V; zz=z0+(z1-z0)*t; ex=0.035*(1-t)**2+0.004*t   # 아래는 어깨로 퍼지고 위는 목에 붙음
        row=[]
        for i in range(U):
            an=2*math.pi*(i+0.5)/U; r=RA[i]+0.012+ex
            row.append(bm.verts.new((ncx+r*math.cos(an),cy+r*math.sin(an),zz)))
        g.append(row)
    for j in range(V):
        for i in range(U): bm.faces.new((g[j][i],g[j][(i+1)%U],g[j+1][(i+1)%U],g[j+1][i]))
    bm.normal_update()
    if sum(f.normal.dot(Vector((f.calc_center_median().x-ncx,f.calc_center_median().y-cy,0))) for f in bm.faces)<0: bmesh.ops.reverse_faces(bm,faces=bm.faces[:])
    cme=bpy.data.meshes.new('collar2'); bm.to_mesh(cme); bm.free(); col=bpy.data.objects.new('collar2',cme); sc.collection.objects.link(col)
    cme.materials.append(cmat)
    for p in cme.polygons: p.use_smooth=True
    so=col.modifiers.new('t','SOLIDIFY'); so.thickness=0.005; so.offset=1
    sd=col.modifiers.new('s','SUBSURF'); sd.levels=1; sd.render_levels=2
    cd=bpy.data.curves.new('ctrim','CURVE'); cd.dimensions='3D'; cd.bevel_depth=0.003; cd.bevel_resolution=2
    sp=cd.splines.new('POLY'); sp.points.add(U-1); sp.use_cyclic_u=True
    for i in range(U):
        an=2*math.pi*(i+0.5)/U; r=RA[i]+0.012+0.004+0.005; sp.points[i].co=(ncx+r*math.cos(an),cy+r*math.sin(an),z1-0.006,1)
    tro=bpy.data.objects.new('ctrim',cd); sc.collection.objects.link(tro); cd.materials.append(amat)
    # 머리 색: 검은 머리에 차가운 윤기
    for m in bpy.data.materials:
        if m.node_tree:
            for n in m.node_tree.nodes:
                if n.type in ('BSDF_HAIR_PRINCIPLED',):
                    try:
                        n.inputs['Melanin'].default_value=float(os.environ.get('HMEL','0.93')); n.inputs['Melanin Redness'].default_value=float(os.environ.get('HRED','0.12'))
                    except Exception as ex: print('hair',ex)
    # 무대
    sc.view_settings.view_transform=os.environ.get('VT','AgX')
    w=sc.world; w.node_tree.nodes['Background'].inputs[0].default_value=(0.012,0.012,0.015,1); w.node_tree.nodes['Background'].inputs[1].default_value=1.0
    for o in list(bpy.data.objects):
        if o.type=='LIGHT': bpy.data.objects.remove(o)
    def L(name,loc,e,col,size,tgt=(0,0,1.3)):
        l=bpy.data.lights.new(name,'AREA'); l.energy=e; l.color=col; l.size=size; o=bpy.data.objects.new(name,l); sc.collection.objects.link(o); o.location=loc
        o.rotation_euler=(Vector(tgt)-Vector(loc)).to_track_quat('-Z','Y').to_euler()
    K=float(os.environ.get('LK','1.0'))
    L('key',(-1.8,-2.4,2.6),420*K,(1.0,0.92,0.82),1.8)
    L('fill',(2.2,-2.0,1.5),110*K,(0.75,0.8,1.0),3.0)
    L('rim_l',(-1.5,2.0,2.2),140*K,(0.95,0.9,0.85),1.0)
    L('rim_r',(1.6,1.9,1.9),130*K,(0.75,0.82,1.0),1.0)
    L('face',(0.4,-1.3,1.85),25*K,(1.0,0.95,0.9),0.8,(0,0,1.75))
    bpy.ops.mesh.primitive_plane_add(size=10); fl=bpy.context.active_object
    fm=bpy.data.materials.new('floor'); fm.use_nodes=True; fb=fm.node_tree.nodes['Principled BSDF']; fb.inputs['Base Color'].default_value=(0.02,0.02,0.02,1); fb.inputs['Roughness'].default_value=0.6; fl.data.materials.append(fm)
    cam=bpy.data.cameras.new('c'); co=bpy.data.objects.new('c',cam); sc.collection.objects.link(co); sc.camera=co
    ez=we.z
    shots=[('full',(720,1080),60,(4.4*math.sin(math.radians(28)),-4.4*math.cos(math.radians(28)),1.15),(0,0,0.98)),
           ('back',(720,1080),60,(4.4*math.sin(math.radians(160)),-4.4*math.cos(math.radians(160)),1.15),(0,0,0.98)),
           ('bust',(900,1100),70,(0.5,-2.1,ez),(0,0,ez-0.32)),
           ('face',(900,1000),85,(0.28,-0.95,ez+0.02),(0,we.y,ez-0.04))]
    only=os.environ.get('SHOTS')
    for tag,res,lens,loc,tgt in shots:
        if only and tag not in only.split(','): continue
        sc.render.resolution_x,sc.render.resolution_y=res; cam.lens=lens
        co.location=loc; co.rotation_euler=(Vector(tgt)-Vector(loc)).to_track_quat('-Z','Y').to_euler()
        sc.render.filepath=f'{out}_{tag}.png'; bpy.ops.render.render(write_still=True)
