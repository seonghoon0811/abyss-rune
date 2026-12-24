# 후보 머리를 손대지 않고(모델에 든 설정만) 같은 회색 점토·같은 빛·같은 각도로 찍음
#   bpy -I clay.py -- 종류(vit|reom) 출력앞 [morph=값,...]
import bpy, sys, numpy as np, math
from mathutils import Vector
a=sys.argv[sys.argv.index('--')+1:]; kind,out=a[0],a[1]; mor=dict((k,float(v)) for k,v in (x.split('=') for x in a[2].split(','))) if len(a)>2 and a[2] else {}
bpy.ops.wm.read_factory_settings(use_empty=True)
R={'vit':'/tmp/cand/vit','reom':'/tmp/cand/reom'}[kind]
V=np.load(R+'/morphs/L1/Default.npy').astype(np.float64)
for k,w in mor.items():
    z=np.load(f'{R}/morphs/L2/{k}.npz'); V[z['idx']]+=z['delta']*w
np.save(out+'_V.npy',V)
if kind=='vit':
    F=[list(dict.fromkeys(f.tolist())) for f in np.load(R+'/faces.npy')]
    me=bpy.data.meshes.new('h'); me.from_pydata(V.tolist(),[],[f for f in F if len(f)>=3]); o=bpy.data.objects.new('h',me); bpy.context.scene.collection.objects.link(o); sub=1
else:
    with bpy.data.libraries.load(R+'/char.blend') as (src,dst): dst.objects=[n for n in src.objects if n=='cm_reom']
    o=dst.objects[0]; bpy.context.scene.collection.objects.link(o); o.data=o.data.copy()
    for m in list(o.modifiers): o.modifiers.remove(m)
    if o.data.shape_keys: o.shape_key_clear()
    for i,v in enumerate(o.data.vertices): v.co=Vector(V[i])
    o.matrix_world=__import__('mathutils').Matrix.Identity(4); sub=2
for p in o.data.polygons: p.use_smooth=True
md=o.modifiers.new('s','SUBSURF'); md.levels=sub; md.render_levels=sub
# 앞쪽 = 코끝이 있는 쪽(±y), 머리 높이
H=V[:,2].max(); hv=V[V[:,2]>H-0.26]
fy=-1  # 두 모델 다 얼굴이 -y
band=V[(V[:,2]>H-0.17)&(V[:,2]<H-0.07)&(np.abs(V[:,0])<0.02)]
nose=band[np.argmin(band[:,1])]; c=Vector((0.0,float(nose[1])-fy*0.085,float(nose[2])+0.015))
print('KIND',kind,'H',round(H,3),'front',fy,'nose',nose.round(3))
sc=bpy.context.scene; sc.render.engine='BLENDER_WORKBENCH'; sc.display.shading.light='STUDIO'; sc.display.shading.color_type='SINGLE'
sc.display.shading.single_color=(0.72,0.66,0.6); sc.display.shading.show_cavity=False; sc.display.shading.show_specular_highlight=True
sc.render.resolution_x=600; sc.render.resolution_y=700; sc.render.film_transparent=False; sc.view_settings.view_transform='Standard'
w=bpy.data.worlds.new('w'); sc.world=w; w.color=(0.47,0.48,0.5)
cam=bpy.data.cameras.new('c'); cam.lens=85; cam.sensor_fit='VERTICAL'; cam.sensor_height=24; co=bpy.data.objects.new('c',cam); sc.collection.objects.link(co); sc.camera=co
import os
for nm,ang in ((('front',0),) if os.environ.get('FRONTONLY') else (('front',0),('34',35))):
    D=1.05; t=math.radians(ang)
    co.location=c+Vector((math.sin(t)*D, fy*math.cos(t)*D, 0.0))
    d=c-co.location; co.rotation_euler=d.to_track_quat('-Z','Y').to_euler()
    sc.render.filepath=f'{out}_{nm}.png'; bpy.ops.render.render(write_still=True)
print('CLAY OK')
