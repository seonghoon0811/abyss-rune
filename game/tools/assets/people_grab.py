# FBX → npz (Blender 좌표, m)
import bpy,sys,os,glob,numpy as np
R='/home/user/microsoft/microsoft-rocketbox/Assets/Avatars/'
os.makedirs('npz',exist_ok=True)
for n in sys.argv[1].split(','):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    d=[x for x in glob.glob(R+'*/'+n) if os.path.isdir(x+'/Export')][0]
    bpy.ops.import_scene.fbx(filepath=d+'/Export/'+n+'.fbx')
    arm=[o for o in bpy.data.objects if o.type=='ARMATURE'][0]
    names=[b.name for b in arm.data.bones]; J=np.array([list(arm.matrix_world@b.head_local) for b in arm.data.bones]); 
    P=[];N=[];U=[];W=[];M=[];mats=[]; F=[]; off=0
    for o in [o for o in bpy.data.objects if o.type=='MESH']:
        me=o.data; me.calc_loop_triangles(); mw=o.matrix_world; nm=np.array(mw.to_3x3().inverted().transposed())
        co=np.array([list(mw@v.co) for v in me.vertices]); cn=np.array([list(c.vector) for c in me.corner_normals])@nm.T
        uv=np.array([list(l.uv) for l in me.uv_layers[0].data]); vi=np.array([l.vertex_index for l in me.loops])
        g={x.index:names.index(x.name) for x in o.vertex_groups if x.name in names}
        w=np.zeros((len(co),len(names)),np.float32)
        for v in me.vertices:
            for x in v.groups:
                if x.group in g: w[v.index,g[x.group]]+=x.weight
        base=len(mats); mats+=[m.name for m in me.materials]
        P.append(co[vi]);N.append(cn);U.append(uv);W.append(w[vi]); F.append(np.array([t.loops[:] for t in me.loop_triangles])+off); M.append(np.array([t.material_index for t in me.loop_triangles])+base); off+=len(vi)
    P,N,U,W,F,M=[np.concatenate(x) for x in(P,N,U,W,F,M)]
    N/=np.linalg.norm(N,axis=1,keepdims=True)+1e-9
    # 같은 점 합치기
    key=np.round(np.c_[P*2e4,N*200,U*8192]).astype(np.int64); _,i,inv=np.unique(key,axis=0,return_index=True,return_inverse=True)
    np.savez_compressed(f'npz/{n}.npz',P=P[i],N=N[i],U=U[i],W=W[i],F=inv.reshape(-1)[F],M=M,mats=mats,bones=names,J=J,tex=d+'/Textures')
    print('OK',n,len(i),len(F),mats,'h=%.3f'%(P[:,2].max()-P[:,2].min()),flush=True)
