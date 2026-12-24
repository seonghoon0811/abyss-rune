# 게임 파일(.blend)의 새 머리를 Cycles로 가까이: 앞·3/4
import bpy,sys,math,numpy as np
from mathutils import Vector
a=sys.argv[sys.argv.index('--')+1:]; src,out=a[0],a[1]
bpy.ops.wm.open_mainfile(filepath=src)
sc=bpy.context.scene; sc.render.engine='CYCLES'; sc.cycles.samples=48; sc.cycles.use_denoising=True; sc.render.film_transparent=False
sc.view_settings.view_transform='Khronos PBR Neutral' if 'Khronos PBR Neutral' in [i.identifier for i in sc.view_settings.bl_rna.properties['view_transform'].enum_items] else 'Standard'
w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(0.30,0.31,0.33,1); w.node_tree.nodes['Background'].inputs[1].default_value=0.6
ho=bpy.data.objects['Hero_RBHead']; dg=bpy.context.evaluated_depsgraph_get(); me=ho.evaluated_get(dg).to_mesh()
V=np.array([ho.matrix_world@v.co for v in me.vertices]); C=Vector((0,float(np.median(V[:,1])),float(V[:,2].max()-0.13)))
for o in [o for o in bpy.data.objects if o.type=='LIGHT']: bpy.data.objects.remove(o)
def light(n,loc,e,s=0.5):
    L=bpy.data.lights.new(n,'AREA'); L.energy=e; L.size=s; o=bpy.data.objects.new(n,L); sc.collection.objects.link(o); o.location=C+Vector(loc); o.rotation_euler=(C-o.location).to_track_quat('-Z','Y').to_euler()
light('key',(-0.7,-0.9,0.6),55); light('fill',(0.9,-0.7,0.1),16,1.0); light('rim',(0.5,0.8,0.6),45,0.4)
cam=bpy.data.cameras.new('c'); cam.lens=85; co=bpy.data.objects.new('c',cam); sc.collection.objects.link(co); sc.camera=co
sc.render.resolution_x=600; sc.render.resolution_y=700
for nm,ang in (('front',0),('34',35)):
    r=math.radians(ang); D=1.05; co.location=C+Vector((math.sin(r)*D,-math.cos(r)*D,0.02)); co.rotation_euler=(C-co.location).to_track_quat('-Z','Y').to_euler()
    sc.render.filepath=f'{out}_{nm}.png'; bpy.ops.render.render(write_still=True)
