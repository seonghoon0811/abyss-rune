# 정면 그림을 얼굴 UV 질감으로 굽기. args: in.blend proj.png mask.png base_skin.png out.png [S cz]
import bpy, sys, json, numpy as np
a=sys.argv[sys.argv.index('--')+1:]; src,pj,mk,base,out=a[:5]; J=json.load(open(a[5])); S=J['S']; cz=J['cz']
bpy.ops.wm.open_mainfile(filepath=src)
face=[o for o in bpy.data.objects if o.type=='MESH' and o.name.startswith('FaceMesh')][0]
for o in list(bpy.data.objects):
    if o.type=='MESH' and o is not face: bpy.data.objects.remove(o)
import bmesh
names=[m.name for m in face.data.materials]
bm=bmesh.new(); bm.from_mesh(face.data)
bmesh.ops.delete(bm,geom=[f for f in bm.faces if not names[f.material_index].startswith('head_shader')],context='FACES'); bm.to_mesh(face.data); bm.free()
face.data.materials.clear()
uv=face.data.uv_layers['DiffuseUV']; face.data.uv_layers.active=uv
for l in face.data.uv_layers: l.active_render=(l.name=='DiffuseUV')
m=bpy.data.materials.new('bake'); m.use_nodes=True; nt=m.node_tree; nt.nodes.clear(); face.data.materials.append(m)
o=nt.nodes.new('ShaderNodeOutputMaterial'); em=nt.nodes.new('ShaderNodeEmission'); nt.links.new(em.outputs[0],o.inputs[0])
geo=nt.nodes.new('ShaderNodeNewGeometry'); sx=nt.nodes.new('ShaderNodeSeparateXYZ'); nt.links.new(geo.outputs['Position'],sx.inputs[0])
def math(op,a_,b_):
    n_=nt.nodes.new('ShaderNodeMath'); n_.operation=op
    for i,v in enumerate((a_,b_)):
        if isinstance(v,(int,float)): n_.inputs[i].default_value=v
        else: nt.links.new(v,n_.inputs[i])
    return n_.outputs[0]
u=math('ADD',math('DIVIDE',sx.outputs[0],S),0.5)
v=math('SUBTRACT',0.5,math('DIVIDE',math('SUBTRACT',cz,sx.outputs[2]),S))
cv=nt.nodes.new('ShaderNodeCombineXYZ'); nt.links.new(u,cv.inputs[0]); nt.links.new(v,cv.inputs[1])
ti=nt.nodes.new('ShaderNodeTexImage'); ti.image=bpy.data.images.load(pj); ti.extension='EXTEND'; nt.links.new(cv.outputs[0],ti.inputs[0])
tm=nt.nodes.new('ShaderNodeTexImage'); tm.image=bpy.data.images.load(mk); tm.image.colorspace_settings.name='Non-Color'; tm.extension='CLIP'; nt.links.new(cv.outputs[0],tm.inputs[0])
# 정면을 보는 정도
dt=nt.nodes.new('ShaderNodeVectorMath'); dt.operation='DOT_PRODUCT'; nt.links.new(geo.outputs['Normal'],dt.inputs[0]); dt.inputs[1].default_value=(0,-1,0)
fr=nt.nodes.new('ShaderNodeMapRange'); fr.inputs[1].default_value=0.25; fr.inputs[2].default_value=0.6; nt.links.new(dt.outputs['Value'],fr.inputs[0])
k=math('MULTIPLY',fr.outputs[0],tm.outputs[0])
uvn=nt.nodes.new('ShaderNodeUVMap'); uvn.uv_map='DiffuseUV'
tb=nt.nodes.new('ShaderNodeTexImage'); tb.image=bpy.data.images.load(base); nt.links.new(uvn.outputs[0],tb.inputs[0])
mx=nt.nodes.new('ShaderNodeMix'); mx.data_type='RGBA'; nt.links.new(k,mx.inputs[0]); nt.links.new(tb.outputs[0],mx.inputs[6]); nt.links.new(ti.outputs[0],mx.inputs[7]); nt.links.new(mx.outputs[2],em.inputs[0])
R=2048; img=bpy.data.images.new('out',R,R); tgt=nt.nodes.new('ShaderNodeTexImage'); tgt.image=img; nt.nodes.active=tgt
sc=bpy.context.scene; sc.render.engine='CYCLES'; sc.cycles.samples=1; sc.cycles.device='CPU'
[ob.select_set(False) for ob in bpy.data.objects]; bpy.context.view_layer.objects.active=face; face.select_set(True)
sc.render.bake.margin=8
bpy.ops.object.bake(type='EMIT')
img.filepath_raw=out; img.file_format='PNG'; img.save(); print('BAKED',out)
