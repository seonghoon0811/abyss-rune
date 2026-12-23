"""파수꾼 블렌더 판 → 게임용: 갑옷 한 덩어리 + 아틀라스(색·거칠기·노멀) 굽기, 몸 옷 재질도 원래 UV에 굽기, glb 내보내기.
args: in.blend out.glb [RES=2048] [S=16]"""
import bpy, bmesh, sys, os
args=sys.argv[sys.argv.index('--')+1:]; IN,OUT=args[0],args[1]
kv=dict(a.split('=') for a in args[2:]); RES=int(kv.get('RES',2048)); TD=os.path.dirname(OUT)+'/tex/'; os.makedirs(TD,exist_ok=True)
bpy.ops.wm.open_mainfile(filepath=IN)
sc=bpy.context.scene; sc.render.engine='CYCLES'; sc.cycles.samples=int(kv.get('S',16)); sc.cycles.device='CPU'
arm=[o for o in bpy.data.objects if o.type=='ARMATURE'][0]
body=bpy.data.objects['Hero_Baldric']
for o in list(bpy.data.objects):
    if o.type in ('LIGHT','CAMERA') or o.name.startswith('Plane'): bpy.data.objects.remove(o)
arm.data.pose_position='REST'; bpy.context.view_layer.update()
armor=[o for o in bpy.data.objects if o.type=='MESH' and o is not body]
dg=bpy.context.evaluated_depsgraph_get()
# 모디파이어(두께·모서리) 적용, 뼈 모디파이어는 남김
for o in armor:
    am=[m for m in o.modifiers if m.type=='ARMATURE']
    for m in am: m.show_viewport=False
    bpy.context.view_layer.update(); dg=bpy.context.evaluated_depsgraph_get()
    me=bpy.data.meshes.new_from_object(o.evaluated_get(dg),preserve_all_data_layers=True,depsgraph=dg)
    for m in list(o.modifiers):
        if m.type!='ARMATURE': o.modifiers.remove(m)
    o.data=me
    for m in am: m.show_viewport=True
bpy.ops.object.select_all(action='DESELECT')
for o in armor: o.select_set(True)
bpy.context.view_layer.objects.active=armor[0]; bpy.ops.object.join(); A=bpy.context.active_object; A.name='warden_armor'
# 같은 이름 아닌 재질 정리
print('armor tris',sum(len(p.vertices)-2 for p in A.data.polygons),'mats',[m.name for m in A.data.materials])
# 고해상 사본에서 구워 줄인 판에 옮김
HI=A.copy(); HI.data=A.data.copy(); HI.name='armor_hi'; sc.collection.objects.link(HI)
for m in [m for m in HI.modifiers if m.type=='ARMATURE']: HI.modifiers.remove(m)
dm=A.modifiers.new('dec','DECIMATE'); dm.ratio=float(kv.get('DEC',1.0)); dm.use_collapse_triangulate=True
with bpy.context.temp_override(object=A,active_object=A): bpy.ops.object.modifier_move_to_index(modifier='dec',index=0)
with bpy.context.temp_override(object=A,active_object=A): bpy.ops.object.modifier_apply(modifier='dec')
print('armor low tris',sum(len(p.vertices)-2 for p in A.data.polygons))
# 아틀라스 UV
uv=A.data.uv_layers.new(name='BAKE'); A.data.uv_layers.active=uv
RIM=[i for i,m in enumerate(A.data.materials) if m.name=='w_rim']
for p in A.data.polygons: p.select=p.material_index not in RIM
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_mode(type='FACE')
bpy.ops.uv.smart_project(angle_limit=1.2,island_margin=0.003,area_weight=0.0,scale_to_bounds=False)
bpy.ops.uv.pack_islands(margin=0.003,rotate=True)
bpy.ops.object.mode_set(mode='OBJECT')
for p in A.data.polygons:
    if p.material_index in RIM:
        for li in p.loop_indices: A.data.uv_layers['BAKE'].data[li].uv=(0.999,0.999)
bpy.ops.object.mode_set(mode='EDIT')
bpy.ops.object.mode_set(mode='OBJECT')
def target(obj,name,res,uvname,noncolor=False):
    im=bpy.data.images.new(name,res,res,alpha=False,float_buffer=False); 
    if noncolor: im.colorspace_settings.name='Non-Color'
    for m in obj.data.materials:
        nt=m.node_tree
        for n in [n for n in nt.nodes if n.name=='BAKE_T']: nt.nodes.remove(n)
        t=nt.nodes.new('ShaderNodeTexImage'); t.name='BAKE_T'; t.image=im
        u=nt.nodes.new('ShaderNodeUVMap'); u.uv_map=uvname; nt.links.new(u.outputs[0],t.inputs['Vector'])
        nt.nodes.active=t
    return im
def do_bake(obj,kind,name,res,uvname,noncolor=False):
    im=target(obj,name,res,uvname,noncolor)
    bpy.ops.object.select_all(action='DESELECT')
    if obj is A and float(kv.get('DEC',1.0))<1.0:
        HI.select_set(True); sc.render.bake.use_selected_to_active=True; sc.render.bake.cage_extrusion=0.012; sc.render.bake.max_ray_distance=0.03
    else: sc.render.bake.use_selected_to_active=False
    obj.select_set(True); bpy.context.view_layer.objects.active=obj
    if kind=='DIFFUSE':
        sc.render.bake.use_pass_direct=False; sc.render.bake.use_pass_indirect=False; sc.render.bake.use_pass_color=True
    sc.render.bake.margin=8
    bpy.ops.object.bake(type=kind,uv_layer=uvname)
    im.filepath_raw=TD+name+'.png'; im.file_format='PNG'; im.save(); return im
# 금속은 DIFFUSE 굽기에서 바탕색이 나오도록 잠시 metallic 0
def set_metal(obj,val):
    for m in obj.data.materials:
        for n in m.node_tree.nodes:
            if n.type=='BSDF_PRINCIPLED' and m.get('metal',None) is None: m['metal']=n.inputs['Metallic'].default_value
            if n.type=='BSDF_PRINCIPLED': n.inputs['Metallic'].default_value=val if val is not None else m['metal']
set_metal(HI,0.0)
col=do_bake(A,'DIFFUSE','warden_col',RES,'BAKE')
set_metal(HI,None)
rgh=do_bake(A,'ROUGHNESS','warden_rgh',RES,'BAKE',True)
nor=do_bake(A,'NORMAL','warden_nor',RES,'BAKE',True)
# 몸 옷(튜닉 누빔·가죽 치마·바지·장화) 원래 UV에 굽기(재질마다 따로)
BUV=body.data.uv_layers.active.name
_wm={i for i,m in enumerate(body.data.materials) if m.name.startswith('w_')}
bpy.ops.object.select_all(action='DESELECT'); body.select_set(True); bpy.context.view_layer.objects.active=body
for p in body.data.polygons: p.select=p.material_index in _wm
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_mode(type='FACE')
bpy.ops.uv.smart_project(angle_limit=1.15,island_margin=0.004,area_weight=0.0,scale_to_bounds=False)
bpy.ops.uv.pack_islands(margin=0.004,rotate=True)
bpy.ops.object.mode_set(mode='OBJECT')
body_bakes={}
for i,m in enumerate(body.data.materials):
    if not m.name.startswith('w_'): continue
    # 이 재질만 굽게: 다른 재질 슬롯은 잠시 비활성 이미지 없음 → 굽기는 활성 이미지 노드 있는 재질만 필요하므로 전부에 target
    pass
skin_like={m.name for m in body.data.materials if not m.name.startswith('w_')}
for m in [m for m in body.data.materials if m.name.startswith('w_')]:
    # 다른 w_ 재질과 피부엔 버리는 이미지, 이 재질만 진짜 이미지
    keep={}
    junk=bpy.data.images.new('junk',8,8)
    for mm in body.data.materials:
        nt=mm.node_tree
        for n in [n for n in nt.nodes if n.name=='BAKE_T']: nt.nodes.remove(n)
        t=nt.nodes.new('ShaderNodeTexImage'); t.name='BAKE_T'; nt.nodes.active=t
        t.image=junk
    nm_='body_'+m.name
    res=1024
    for kind,suf,nc in (('DIFFUSE','col',False),('ROUGHNESS','rgh',True),('NORMAL','nor',True)):
        im=bpy.data.images.new(nm_+'_'+suf,res,res,alpha=False)
        if nc: im.colorspace_settings.name='Non-Color'
        m.node_tree.nodes['BAKE_T'].image=im
        bpy.ops.object.select_all(action='DESELECT'); sc.render.bake.use_selected_to_active=False; body.select_set(True); bpy.context.view_layer.objects.active=body
        if kind=='DIFFUSE': sc.render.bake.use_pass_direct=False; sc.render.bake.use_pass_indirect=False; sc.render.bake.use_pass_color=True
        bpy.ops.object.bake(type=kind,uv_layer=BUV)
        im.filepath_raw=TD+im.name+'.png'; im.file_format='PNG'; im.save()
        body_bakes.setdefault(m.name,{})[suf]=im
# 게임용 단순 재질로 바꿈
def simple(name,col,rgh,nor,metal):
    m=bpy.data.materials.new(name); m.use_nodes=True; nt=m.node_tree; b=nt.nodes['Principled BSDF']
    c=nt.nodes.new('ShaderNodeTexImage'); c.image=col; nt.links.new(c.outputs[0],b.inputs['Base Color'])
    r=nt.nodes.new('ShaderNodeTexImage'); r.image=rgh; nt.links.new(r.outputs[0],b.inputs['Roughness'])
    n=nt.nodes.new('ShaderNodeTexImage'); n.image=nor; nm=nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(n.outputs[0],nm.inputs['Color']); nt.links.new(nm.outputs[0],b.inputs['Normal'])
    b.inputs['Metallic'].default_value=metal; return m
MM=simple('warden_metal',col,rgh,nor,1.0); ML=simple('warden_leather',col,rgh,nor,0.0)
MT=bpy.data.materials.new('warden_trim'); MT.use_nodes=True; _b=MT.node_tree.nodes['Principled BSDF']
_b.inputs['Base Color'].default_value=(0.28,0.25,0.21,1); _b.inputs['Metallic'].default_value=1.0; _b.inputs['Roughness'].default_value=0.3
for i,m in enumerate(A.data.materials):
    A.data.materials[i]=MT if i in RIM else (MM if HI.data.materials[i].get('metal',0)>0.5 else ML)
for i,m in enumerate(body.data.materials):
    if m.name in body_bakes:
        bb=body_bakes[m.name]; body.data.materials[i]=simple('warden_'+m.name[2:],bb['col'],bb['rgh'],bb['nor'],0.0)
# BAKE UV만 남김
for l in [l for l in A.data.uv_layers if l.name!='BAKE']: A.data.uv_layers.remove(l)
bpy.data.objects.remove(HI)
arm.data.pose_position='POSE'
bpy.ops.object.select_all(action='DESELECT')
for o in (arm,body,A): o.select_set(True)
bpy.ops.export_scene.gltf(filepath=OUT,use_selection=True,export_format='GLB',export_animations=True,export_image_format='JPEG',export_jpeg_quality=90)
print('tris body',sum(len(p.vertices)-2 for p in body.data.polygons),'armor',sum(len(p.vertices)-2 for p in A.data.polygons))
bpy.ops.wm.save_as_mainfile(filepath=OUT.replace('.glb','_baked.blend'))
print('DONE')
