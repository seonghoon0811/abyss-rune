import bpy, sys, numpy as np
from mathutils import Vector
bpy.ops.wm.open_mainfile(filepath=sys.argv[sys.argv.index('--')+1])
dg=bpy.context.evaluated_depsgraph_get(); sc=bpy.context.scene
o=bpy.data.objects['GEO-head_sculpting_realistic.sclera.L']; V=np.array([o.matrix_world@v.co for v in o.data.vertices]); c=(V.min(0)+V.max(0))/2
for name,dx in (('center',0),):
    col=[]
    for z in np.arange(c[2]-0.012,c[2]+0.012,0.0005):
        hit,loc,n,i,ob,m=sc.ray_cast(dg,Vector((c[0],-1,z)),Vector((0,1,0)))
        col.append((round(z-c[2],4),ob.name.split('.')[-1] if hit else '-'))
    print(col)
row=[]
for x in np.arange(c[0]-0.016,c[0]+0.016,0.001):
    hit,loc,n,i,ob,m=sc.ray_cast(dg,Vector((x,-1,c[2])),Vector((0,1,0))); row.append(ob.name.split('.')[-1][:3] if hit else '-')
print(row)
