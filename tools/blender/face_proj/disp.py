import bpy, sys, numpy as np
a=sys.argv[sys.argv.index('--')+1:]
def get(f):
    bpy.ops.wm.open_mainfile(filepath=f)
    face=[o for o in bpy.data.objects if o.type=='MESH' and o.name.startswith('FaceMesh')][0]; me=face.data
    n=len(me.vertices); co=np.empty(n*3); me.vertices.foreach_get('co',co); co=co.reshape(-1,3)
    M=np.array(face.matrix_world); W=(np.c_[co,np.ones(n)]@M.T)[:,:3]
    names=[m.name for m in me.materials]; mi=np.empty(len(me.polygons),dtype=np.int32); me.polygons.foreach_get('material_index',mi)
    vm=np.full(n,-1)
    for p,m in zip(me.polygons,mi):
        for v in p.vertices:
            if vm[v]<0: vm[v]=m
    head=np.isin(vm,[i for i,x in enumerate(names) if x.startswith('head_shader')])
    return W,head
W0,h=get(a[0]); W1,_=get(a[1])
np.savez(a[1].replace('.blend','_disp.npz'),W=W0[h],D=(W1-W0)[h]); print('disp',np.abs(W1-W0).max())
