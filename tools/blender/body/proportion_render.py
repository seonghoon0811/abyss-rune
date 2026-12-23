import bpy, sys, math, json
from mathutils import Vector
args=sys.argv[sys.argv.index('--')+1:]
glb,out=args[0],args[1]; P=json.loads(args[2]) if len(args)>2 else {}
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=glb)
arm=[o for o in bpy.data.objects if o.type=='ARMATURE'][0]
for o in list(bpy.data.objects):
    if o.type=='MESH' and len(o.data.vertices)<100: bpy.data.objects.remove(o)
# stop any animation, rest pose
arm.animation_data_clear() if arm.animation_data else None
for pb in arm.pose.bones: pb.matrix_basis.identity()
# --- proportion edits: P = {bone: [sx,sy,sz]} in pose space (scale bone + children)
bpy.context.view_layer.update()
for b in arm.data.bones:
    if P.get('scale'): b.inherit_scale='NONE'
for b,s in P.get('scale',{}).items():
    pb=arm.pose.bones.get(b)
    if pb: pb.scale=Vector(s)
bpy.context.view_layer.update()
for b,dz in P.get('lift',{}).items():
    pb=arm.pose.bones[b]; M=pb.matrix.copy(); M.translation.z+=dz; pb.matrix=M
    bpy.context.view_layer.update()
for b,t in P.get('move',{}).items():   # local translation (bone space)
    pb=arm.pose.bones.get(b)
    if pb: pb.location=Vector(t)
for b in arm.pose.bones:
    if b.name in P.get('noinherit',[]): arm.data.bones[b.name].inherit_scale='NONE'
# A-pose arms down ~ 55deg for readability
ang=P.get('arm_down',55)
for side,sg in (('l',1),('r',-1)):
    pb=arm.pose.bones.get('upperarm_'+side)
    if pb:
        pb.rotation_mode='XYZ'
        # rotate in armature space around Y (front axis) via matrix
        bpy.context.view_layer.update()
        M=pb.matrix.copy(); piv=M.translation.copy()
        from mathutils import Matrix
        R=Matrix.Rotation(math.radians(ang*sg),4,'Y')
        newM=Matrix.Translation(piv)@R@Matrix.Translation(-piv)@M
        pb.matrix=newM
bpy.context.view_layer.update()
dg=bpy.context.evaluated_depsgraph_get()
me=[o for o in bpy.data.objects if o.type=='MESH'][0]
ev=me.evaluated_get(dg); m=ev.to_mesh()
import collections
zz=collections.defaultdict(list)
for p in m.polygons:
    nm=me.data.materials[p.material_index].name
    for vi in p.vertices: zz[nm].append((me.matrix_world@m.vertices[vi].co))
face=[k for k in zz if 'face' in k][0]
crown=max(v.z for v in zz[face]); eyes=sum(v.z for v in zz['hero_eyes'])/len(zz['hero_eyes'])
chin=eyes-(crown-eyes)
allv=[v for L in zz.values() for v in L]
top=max(v.z for v in allv)
hip=(arm.matrix_world@arm.pose.bones['thigh_l'].head).z
shw=max(abs(v.x) for v in allv if 1.25<v.z<chin-0.02 and abs(v.x)<0.35)
st=dict(crown=crown,chin=chin,head=crown-chin,top=top,hip=hip,heads=crown/(crown-chin),leg=hip/crown,
 neck=(arm.matrix_world@arm.pose.bones['Head'].head).z-(arm.matrix_world@arm.pose.bones['neck_01'].head).z,
 shoulder=(arm.matrix_world@arm.pose.bones['upperarm_l'].head).x*2)
json.dump(st,open(out+'_stats.json','w')); print('STATS',st)
sc=bpy.context.scene
sc.render.engine='CYCLES'; sc.cycles.samples=int(P.get('samples',24)); sc.cycles.use_denoising=True
sc.render.resolution_x=int(P.get('w',520)); sc.render.resolution_y=int(P.get('h',1000))
sc.view_settings.view_transform='Khronos PBR Neutral'
sc.render.film_transparent=True
w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True
w.node_tree.nodes['Background'].inputs[0].default_value=(0.32,0.32,0.34,1); w.node_tree.nodes['Background'].inputs[1].default_value=0.6
def light(name,loc,energy,size=2):
    L=bpy.data.lights.new(name,'AREA'); L.energy=energy; L.size=size
    o=bpy.data.objects.new(name,L); sc.collection.objects.link(o); o.location=loc
    d=Vector((0,0,1.0))-Vector(loc); o.rotation_euler=d.to_track_quat('-Z','Y').to_euler()
light('key',(2.0,-3.0,2.6),600); light('fill',(-2.5,-2.0,1.4),220); light('rim',(0.5,3.0,2.5),400)
cam=bpy.data.cameras.new('c'); cam.type='ORTHO'; cam.ortho_scale=float(P.get('oscale',2.05))
co=bpy.data.objects.new('c',cam); sc.collection.objects.link(co); sc.camera=co
views=P.get('views',[0])
for v in views:
    el=math.radians(float(P.get('elev',0))); a=math.radians(v)
    co.location=(math.sin(a)*6*math.cos(el),-math.cos(a)*6*math.cos(el),0.93+6*math.sin(el)); co.rotation_euler=(math.pi/2-el,0,a)
    sc.render.filepath=f"{out}_{v}.png"; bpy.ops.render.render(write_still=True)
