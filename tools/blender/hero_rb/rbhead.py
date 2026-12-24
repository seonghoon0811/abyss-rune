# Rocketbox 사람 머리를 Cycles로 가까이 찍음 (앞·3/4)
import bpy,sys,glob,os,math
from mathutils import Vector
a=sys.argv[sys.argv.index('--')+1:]; n,out=a[0],a[1]; spp=int(a[2]) if len(a)>2 else 32
R='/tmp/rb/rbx/Assets/Avatars/Adults/'+n
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=f'{R}/Export/{n}.fbx')
if os.environ.get('HOOK'): exec(open(os.environ['HOOK']).read())
exec(open('/tmp/rb/rbmat.py').read())
meshes=[o for o in bpy.data.objects if o.type=='MESH']
import numpy as np
V=np.concatenate([np.array([o.matrix_world@v.co for v in o.data.vertices]) for o in meshes]); top=V[:,2].max(); H=top-V[:,2].min()
print('H',H,'top',top)
hv=V[V[:,2]>top-0.25]; C=Vector((float(np.median(hv[:,0])),float(np.median(hv[:,1])),top-0.12))
sc=bpy.context.scene; sc.render.engine='CYCLES'; sc.cycles.samples=spp; sc.cycles.use_denoising=True
sc.render.resolution_x=600; sc.render.resolution_y=700; sc.render.film_transparent=True
sc.view_settings.view_transform='Khronos PBR Neutral'
w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(0.32,0.33,0.35,1); w.node_tree.nodes['Background'].inputs[1].default_value=0.5
fy=float(np.median(hv[:,1])); front=-1 if hv[:,1].min()<fy-0.05 and abs(hv[:,1].min()-fy)>abs(hv[:,1].max()-fy) else 1
def light(nm_,loc,e,s=0.5):
    L=bpy.data.lights.new(nm_,'AREA'); L.energy=e; L.size=s; o=bpy.data.objects.new(nm_,L); sc.collection.objects.link(o); o.location=C+Vector(loc); o.rotation_euler=(C-o.location).to_track_quat('-Z','Y').to_euler()
light('key',(-0.9,-1.2*1,0.9),70); light('fill',(1.0,-0.9,0.2),22,1.0); light('rim',(0.6,1.0,0.8),70,0.4)
cam=bpy.data.cameras.new('c'); cam.lens=85; co=bpy.data.objects.new('c',cam); sc.collection.objects.link(co); sc.camera=co
import json
json.dump(dict(C=list(C),D=0.95,lens=85,sensor=36,rx=600,ry=700),open(out+'_cam.json','w'))  # CAMJSON
for nm_,ang in (('front',0),('34',35)):
    r=math.radians(ang); co.location=C+Vector((math.sin(r)*0.95,-math.cos(r)*0.95,0.0)); co.rotation_euler=(C-co.location).to_track_quat('-Z','Y').to_euler()
    sc.render.filepath=f'{out}_{nm_}.png'; bpy.ops.render.render(write_still=True)
