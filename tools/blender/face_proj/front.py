# 정면 직교 렌더(랜드마크 찾기용). args: in.blend out.png
import bpy, sys, numpy as np, json
from mathutils import Vector
a=sys.argv[sys.argv.index('--')+1:]; bpy.ops.wm.open_mainfile(filepath=a[0])
face=[o for o in bpy.data.objects if o.type=='MESH' and o.name.startswith('FaceMesh')][0]
names=[m.name for m in face.data.materials]
W=[face.matrix_world@v.co for v in face.data.vertices]
mi=[p.material_index for p in face.data.polygons]
eye=[i for i,nm in enumerate(names) if nm.startswith('eyeLeft') or nm.startswith('eyeRight')]
ev=set(v for p in face.data.polygons if p.material_index in eye for v in p.vertices)
ez=sum(W[v].z for v in ev)/len(ev)
for o in bpy.data.objects:
    if o.type=='MESH' and o is not face: o.hide_render=True
# 안 보일 재질 지우기
hide=('saliva','eyeshell','eyeEdge','cartilage','LOD','HiLOD','eyelashes')
import bmesh
bm=bmesh.new(); bm.from_mesh(face.data)
bmesh.ops.delete(bm,geom=[f for f in bm.faces if any(h in names[f.material_index] for h in hide)],context='FACES'); bm.to_mesh(face.data); bm.free()
sc=bpy.context.scene; S=float(a[2]) if len(a)>2 else 0.26
cam=bpy.data.cameras.new('c'); cam.type='ORTHO'; cam.ortho_scale=S; co=bpy.data.objects.new('c',cam); sc.collection.objects.link(co)
co.location=(0,-1,ez-0.03); co.rotation_euler=(np.pi/2,0,0); sc.camera=co
sc.render.engine='BLENDER_WORKBENCH'; sc.render.resolution_x=sc.render.resolution_y=1024
sh=sc.display.shading; sh.light='STUDIO'; sh.color_type='SINGLE'; sh.single_color=(0.8,0.62,0.52); sh.show_cavity=True
sc.render.filepath=a[1]; bpy.ops.render.render(write_still=True)
json.dump({'S':S,'cz':ez-0.03},open(a[1]+'.json','w'))
