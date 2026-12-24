import bpy, sys, numpy as np, json
a=sys.argv[sys.argv.index('--')+1:]; bpy.ops.wm.open_mainfile(filepath=a[0])
h=bpy.data.objects['FaceMesh_hb']
for m in list(h.modifiers):
    if m.type=='MULTIRES':
        bpy.context.view_layer.objects.active=h; bpy.ops.object.modifier_apply(modifier=m.name)
scl=[o for o in bpy.data.objects if 'sclera' in o.name]
ez=np.mean([ (o.matrix_world@o.data.vertices[0].co).z*0+np.mean([(o.matrix_world@v.co).z for v in o.data.vertices]) for o in scl])
for o in bpy.data.objects:
    if o.type!='MESH': continue
    o.color=(0.8,0.62,0.52,1) if o==h else ((0.95,0.95,0.95,1) if 'sclera' in o.name else (0.08,0.05,0.04,1))
sc=bpy.context.scene; S=float(a[2]) if len(a)>2 else 0.30
cam=bpy.data.cameras.new('c'); cam.type='ORTHO'; cam.ortho_scale=S; co=bpy.data.objects.new('c',cam); sc.collection.objects.link(co)
co.location=(0,-1,ez-0.03); co.rotation_euler=(np.pi/2,0,0); sc.camera=co
sc.render.engine='BLENDER_WORKBENCH'; sc.render.resolution_x=sc.render.resolution_y=1024
sh=sc.display.shading; sh.light='STUDIO'; sh.color_type='OBJECT'; sh.show_cavity=True
sc.render.filepath=a[1]; bpy.ops.render.render(write_still=True)
json.dump({'S':S,'cz':float(ez-0.03)},open(a[1]+'.json','w'))
if len(a)>3: bpy.ops.wm.save_as_mainfile(filepath=a[3])
