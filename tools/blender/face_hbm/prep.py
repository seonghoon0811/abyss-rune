# Blender Studio Human Base Meshes(CC0)의 사실형 머리를 꺼내 정면 -y, 가운데 x=0으로. args: out.blend NAME
import bpy, sys, numpy as np
a=sys.argv[sys.argv.index('--')+1:]; out=a[0]; base=a[1] if len(a)>1 else 'GEO-head_sculpting_realistic'
bpy.ops.wm.open_mainfile(filepath='/tmp/hbm/human_base_meshes_bundle_v1.4.0/human_base_meshes_bundle.blend')
keep=[o for o in bpy.data.objects if o.name==base or o.name.startswith(base+'.')]
for o in list(bpy.data.objects):
    if o not in keep: bpy.data.objects.remove(o)
for o in keep:
    print(o.name,[ (m.type,m.name, getattr(m,'levels',None), getattr(m,'total_levels',None)) for m in o.modifiers], o.parent)
    o.parent=None
h=[o for o in keep if o.name==base][0]
W=np.array([h.matrix_world@v.co for v in h.data.vertices]); cx=(W[:,0].min()+W[:,0].max())/2
for o in keep:
    mw=o.matrix_world.copy(); mw.translation.x-=cx; o.matrix_world=mw
    for m in list(o.modifiers):
        if m.type=='MULTIRES':
            m.levels=m.total_levels; m.render_levels=m.total_levels
        elif m.type in ('MASK',): o.modifiers.remove(m)
h.name='FaceMesh_hb'
print('UV',[l.name for l in h.data.uv_layers], 'verts',len(h.data.vertices))
bpy.ops.wm.save_as_mainfile(filepath=out)
