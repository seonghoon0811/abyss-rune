# w3rb 같은 장면을 Cycles로: 앞·3/4·뒤 전신, 얼굴 가까이 (재질은 장면 그대로)
import bpy,sys,math,os
from mathutils import Vector
a=sys.argv[sys.argv.index('--')+1:]; src,out=a[0],a[1]; spp=int(a[2]) if len(a)>2 else 24
bpy.ops.wm.open_mainfile(filepath=src)
sc=bpy.context.scene; sc.render.engine='CYCLES'; sc.cycles.samples=spp; sc.cycles.use_denoising=True; sc.render.film_transparent=True
sc.view_settings.view_transform='Khronos PBR Neutral'
w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(0.32,0.33,0.35,1); w.node_tree.nodes['Background'].inputs[1].default_value=0.5
body=bpy.data.objects.get('BodyMesh_9.001')
if body:
    M=bpy.data.materials.new('bskin'); M.use_nodes=True; M.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(0.75,0.55,0.45,1)
    for ob in [body]+[o for o in bpy.data.objects if o.name.startswith('FaceMesh_8') and o.type=='MESH']: ob.data.materials.clear(); ob.data.materials.append(M)
for o in bpy.data.objects:
    if o.type=='LIGHT': bpy.data.objects.remove(o)
def light(n,C,loc,e,s=0.5):
    L=bpy.data.lights.new(n,'AREA'); L.energy=e; L.size=s; o=bpy.data.objects.new(n,L); sc.collection.objects.link(o); o.location=C+Vector(loc); o.rotation_euler=(C-o.location).to_track_quat('-Z','Y').to_euler()
cam=bpy.data.cameras.new('c'); cam.lens=85; co=bpy.data.objects.new('c',cam); sc.collection.objects.link(co); sc.camera=co
for tag,C,D,K,views,rx,ry in (('full',Vector((0,0,1.0)),6.0,4.0,(('front',0),('34',35),('back',180)),700,1100),('face',Vector((0,-0.02,1.80)),1.0,0.9,(('front',0),('34',35)),600,700)):
    for L_ in [o for o in bpy.data.objects if o.type=='LIGHT']: bpy.data.objects.remove(L_)
    light('key',C,(-0.9*D/1.2,-1.2*D/1.2,0.9*D/1.2),80*K*D/2); light('fill',C,(1.0*D/1.2,-0.9*D/1.2,0.2),20*K*D/2,1.0); light('rim',C,(0.6*D/1.2,1.0*D/1.2,0.8*D/1.2),70*K*D/2,0.4)
    sc.render.resolution_x=rx; sc.render.resolution_y=ry
    for nm,ang in views:
        r=math.radians(ang); co.location=C+Vector((math.sin(r)*D,-math.cos(r)*D,0.0)); co.rotation_euler=(C-co.location).to_track_quat('-Z','Y').to_euler()
        sc.render.filepath=f'{out}_{tag}_{nm}.png'; bpy.ops.render.render(write_still=True)
