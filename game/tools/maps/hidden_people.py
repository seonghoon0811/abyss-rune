"""지붕·벽·나무에 가려 게임 카메라에 안 보이는 사람 찾기(g1.3.771).

말을 거는 사람마다 무릎·가슴·머리에서 카메라 쪽(동남쪽 45도, 45도 위)으로 선을 그어 모델의 면에 걸리는지 본다. 6초.

  python3 tools/maps/hidden_people.py [지도 id …]
"""
import json,glob,struct,math,sys,os
import numpy as np
G=os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))+'/'
files={os.path.basename(f)[:-4]:f for f in glob.glob(G+'assets/**/*.glb',recursive=True)}
CT={5120:np.int8,5121:np.uint8,5122:np.int16,5123:np.uint16,5125:np.uint32,5126:np.float32}; NC={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}
cache={}
def tris(name):
    if name in cache: return cache[name]
    cache[name]=None
    f=files.get(name)
    if not f: return None
    d=open(f,'rb').read(); n=struct.unpack('<I',d[12:16])[0]; j=json.loads(d[20:20+n]); b=d[28+n:]
    def acc(i):
        a=j['accessors'][i]
        if 'bufferView' not in a: return None
        v=j['bufferViews'][a['bufferView']]
        if 'extensions' in v: return None
        t=CT[a['componentType']]; c=NC[a['type']]; o=v.get('byteOffset',0)+a.get('byteOffset',0); st=v.get('byteStride',0) or c*np.dtype(t).itemsize
        r=np.ndarray((a['count'],c),t,b,o,(st,np.dtype(t).itemsize)).astype(np.float64)
        return r
    def mat(nd):
        if 'matrix' in nd: return np.array(nd['matrix']).reshape(4,4).T
        M=np.eye(4); 
        if 'scale' in nd: M=np.diag(nd['scale']+[1.])@M
        if 'rotation' in nd:
            x,y,z,w=nd['rotation']; R=np.eye(4); R[:3,:3]=[[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]]; M=R@M
        if 'translation' in nd: T=np.eye(4); T[:3,3]=nd['translation']; M=T@M
        return M
    out=[]
    def walk(i,P):
        nd=j['nodes'][i]; M=P@mat(nd)
        if 'mesh' in nd:
            for p in j['meshes'][nd['mesh']]['primitives']:
                v=acc(p['attributes']['POSITION'])
                if v is None or 'indices' not in p: continue
                ix=acc(p['indices']).astype(int).ravel()
                w=(M[:3,:3]@v.T).T+M[:3,3]; out.append(w[ix].reshape(-1,3,3))
        for c in nd.get('children',[]): walk(c,M)
    for r in j['scenes'][j.get('scene',0)]['nodes']: walk(r,np.eye(4))
    if not out: return None
    t=np.concatenate(out); cache[name]=(t,t.reshape(-1,3).min(0),t.reshape(-1,3).max(0)); return cache[name]
D=np.array([.5,math.sqrt(.5),.5])
def hit(T,o,d):
    a,b,c=T[:,0],T[:,1],T[:,2]; e1=b-a; e2=c-a; h=np.cross(d,e2); dt=(e1*h).sum(1); ok=abs(dt)>1e-9; f=np.where(ok,1/np.where(ok,dt,1),0); s=o-a; u=f*(s*h).sum(1); q=np.cross(s,e1); v=f*(q@d); t=f*(e2*q).sum(1)
    return bool((ok&(u>=0)&(v>=0)&(u+v<=1)&(t>.25)).any())
if __name__=='__main__':
    miss={}
    for f in sorted(glob.glob(G+'data/maps/*.json')):
        m=json.load(open(f)); 
        if len(sys.argv)>1 and m['id'] not in sys.argv[1:]: continue
        P=[]
        for p in m['props']+[l for l in m.get('landmarks',[]) if 'model' in l or 'm' in l]:
            n=p.get('m') or p.get('model')
            if n in('npc','animal','light_pool','blocker') : continue
            t=tris(n)
            if t is None: miss[n]=miss.get(n,0)+1; continue
            a=p.get('at') or p.get('c')
            if not a: continue
            s=float(p['h'])/max(t[2][1],.05) if p.get('h') else 1.; r=max(abs(t[1][[0,2]]).max(),abs(t[2][[0,2]]).max())*1.42*s
            if t[2][1]*s<1.3: continue
            P.append((a[0],a[1],math.radians(p.get('yaw',45.)),s,r,t[2][1]*s,n,p.get('after'),p.get('until')))
        for q in [dict(q,at=a[:2],talk=str(q.get("talk"))+"(걸어간 곳)") for q in m["props"] if q["m"]=="npc" and q.get("talk") for w in q.get("walks",[]) for a in w.get("path",[])[-1:]]+m["props"]:
            if q['m']!='npc' or not q.get('talk'): continue
            x,y=q['at'][:2]; bl={}
            for hh in(.5,1.,1.55):
                for (px,py,yw,s,r,ht,n,af,un) in P:
                    L=ht*1.0; 
                    # nearest approach on ground along ray
                    dx,dy=px-x,py-y; k=max(0,min(L,(dx+dy)/math.sqrt(2))); cx=dx-k/math.sqrt(2); cy=dy-k/math.sqrt(2)
                    if cx*cx+cy*cy>r*r: continue
                    c,sn=math.cos(yw),math.sin(yw)
                    o=np.array([x-px,hh+float(q.get('y',0)),y-py]); ol=np.array([o[0]*c-o[2]*sn,o[1],o[0]*sn+o[2]*c])/s; dl=np.array([D[0]*c-D[2]*sn,D[1],D[0]*sn+D[2]*c])
                    if hit(cache[n][0],ol,dl): bl.setdefault(hh,n+('' if not af and not un else '(%s/%s)'%(af,un)))
            if 1. in bl and 1.55 in bl: print(m['id'],q['talk'],q.get('name'),[round(v,1) for v in q['at'][:2]],q.get('after'),'|',q.get('until'),'|',bl[1.],'' if .5 in bl else '(발은 보임)')
    print('모델 못 읽음',dict(sorted(miss.items(),key=lambda x:-x[1])[:12]))
