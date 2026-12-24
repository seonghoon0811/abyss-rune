import bpy,sys,math
from mathutils import Vector
a=sys.argv[sys.argv.index('--')+1:]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=a[0])
for o in bpy.data.objects:
    if o.name.startswith('Icosphere'): o.hide_render=True
sc=bpy.context.scene; sc.render.engine='BLENDER_EEVEE' if 'BLENDER_EEVEE' in [e.identifier for e in sc.render.bl_rna.properties['engine'].enum_items] else 'CYCLES'
sc.render.engine='CYCLES'; sc.cycles.samples=16; sc.cycles.use_denoising=True; sc.render.film_transparent=True
w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[1].default_value=1.0
C=Vector((0,0,float(a[2]))); D=float(a[3])
L=bpy.data.lights.new('k','SUN'); L.energy=3; lo=bpy.data.objects.new('k',L); sc.collection.objects.link(lo); lo.rotation_euler=(math.radians(50),0,math.radians(-30))
cam=bpy.data.cameras.new('c'); cam.lens=85; co=bpy.data.objects.new('c',cam); sc.collection.objects.link(co); sc.camera=co
sc.render.resolution_x=500; sc.render.resolution_y=600
for nm,ang in (('front',0),('34',35)):
    r=math.radians(ang); co.location=C+Vector((math.sin(r)*D,-math.cos(r)*D,0)); co.rotation_euler=(C-co.location).to_track_quat('-Z','Y').to_euler()
    sc.render.filepath=f'{a[1]}_{nm}.png'; bpy.ops.render.render(write_still=True)
