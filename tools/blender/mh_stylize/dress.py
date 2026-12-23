import bpy, sys, numpy as np
from mathutils import kdtree
argv=sys.argv[sys.argv.index('--')+1:]
src,dst=argv[0],argv[1]; HAIR_RGB=(0.006,0.0055,0.006)
bpy.ops.wm.open_mainfile(filepath=src)
dz=np.load(src.replace('.blend','_disp.npz')); W=dz['W']; D=dz['D']
kd=kdtree.KDTree(len(W))
for i,p in enumerate(W): kd.insert(p,i)
kd.balance()
X='/tmp/sty/in/export/hero_m_extra/'
def imp(f):
    before=set(bpy.data.objects); bpy.ops.import_scene.fbx(filepath=X+f)
    return [o for o in bpy.data.objects if o not in before and o.type=='MESH']
def img(f): 
    i=bpy.data.images.load(X+f); i.colorspace_settings.name='Non-Color'; return i
def card_mat(name,atlas,base,tip,rough=0.35,LO=0.12,HI=0.55,UVN='UVMap',FLIP=False):
    m=bpy.data.materials.new(name); m.use_nodes=True; nt=m.node_tree; b=nt.nodes['Principled BSDF']
    t=nt.nodes.new('ShaderNodeTexImage'); t.image=img(atlas)
    uvn=nt.nodes.new('ShaderNodeUVMap'); uvn.uv_map=UVN
    if FLIP:
        mp=nt.nodes.new('ShaderNodeMapping'); mp.inputs['Location'].default_value[1]=1; mp.inputs['Scale'].default_value[1]=-1
        nt.links.new(uvn.outputs[0],mp.inputs[0]); nt.links.new(mp.outputs[0],t.inputs[0])
    else: nt.links.new(uvn.outputs[0],t.inputs[0])
    sp=nt.nodes.new('ShaderNodeSeparateColor'); nt.links.new(t.outputs['Color'],sp.inputs[0])
    # alpha from R (coverage), sharpened
    mr=nt.nodes.new('ShaderNodeMapRange'); mr.inputs[1].default_value=LO; mr.inputs[2].default_value=HI
    nt.links.new(sp.outputs[0],mr.inputs[0]); nt.links.new(mr.outputs[0],b.inputs['Alpha'])
    # root->tip color from G, variation from B
    mix=nt.nodes.new('ShaderNodeMix'); mix.data_type='RGBA'; mix.inputs[6].default_value=(*base,1); mix.inputs[7].default_value=(*tip,1)
    nt.links.new(sp.outputs[1],mix.inputs[0])
    hv=nt.nodes.new('ShaderNodeMix'); hv.data_type='RGBA'; hv.blend_type='MULTIPLY'; hv.inputs[0].default_value=0.35
    nt.links.new(mix.outputs[2],hv.inputs[6]); nt.links.new(sp.outputs[2],hv.inputs[7])
    nt.links.new(hv.outputs[2],b.inputs['Base Color'])
    b.inputs['Roughness'].default_value=rough
    b.inputs['Specular IOR Level'].default_value=0.25
    try: b.inputs['Coat Weight'].default_value=0.0
    except: pass
    m.blend_method='HASHED' if hasattr(m,'blend_method') else None
    return m
hm=card_mat('hair',"hair_cardsatlas_Attribute.png",HAIR_RGB,(0.035,0.03,0.03),0.55,0.01,0.2,'UVmap_0')
bm=card_mat('brow',"eyebrows_cardsatlas_Attribute.png",(0.018,0.014,0.012),(0.03,0.025,0.022),0.6,0.0,float(__import__('os').environ.get('BROW_HI','0.15')),'UVmap_0',True)
objs=[]
EYE_Z=float(dz['eye_z']) if 'eye_z' in dz else 1.706
HAIR_LIFT=0.006
HEL_K=0.985
sm=bpy.data.materials.new('scalp'); sm.use_nodes=True; sb=sm.node_tree.nodes['Principled BSDF']; sb.inputs['Base Color'].default_value=(0.004,0.0035,0.0035,1); sb.inputs['Roughness'].default_value=0.9; sb.inputs['Specular IOR Level'].default_value=0.05
for f,m in (('hair_cards_LOD0.fbx',hm),('eyebrows_cards_LOD0.fbx',bm),('hair_helmet_LOD5.fbx',None)):
    for o in imp(f):
        if m is None or o.name.startswith('UCX'): bpy.data.objects.remove(o); continue
        o.data.materials.clear(); o.data.materials.append(m); objs.append(o)
        me=o.data; n=len(me.vertices); co=np.empty(n*3); me.vertices.foreach_get('co',co); co=co.reshape(-1,3)
        M=np.array(o.matrix_world); Wp=(np.c_[co,np.ones(n)]@M.T)[:,:3]
        # align to (unstylized) head
        if f.startswith('hair'):
            top=W[W[:,2]>W[:,2].max()-0.06]
            t=np.array([0,(top[:,1].min()+top[:,1].max())/2-(Wp[:,1].min()+Wp[:,1].max())/2, W[:,2].max()+HAIR_LIFT-Wp[:,2].max()])
        else:
            ez=EYE_Z; band=W[(np.abs(W[:,2]-(ez+0.016))<0.004)&(np.abs(np.abs(W[:,0])-0.035)<0.01)]
            t=np.array([0,band[:,1].mean()+0.001-Wp[:,1].max(), ez+0.017-(Wp[:,2].min()+Wp[:,2].max())/2])
        Wp=Wp+t
        print(f,'shift',t.round(3),'bbox', Wp.min(0).round(3), Wp.max(0).round(3))
        add=np.zeros_like(Wp)
        for i,p in enumerate(Wp):
            res=kd.find_n(p,4); w=np.array([1/(r[2]+1e-4) for r in res]); idx=[r[1] for r in res]
            add[i]=(D[idx]*w[:,None]).sum(0)/w.sum()
        Wp2=Wp+add
        L=(np.c_[Wp2,np.ones(n)]@np.linalg.inv(M).T)[:,:3]; me.vertices.foreach_set('co',L.ravel()); me.update()
# straighten/thicken brows
import os as _os
_bs=float(_os.environ.get('BROW_STRAIGHT','0')); _bk=float(_os.environ.get('BROW_THICK','1'))
for _o in [o for o in objs if o.name.startswith('Eyebrows')]:
    _W=np.array([_o.matrix_world@v.co for v in _o.data.vertices]); _x=np.abs(_W[:,0]); _z=_W[:,2]
    _A=np.c_[_x**2,_x,np.ones_like(_x)]; _c=np.linalg.lstsq(_A,_z,rcond=None)[0]; _f=_A@_c
    _zc=_f.mean(); _W[:,2]=_z-_bs*(_f-_zc)
    _W[:,2]=_zc+(_W[:,2]-_zc)*1.0; _loc=_W[:,2]-(_f-_bs*(_f-_zc)); _W[:,2]=_W[:,2]+_loc*(_bk-1)
    _Mi=_o.matrix_world.inverted()
    for _i,_v in enumerate(_o.data.vertices): _v.co=_Mi@mathutils.Vector(_W[_i]) if False else _Mi@__import__('mathutils').Vector(_W[_i])
# densify: inner copy of hair cards
hair0=[o for o in objs if o.name.startswith('Hair')][0]
dup=hair0.copy(); dup.data=hair0.data.copy(); bpy.context.scene.collection.objects.link(dup)
import mathutils
hc=mathutils.Vector((0,(W[:,1].min()+W[:,1].max())/2*0+0.0,EYE_Z+0.02))
for v in dup.data.vertices:
    p=dup.matrix_world@v.co; q=hc+(p-hc)*0.985; v.co=dup.matrix_world.inverted()@q
objs.append(dup)
for _k in [float(x) for x in __import__('os').environ.get('HAIR_LAYERS','').split(',') if x]:
    d2=hair0.copy(); d2.data=hair0.data.copy(); bpy.context.scene.collection.objects.link(d2)
    for v in d2.data.vertices:
        p=d2.matrix_world@v.co; q=hc+(p-hc)*_k; v.co=d2.matrix_world.inverted()@q
    objs.append(d2)
for hel in [o for o in objs if 'Helmet' in o.name]:
    for v in hel.data.vertices:
        p=hel.matrix_world@v.co; q=hc+(p-hc)*HEL_K; v.co=hel.matrix_world.inverted()@q
    import bmesh
    bm_=bmesh.new(); bm_.from_mesh(hel.data)
    kill=[f for f in bm_.faces if (hel.matrix_world@f.calc_center_median()).z<EYE_Z+0.075 or (hel.matrix_world@f.calc_center_median()).y<-0.07]
    bmesh.ops.delete(bm_,geom=kill,context='FACES'); bm_.to_mesh(hel.data); bm_.free()
# drop floating sideburn cards (temple band, far from skin)
_face=[o for o in bpy.data.objects if o.type=='MESH' and o.name.startswith('FaceMesh')][0]
_fw=[_face.matrix_world@v.co for v in _face.data.vertices]
_kf=kdtree.KDTree(len(_fw))
for _i,_p in enumerate(_fw): _kf.insert(_p,_i)
_kf.balance()
import bmesh as _bmm
for _h in [o for o in objs if o.name.startswith('Hair')]:
    _b=_bmm.new(); _b.from_mesh(_h.data); _mw=_h.matrix_world; _kill=[]
    for _f in _b.faces:
        _c=_mw@_f.calc_center_median()
        if abs(_c.x)>0.055 and _c.z<EYE_Z+0.03 and (_kf.find(_c)[2]>float(__import__('os').environ.get('SIDE_GAP','0.012')) or (_c.y<float(__import__('os').environ.get('SIDE_Y','-9')) and _c.z<EYE_Z+0.015)): _kill.append(_f)
    _bmm.ops.delete(_b,geom=_kill,context='FACES'); _b.to_mesh(_h.data); _b.free(); print('sideburn drop',_h.name,len(_kill))
# scalp tint on head under hair
hair=[o for o in objs if o.name.startswith('Hair')][0]
hv=np.array([hair.matrix_world@v.co for v in hair.data.vertices])
kh=kdtree.KDTree(len(hv))
for i,p in enumerate(hv): kh.insert(p,i)
kh.balance()
face=[o for o in bpy.data.objects if o.type=='MESH' and o.name.startswith('FaceMesh')][0]
fw=[face.matrix_world@v.co for v in face.data.vertices]
sc=np.array([max(min(1.0,max(0.0,2.0*(1-kh.find(p)[2]/0.03)))*min(1.0,max(0.0,(p.z-(EYE_Z+0.045))/0.015)), min(1.0,max(0.0,(p.z-(EYE_Z+0.07))/0.01))*(1.0 if p.y>-0.085 else 0.0)) for p in fw])
a=face.data.color_attributes.new('scalp','FLOAT_COLOR','POINT'); c=np.repeat(sc[:,None],4,1); c[:,3]=1; a.data.foreach_set('color',c.ravel())
bpy.ops.wm.save_as_mainfile(filepath=dst)
print('dressed',[o.name for o in objs])
