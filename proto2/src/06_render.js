/* ===== 06 그리기: 3D 쿼터뷰 월드(three.js, 그레이박스) + 2D 덧그림(예고·효과·숫자·HUD)
   색 규칙: 내 공격 = 청·백, 적 공격 예고 = 붉은색, 정예 = 금색. 어둠 속 내 불빛(Q1 분위기 확인용) ===== */
const COL={wall:'#3a3f4a',rock:'#4a505c',player:'#e8f4ff',grunt:'#8a8f98',archer:'#9aa36b',brute:'#8f6f5a',pack:'#a29a86',packRim:'#d8b04a',orb:'#ffd98a',named:'#d08a4a',boss:'#c0504a',tele:'255,70,55'};
const CAM={h:760,back:560,fov:40}; /* 카메라: 위 760 · 뒤 560 → 약 54도로 내려다봄(고정 쿼터뷰) */
let R3=null;
/* 화면에서 따로 쓰는 난수(게임 난수를 건드리지 않게) */
let vseed=99;const vr=()=>{vseed=(vseed*16807)%2147483647;return vseed/2147483647;};
function init3d(){
 if(typeof THREE==='undefined'||typeof window.WebGLRenderingContext==='undefined')return;
 try{
  const gl=$('gl'),renderer=new THREE.WebGLRenderer({canvas:gl,antialias:true});
  const scene=new THREE.Scene();scene.background=new THREE.Color(0x07080b);scene.fog=new THREE.Fog(0x07080b,900,1700);
  const cam=new THREE.PerspectiveCamera(CAM.fov,VW/VH,10,6000);
  scene.add(new THREE.HemisphereLight(0xb0b8cc,0x3a342c,2.6));
  const moon=new THREE.DirectionalLight(0x9fb0d0,.9);moon.position.set(-300,900,-500);scene.add(moon);
  const torch=new THREE.PointLight(0xffc68a,3.2,620,1);scene.add(torch);
  const env=new THREE.Group(),ents=new THREE.Group();scene.add(env);scene.add(ents);
  R3={renderer,scene,cam,torch,env,ents,meshes:new Map(),gates:[],v:new THREE.Vector3(),ray:new THREE.Raycaster(),plane:new THREE.Plane(new THREE.Vector3(0,1,0),0),geo:{},lights:[]};
  for(let i=0;i<4;i++){const l=new THREE.PointLight(0xff9a4a,0,520,1);scene.add(l);R3.lights.push(l);} /* 화로 불빛(현재 구역 근처만 켬) */
  resize3d();addEventListener('resize',resize3d);
 }catch(e){R3=null;}
}
function resize3d(){if(!R3)return;R3.renderer.setPixelRatio(Math.min(window.devicePixelRatio||1,1.5));R3.renderer.setSize(VW,VH,false);R3.renderer.domElement.style.width=VW+'px';R3.renderer.domElement.style.height=VH+'px';R3.cam.aspect=VW/VH;R3.cam.updateProjectionMatrix();}
/* 월드(x, y) = 3D(x, 0, y). 높이 h = 3D y */
function w2s(x,y,h){if(!R3)return{x:(x-(G?G.cam.x:0))*ZOOM+VW/2,y:(y-(G?G.cam.y:0))*ZOOM+VH/2};const v=R3.v.set(x,h||0,y).project(R3.cam);return{x:(v.x+1)/2*VW,y:(1-v.y)/2*VH};}
function screenToWorld(sx,sy){if(!G)return{x:sx,y:sy};if(!R3)return{x:(sx-VW/2)/ZOOM+G.cam.x,y:(sy-VH/2)/ZOOM+G.cam.y};
 const nd=new THREE.Vector2(sx/VW*2-1,-(sy/VH)*2+1);R3.ray.setFromCamera(nd,R3.cam);const hit=new THREE.Vector3();if(!R3.ray.ray.intersectPlane(R3.plane,hit))return{x:G.cam.x,y:G.cam.y};return{x:hit.x,y:hit.z};}

/* ---------- 재질·도형 ---------- */
const MATC={},GEOC={};
function gc(k,f){return GEOC[k]||(GEOC[k]=f());}
function mat(col,em){const k=col+'|'+(em||'');if(!MATC[k])MATC[k]=new THREE.MeshLambertMaterial({color:col,emissive:em||0x000000});return MATC[k];}
function boxM(w,h,d,col){return new THREE.Mesh(new THREE.BoxGeometry(w,h,d),mat(col));}
function cylM(r1,r2,h,col,seg){return new THREE.Mesh(new THREE.CylinderGeometry(r1,r2,h,seg||8),mat(col));}

/* ---------- 땅·가장자리·소품: 길(통로 + 방) 모양 그대로 ----------
   걸을 수 있는 곳만 밝은 바닥. 밖은 어둠 + 바위 벽. 카메라 쪽(아래, +y) 가장자리는 낮은 돌, 반대쪽은 높은 바위(캐릭터를 가리지 않게) */
const ZONECOL=[0x3d3a34,0x3d382f,0x363a3c,0x333539,0x3a3032],ROOMCOL=[0x45413a,0x454034,0x3d4244,0x3a3c41,0x43373a];
function build3dWorld(){if(!R3)return;const E=R3.env;while(E.children.length)E.remove(E.children[0]);vseed=99;MAP.braziers=[];
 const hw=D.map.hw,W=MAP.W,y0=MAP.minY-900,y1=MAP.maxY+900;
 const base=new THREE.Mesh(new THREE.PlaneGeometry(W+2400,y1-y0),mat(0x0b0c0e));base.rotation.x=-Math.PI/2;base.position.set(W/2,-1,(y0+y1)/2);E.add(base);
 const flat=(geo,col,x,y,h,rz)=>{const m=new THREE.Mesh(geo,mat(col));m.rotation.x=-Math.PI/2;if(rz)m.rotation.z=rz;m.position.set(x,h,y);E.add(m);return m;};
 for(const sg of MAP.segs){const dx=sg.bx-sg.ax,dy=sg.by-sg.ay,L=Math.hypot(dx,dy);flat(new THREE.PlaneGeometry(L,hw*2),ZONECOL[sg.zi%5],(sg.ax+sg.bx)/2,(sg.ay+sg.by)/2,.3,-Math.atan2(dy,dx));}
 for(const n of MAP.nodes)flat(new THREE.CircleGeometry(hw,28),ZONECOL[n.zi%5],n.x,n.y,.6);
 for(const r of MAP.rooms)flat(new THREE.CircleGeometry(r.r,56),ROOMCOL[r.zi%5],r.x,r.y,1);
 /* 바닥 얼룩(길 안쪽만, 바닥색에 가깝게) */
 for(let i=0;i<260;i++){const sg=MAP.segs[Math.floor(vr()*MAP.segs.length)],t=vr(),x=sg.ax+(sg.bx-sg.ax)*t+(vr()-.5)*hw*1.6,y=sg.ay+(sg.by-sg.ay)*t+(vr()-.5)*hw*1.6;if(!inWalk(x,y,10))continue;const c=new THREE.Color(ZONECOL[sg.zi%5]).offsetHSL(0,0,(vr()-.4)*.05);const m=new THREE.Mesh(new THREE.CircleGeometry(20+vr()*50,9),new THREE.MeshLambertMaterial({color:c}));m.rotation.x=-Math.PI/2;m.position.set(x,1.3+vr()*.3,y);E.add(m);}
 /* 가장자리 바위(한 번에 그리는 InstancedMesh) */
 const rocks=[],pushEdge=(x,y,ny,far)=>{if(inWalk(x,y,-14))return;const dn=northGap(x,y);rocks.push({x,y,low:dn<120,far,maxH:Math.max(14,(dn-30)*1.2)});};
 for(const sg of MAP.segs){const dx=sg.bx-sg.ax,dy=sg.by-sg.ay,L=Math.hypot(dx,dy),nx=-dy/L,ny=dx/L;for(let t=0;t<L;t+=46){const px=sg.ax+dx*t/L,py=sg.ay+dy*t/L;for(const sd of[-1,1]){const o=hw+26+vr()*22;pushEdge(px+nx*sd*o,py+ny*sd*o,ny*sd,false);if(ny*sd<.3)pushEdge(px+nx*sd*(o+70),py+ny*sd*(o+70),ny*sd,true);}}}
 for(const r of MAP.rooms){const st=46/r.r;for(let a=0;a<TAU;a+=st){const c=Math.cos(a),sn=Math.sin(a),o=r.r+26+vr()*22;pushEdge(r.x+c*o,r.y+sn*o,sn,false);if(sn<.3)pushEdge(r.x+c*(o+70),r.y+sn*(o+70),sn,true);}}
 const geo=new THREE.DodecahedronGeometry(1,0),im=new THREE.InstancedMesh(geo,new THREE.MeshLambertMaterial({color:0xffffff}),rocks.length),M4=new THREE.Matrix4(),Q=new THREE.Quaternion(),Eu=new THREE.Euler(),V=new THREE.Vector3(),Sc=new THREE.Vector3(),C=new THREE.Color();
 rocks.forEach((k,i)=>{const r=k.low?14+vr()*12:(k.far?40+vr()*30:28+vr()*22),h=Math.min(k.maxH,k.low?r*(.5+vr()*.3):r*(1.4+vr()*1.6));Eu.set((vr()-.5)*.4,vr()*6,(vr()-.5)*.4);Q.setFromEuler(Eu);V.set(k.x,h*.45,k.y);Sc.set(r,h,r*(.8+vr()*.4));M4.compose(V,Q,Sc);im.setMatrixAt(i,M4);C.setHex(k.low?0x4a4f58:(k.far?0x24272d:0x353941)).offsetHSL(0,0,(vr()-.5)*.04);im.setColorAt(i,C);});
 im.instanceMatrix.needsUpdate=true;if(im.instanceColor)im.instanceColor.needsUpdate=true;E.add(im);
 for(const z of MAP.zones){for(const r of z.rocks){const m=new THREE.Mesh(new THREE.DodecahedronGeometry(r.r,0),mat(0x4a505c));m.scale.y=.75;m.position.set(r.x,r.r*.45,r.y);m.rotation.y=vr()*6;E.add(m);}props(z);}
 /* 구역 경계 표시: 길 위 양쪽 기둥 + 화로(막지 않음). 북쪽 기둥은 높게, 남쪽은 낮게 */
 for(const z of MAP.zones){if(z.i===0)continue;const n=z.nodes[0],nx2=z.nodes[1]||n,dx=nx2.x-n.x,dy=nx2.y-n.y,L=Math.hypot(dx,dy)||1,px=-dy/L,py=dx/L;
  for(const sd of[-1,1]){const x=n.x+px*sd*(hw+18),y=n.y+py*sd*(hw+18),tall=py*sd<.3,h=tall?170:46,pl=cylM(18,22,h,0x4c4a46,8);pl.position.set(x,h/2,y);E.add(pl);if(tall)brazierAt(x,y+30,z);}}
 /* 보스 원형 방: 둘레 기둥(북쪽 높게·남쪽 부서진 밑동) + 북쪽 제단 */
 for(const z of MAP.zones){if(z.boss===undefined)continue;const r=z.nodes[z.boss];for(let i=0;i<14;i++){const a=i/14*TAU,x=r.x+Math.cos(a)*(r.r+20),y=r.y+Math.sin(a)*(r.r+20),low=Math.sin(a)>.2,h=low?30+vr()*20:120+(i%3)*50,p=cylM(20,24,h,0x4c4a46,8);p.position.set(x,h/2,y);E.add(p);}
  const al=boxM(140,34,80,0x3a3436);al.position.set(r.x,17,r.y-r.r*.72);E.add(al);for(const a of[-2.3,-.84,2.3,.84])brazierAt(r.x+Math.cos(a)*r.r*.78,r.y+Math.sin(a)*r.r*.78,z);}
}
/* 카메라는 남쪽(+y)에서 북쪽을 내려다본다 → 어떤 물체 북쪽 가까이에 걸을 수 있는 곳이 있으면 그 물체가 캐릭터를 가린다.
   북쪽으로 가장 가까운 길까지 거리(없으면 999). 높이는 이 거리에 맞춰 제한한다 */
function northGap(x,y){for(let d=20;d<=400;d+=20)if(inWalk(x,y-d,0))return d;return 999;}
function brazierAt(x,y,z){const E=R3.env,b=cylM(14,8,34,0x3a3430,8);b.position.set(x,17,y);E.add(b);const f=new THREE.Mesh(new THREE.ConeGeometry(10,22,6),new THREE.MeshBasicMaterial({color:0xffa040}));f.position.set(x,45,y);E.add(f);MAP.braziers.push({x,y});}
/* 구역 성격별 소품(충돌 없음): 길 밖 가장자리, 주로 북쪽(카메라 반대편). 방마다 북쪽에 화로 2개 */
function props(z){const E=R3.env,hw=D.map.hw;
 const segs=MAP.segs.filter(s=>s.zi===z.i),rooms=MAP.rooms.filter(r=>r.zi===z.i);
 const spot=(northOnly,o1,o2)=>{for(let tries=0;tries<12;tries++){let x,y,ny;if(rooms.length&&vr()<.4){const r=rooms[Math.floor(vr()*rooms.length)],a=-Math.PI*vr();const o=r.r+o1+vr()*(o2-o1);x=r.x+Math.cos(a)*o;y=r.y+Math.sin(a)*o;ny=Math.sin(a);}
   else{if(!segs.length)return null;const sg=segs[Math.floor(vr()*segs.length)],t=vr(),dx=sg.bx-sg.ax,dy=sg.by-sg.ay,L=Math.hypot(dx,dy)||1,sd=(northOnly||vr()<.75)?(dx>=0?1:-1):-(dx>=0?1:-1),nx=dy/L*sd,nY=-dx/L*sd,o=hw+o1+vr()*(o2-o1);x=sg.ax+dx*t+nx*o;y=sg.ay+dy*t+nY*o;ny=nY;}
   if(northOnly&&(ny>-.2||northGap(x,y)<240))continue;if(!northOnly&&northGap(x,y)<60)continue;if(!inWalk(x,y,-24))return{x,y};}return null;};
 const put=(f,n,north,o1,o2)=>{for(let i=0;i<n;i++){const p=spot(north,o1,o2);if(p)f(p.x,p.y);}};
 const tree=(x,y)=>{const g=new THREE.Group(),t=cylM(5,9,90+vr()*50,0x3b3128,6);t.position.y=55;g.add(t);for(let i=0;i<3;i++){const b=cylM(2,4,50,0x3b3128,5);b.position.set(0,80+i*12,0);b.rotation.z=(vr()-.5)*2.2;b.rotation.y=vr()*6;g.add(b);}g.position.set(x,0,y);E.add(g);};
 const grave=(x,y)=>{const s=boxM(22,30+vr()*16,7,0x55575c);s.position.set(x,15,y);s.rotation.y=(vr()-.5)*.5;s.rotation.z=(vr()-.5)*.25;E.add(s);};
 const pillar=(x,y)=>{const h=80+vr()*120,p=cylM(16,18,h,0x4c4a46,8);p.position.set(x,h/2,y);E.add(p);};
 const fence=(x,y)=>{const g=new THREE.Group();for(let i=0;i<4;i++){const p=boxM(5,34,5,0x4a3a2a);p.position.set(i*26,17,0);g.add(p);}const r=boxM(84,4,4,0x4a3a2a);r.position.set(39,24,0);g.add(r);g.position.set(x,0,y);g.rotation.y=(vr()-.5)*.6;E.add(g);};
 const wallSeg=(x,y)=>{const l=80+vr()*140,h=60+vr()*70,m=boxM(l,h,22,0x3d3f44);m.position.set(x,h/2,y);m.rotation.y=(vr()-.5)*.4;E.add(m);};
 const house=(x,y)=>{const g=new THREE.Group(),w=boxM(130,70,90,0x3a332c);w.position.y=35;g.add(w);const rf=new THREE.Mesh(new THREE.ConeGeometry(100,50,4),mat(0x2a2420));rf.position.y=95;rf.rotation.y=Math.PI/4;g.add(rf);g.position.set(x,0,y);g.rotation.y=(vr()-.5)*.5;E.add(g);};
 const th=['field','farm','wall','yard','altar'][z.i]||'field';
 if(th==='field'){put(tree,16,true,30,160);put(grave,10,false,20,60);}
 if(th==='farm'){put(fence,12,false,16,50);put(house,3,true,90,160);put(tree,7,true,40,160);}
 if(th==='wall'){put(wallSeg,12,true,30,120);put(pillar,8,true,30,140);}
 if(th==='yard'){put(grave,26,false,16,90);put(tree,5,true,40,160);}
 if(th==='altar'){put(pillar,6,true,30,140);}
 for(const r of rooms){if(r.k===z.boss)continue;for(const a of[-2.2,-.95])brazierAt(r.x+Math.cos(a)*(r.r-40),r.y+Math.sin(a)*(r.r-40),z);}
}

/* ---------- 사람 모양 캐릭터(상자·원통 조립, 키 약 64 × 크기) ---------- */
function makeHuman(o){const s=o.s||1,g=new THREE.Group(),body=new THREE.MeshLambertMaterial({color:o.body}),skin=new THREE.MeshLambertMaterial({color:o.head||o.body}),dark=mat(o.dark||0x222222);
 const hips=new THREE.Group();hips.position.y=26;g.add(hips);
 const leg=(x)=>{const p=new THREE.Group();p.position.set(x,0,0);const m=new THREE.Mesh(gc('leg',()=>new THREE.BoxGeometry(7,26,8)),dark);m.position.y=-13;p.add(m);hips.add(p);return p;};
 const lL=leg(-5),lR=leg(5);
 const torso=new THREE.Group();hips.add(torso);const tm=new THREE.Mesh(gc('torso',()=>new THREE.BoxGeometry(19,24,11)),body);tm.position.y=12;torso.add(tm);
 const head=new THREE.Mesh(gc('head',()=>new THREE.SphereGeometry(7,10,8)),skin);head.position.y=31;torso.add(head);
 const arm=(x)=>{const p=new THREE.Group();p.position.set(x,22,0);const m=new THREE.Mesh(gc('arm',()=>new THREE.BoxGeometry(6,22,6)),body);m.position.y=-11;p.add(m);torso.add(p);return p;};
 const aL=arm(-13),aR=arm(13);
 if(o.weapon==='sword'){const w=new THREE.Mesh(new THREE.BoxGeometry(3,34,5),mat(0xcfd8e6));w.position.set(0,-24,8);w.rotation.x=1.1;aR.add(w);const hd=new THREE.Mesh(new THREE.BoxGeometry(10,2,4),mat(0x6a5a40));hd.position.set(0,-21,2);aR.add(hd);}
 if(o.weapon==='club'){const w=new THREE.Mesh(new THREE.CylinderGeometry(3,7,34,6),mat(0x5a4632));w.position.set(0,-26,8);w.rotation.x=1.1;aR.add(w);}
 if(o.weapon==='bow'){const w=new THREE.Mesh(new THREE.TorusGeometry(15,1.5,4,12,Math.PI),mat(0x6a5030));w.position.set(0,-22,8);w.rotation.y=Math.PI/2;aL.add(w);}
 if(o.weapon==='axe'){const ax=new THREE.Group();ax.position.set(0,-22,0);ax.rotation.x=1.1;const h=new THREE.Mesh(new THREE.CylinderGeometry(2.5,2.5,44,6),mat(0x4a3a2a));h.position.y=-10;ax.add(h);const b=new THREE.Mesh(new THREE.BoxGeometry(4,16,16),mat(0x8a8f98));b.position.set(0,-28,8);ax.add(b);aR.add(ax);}
 if(o.horns){for(const sx of[-1,1]){const h=new THREE.Mesh(new THREE.ConeGeometry(2.5,12,5),mat(0xd8cfb8));h.position.set(sx*5,37,0);h.rotation.z=-sx*.6;torso.add(h);}}
 if(o.lantern){const l=new THREE.Mesh(new THREE.BoxGeometry(6,8,6),new THREE.MeshBasicMaterial({color:0xffd27a}));l.position.set(0,-24,0);aL.add(l);}
 if(o.cape){const c=new THREE.Mesh(new THREE.BoxGeometry(18,30,2),mat(o.cape));c.position.set(0,6,-7);torso.add(c);}
 if(o.rim){const r=new THREE.Mesh(new THREE.TorusGeometry(15,1.6,4,18),new THREE.MeshBasicMaterial({color:o.rim}));r.rotation.x=Math.PI/2;r.position.y=1;g.add(r);}
 const sh=new THREE.Mesh(gc('shadow',()=>new THREE.CircleGeometry(13,14)),gc('shadowM',()=>new THREE.MeshBasicMaterial({color:0x000000,transparent:true,opacity:.35,depthWrite:false})));sh.rotation.x=-Math.PI/2;sh.position.y=1.6;g.add(sh);
 g.scale.setScalar(s);
 return{g,hips,torso,lL,lR,aL,aR,body,skin,base:o.body,s,ph:0,px:null,py:null};}
function humanFor(e){
 if(e===G.P)return makeHuman({body:0x8fb0d8,head:0xf0dcc6,dark:0x34404f,weapon:'sword',cape:0x2f5a9a,rim:0x5ab0ff,s:1.05});
 if(e instanceof Elite){const r=.8+(e.r/16-1)*.45;/* 네임드 약 1.3배 · 보스 약 2배(시야를 가리지 않게) */return e.isBoss?makeHuman({body:0x7b3f37,head:0x8a6a5a,dark:0x2c1a16,weapon:'axe',horns:true,cape:0x4a1a1a,s:r}):makeHuman({body:0x8a643e,head:0x9a8a70,dark:0x2a2018,weapon:'club',lantern:true,s:r});}
 if(e.type==='archer')return makeHuman({body:0x6e7454,head:0xc9c2ae,dark:0x2a2c22,weapon:'bow',s:.9});
 if(e.type==='brute')return makeHuman({body:0x7a6050,head:0x9a8070,dark:0x2c221c,weapon:'club',s:1.45});
 if(e.type==='pack')return makeHuman({body:0x8a826e,head:0xc9c2ae,dark:0x2a2820,weapon:'sword',rim:0xd8b04a,s:1});
 return makeHuman({body:0x6e7178,head:0xb9b4a6,dark:0x2a2b2e,weapon:'sword',s:.95});}
/* 동작: 걷기(다리·팔 흔들기) · 준비(팔을 뒤로) · 휘두르기 · 무력화(휘청) · 피격(번쩍) */
function animHuman(m,e,dt){const mv=m.px===null?0:Math.hypot(e.x-m.px,e.y-m.py)/Math.max(dt,1e-3);m.px=e.x;m.py=e.y;
 const walk=Math.min(1,mv/120);m.ph+=dt*(4+mv*.03);const sw=Math.sin(m.ph)*.7*walk;
 m.lL.rotation.x=sw;m.lR.rotation.x=-sw;m.aL.rotation.x=-sw*.8;m.aR.rotation.x=sw*.8;m.torso.rotation.x=0;m.torso.rotation.z=0;m.hips.position.y=26+Math.abs(Math.sin(m.ph))*2*walk;
 const isP=e===G.P;
 if(isP){const P=e;if(P.swingT>0){const k=P.swingT/.22;m.aR.rotation.x=-2.4+3.2*(1-k);m.torso.rotation.y=-.5+(1-k)*.9;}else m.torso.rotation.y=0;
  if(P.skills.whirl.active){m.torso.rotation.y=G.t*18;m.aR.rotation.x=-1.6;m.aR.rotation.z=1.2;}else m.aR.rotation.z=0;
  if(P.dashT>0){m.torso.rotation.x=.6;}}
 else if(e instanceof Elite){if(e.groggyT>0){m.torso.rotation.z=Math.sin(G.t*6)*.25;m.torso.rotation.x=.4;m.aL.rotation.x=.3;m.aR.rotation.x=.3;}
  else if(e.act){m.aL.rotation.x=-2.6;m.aR.rotation.x=-2.6;if(e.act.kind==='charge')m.torso.rotation.x=.5;}}
 else{if(e.atkT>0){m.aR.rotation.x=-2.5;m.torso.rotation.x=-.15;}else if(e.swingT>0){const k=e.swingT/.2;m.aR.rotation.x=-2.5+3.3*(1-k);m.torso.rotation.x=.25;}
  if(e.type==='archer'&&e.atkT>0){m.aL.rotation.x=-1.57;m.aR.rotation.x=-1.57;}}
 const fl=e.flash>0||(isP&&e.hurtT>0&&e.flash>0);m.body.emissive.setHex(fl?(isP?0x802020:0x9a9a9a):(e.atkT>0&&!(e instanceof Elite)?0x302418:0));m.skin.emissive.setHex(fl?0x707070:0);
 if(isP){const op=e.iframe>0&&e.dashT<=0?.55:1;m.body.transparent=op<1;m.body.opacity=op;}}
/* 몸 돌리기: 목표 방향으로 turnTau(0.06초)에 걸쳐 부드럽게 */
function faceTo(m,a,dt){if(m.ang===undefined)m.ang=a;let d=((a-m.ang+Math.PI)%TAU+TAU)%TAU-Math.PI;m.ang+=d*(1-Math.exp(-dt/D.feel.turnTau));m.g.rotation.y=Math.PI/2-m.ang;}
const VIEW_R=1500;/* 카메라에서 이 거리 밖 적은 3D 몸을 만들지 않음(몹 수백 마리에서도 가볍게) */
function sync3d(dt){const seen=new Set(),P=G.P,cx=G.cam.x,cy=G.cam.y-150;
 for(const e of [P,...G.enemies]){if(e.dead)continue;if(e!==P&&dist2(e.x,e.y,cx,cy)>VIEW_R*VIEW_R)continue;seen.add(e);let m=R3.meshes.get(e);if(!m){m=humanFor(e);R3.meshes.set(e,m);R3.ents.add(m.g);}
  m.g.position.set(e.x,0,e.y);
  let a;if(e===P)a=P.look;else if(e.atkT>0&&e.atkAng!==undefined)a=e.atkAng;else if(e.state==='idle'&&!(e instanceof Elite))a=e.mvA;else if(e instanceof Elite&&!e.awake)a=Math.PI/2;else if(m.px!==null&&Math.hypot(e.x-m.px,e.y-m.py)>.4&&!(e instanceof Elite&&e.act))a=e.mvA;else a=Math.atan2(P.y-e.y,P.x-e.x);
  faceTo(m,a,dt);animHuman(m,e,dt);
  if(e.atkT>0&&!(e instanceof Elite)){const k=1+.06*Math.sin(G.t*40);m.g.scale.setScalar(m.s*k);}else m.g.scale.setScalar(m.s);
  m.g.visible=!(e.state==='return')||(Math.floor(G.t*10)%2===0);}
 for(const [e,m] of R3.meshes)if(!seen.has(e)){R3.ents.remove(m.g);m.body.dispose();m.skin.dispose();R3.meshes.delete(e);}
 /* 가까운 화로 4개만 불빛 */
 const bz=(MAP.braziers||[]).map(b=>[dist2(b.x,b.y,P.x,P.y),b]).sort((a,b)=>a[0]-b[0]);R3.lights.forEach((l,i)=>{const b=bz[i]&&bz[i][0]<1400*1400?bz[i][1]:null;if(b){l.position.set(b.x,70,b.y);l.intensity=1.6+Math.sin(G.t*9+i)*.25;}else l.intensity=0;});}
let lastR=0;
function render(){ctx.setTransform(DPR,0,0,DPR,0,0);ctx.clearRect(0,0,VW,VH);
 if(!G){if(R3){R3.renderer.setClearColor(0x07080b);R3.renderer.clear();}return;}
 const now=performance.now(),dt=Math.min(.05,(now-(lastR||now))/1000);lastR=now;
 if(R3){if(G.built!==R3){build3dWorld();G.built=R3;R3.meshes.forEach(m=>R3.ents.remove(m.g));R3.meshes.clear();}
  const sx=(rnd()-.5)*G.shakeA,sy=(rnd()-.5)*G.shakeA,cx=G.cam.x+sx,cy=G.cam.y+sy;
  R3.cam.position.set(cx,CAM.h,cy+CAM.back);R3.cam.lookAt(cx,0,cy);R3.cam.updateMatrixWorld();
  R3.torch.position.set(G.P.x,120,G.P.y);R3.torch.intensity=3.2+Math.sin(now/90)*.15;
  sync3d(dt);R3.renderer.render(R3.scene,R3.cam);}
 drawOverlay();drawHud();}

/* ---------- 땅 위 도형을 화면에 투영해서 그리기 ---------- */
function gPoly(pts,h){ctx.beginPath();pts.forEach((p,i)=>{const s=w2s(p[0],p[1],h||1);i?ctx.lineTo(s.x,s.y):ctx.moveTo(s.x,s.y);});ctx.closePath();}
function gCircle(x,y,r,h){const pts=[];for(let i=0;i<36;i++){const a=i/36*TAU;pts.push([x+Math.cos(a)*r,y+Math.sin(a)*r]);}gPoly(pts,h);}
function gCone(x,y,ang,range,arcDeg){const a=arcDeg*Math.PI/360,pts=[[x,y]];for(let i=0;i<=16;i++){const t=ang-a+2*a*i/16;pts.push([x+Math.cos(t)*range,y+Math.sin(t)*range]);}gPoly(pts);}
function gRect(x,y,ang,len,w){const c=Math.cos(ang),s=Math.sin(ang),nx=-s*w/2,ny=c*w/2;gPoly([[x+nx,y+ny],[x+c*len+nx,y+s*len+ny],[x+c*len-nx,y+s*len-ny],[x-nx,y-ny]]);}
const scrR=(x,y,r,h)=>{const a=w2s(x,y,h||0),b=w2s(x+r,y,h||0);return Math.abs(b.x-a.x);};
function headY(e){const m=R3&&R3.meshes.get(e);return m?72*m.s:40;}
function drawOverlay(){
 /* 예고 장판: 바깥선 + 차오르는 안쪽 */
 for(const h of G.hazards){const k=1-Math.max(0,h.tele)/h.t0;ctx.strokeStyle=`rgba(${COL.tele},.95)`;ctx.lineWidth=3;
  if(h.shape==='circle'){gCircle(h.x,h.y,h.r);ctx.fillStyle=`rgba(${COL.tele},${.12+.18*k})`;ctx.fill();ctx.stroke();gCircle(h.x,h.y,h.r*k);ctx.fill();}
  else if(h.shape==='cone'){gCone(h.x,h.y,h.ang,h.range,h.arc);ctx.fillStyle=`rgba(${COL.tele},${.12+.18*k})`;ctx.fill();ctx.stroke();gCone(h.x,h.y,h.ang,h.range*k,h.arc);ctx.fill();}
  else{gRect(h.x,h.y,h.ang,h.len,h.w);ctx.fillStyle=`rgba(${COL.tele},${.12+.18*k})`;ctx.fill();ctx.stroke();gRect(h.x,h.y,h.ang,h.len*k,h.w);ctx.fill();}}
 for(const f of G.fx)if(f.k==='mark'){const k=1-f.t/f.t0;ctx.strokeStyle='rgba(160,220,255,.85)';ctx.lineWidth=2;gCircle(f.x,f.y,f.r);ctx.stroke();ctx.fillStyle=`rgba(160,220,255,${.1+.2*k})`;gCircle(f.x,f.y,f.r*k);ctx.fill();}
 /* 빛 방울 */
 for(const o of G.orbs){const s=w2s(o.x,o.y,14),r=scrR(o.x,o.y,8,14),k=.7+.3*Math.sin(G.t*6+o.x);ctx.fillStyle='rgba(255,217,138,.22)';ctx.beginPath();ctx.arc(s.x,s.y,r*2.4*k,0,TAU);ctx.fill();ctx.fillStyle=COL.orb;ctx.beginPath();ctx.arc(s.x,s.y,r,0,TAU);ctx.fill();}
 /* 자동 칸: 서리 칼날·잿불 구슬 */
 const P=G.P,AK=P.auto,B=D.auto.blades;if(AK.bladeOn){ctx.fillStyle=B.col;for(let i=0;i<B.n;i++){const a=AK.bladeAng+i*TAU/B.n,bx=P.x+Math.cos(a)*B.radius,by=P.y+Math.sin(a)*B.radius,c=Math.cos(a+Math.PI/2),s=Math.sin(a+Math.PI/2),L=B.bladeR;gPoly([[bx+c*L,by+s*L],[bx+Math.cos(a)*5,by+Math.sin(a)*5],[bx-c*L,by-s*L],[bx-Math.cos(a)*5,by-Math.sin(a)*5]],26);ctx.fill();}}
 for(const m of G.mine){const s=w2s(m.x,m.y,30),r=scrR(m.x,m.y,m.r,30);ctx.fillStyle='rgba(232,132,58,.3)';ctx.beginPath();ctx.arc(s.x,s.y,r+6,0,TAU);ctx.fill();ctx.fillStyle=D.auto.ember.col;ctx.beginPath();ctx.arc(s.x,s.y,r,0,TAU);ctx.fill();}
 /* 화살 */
 for(const p of G.projs){const L=D.enemies.archer.arrowLen||26,c=Math.cos(p.ang),s=Math.sin(p.ang),a=w2s(p.x-c*L,p.y-s*L,34),b=w2s(p.x,p.y,34);ctx.strokeStyle='#e0d2b0';ctx.lineWidth=2.5;ctx.beginPath();ctx.moveTo(a.x,a.y);ctx.lineTo(b.x,b.y);ctx.stroke();ctx.fillStyle='#fff3d8';ctx.beginPath();ctx.arc(b.x,b.y,2.5,0,TAU);ctx.fill();}
 if(P.skills.whirl.active){ctx.strokeStyle='rgba(127,208,255,.6)';ctx.lineWidth=3;gCircle(P.x,P.y,D.skills.whirl.radius,10);ctx.stroke();}
 /* 이동·공격 목표 */
 if(ATK_T&&!ATK_T.dead&&!BOT){ctx.strokeStyle='rgba(255,224,102,.8)';ctx.lineWidth=2;gCircle(ATK_T.x,ATK_T.y,ATK_T.r+8);ctx.stroke();}
 if(MOVE_T&&!BOT){ctx.strokeStyle='rgba(159,216,255,.6)';ctx.lineWidth=2;gCircle(MOVE_T.x,MOVE_T.y,10);ctx.stroke();}
 /* 이펙트 */
 for(const f of G.fx){if(f.k==='p'){const s=w2s(f.x,f.y,20);ctx.fillStyle=f.col;ctx.globalAlpha=Math.min(1,f.t*3);ctx.fillRect(s.x-f.s/2,s.y-f.s/2,f.s,f.s);ctx.globalAlpha=1;}
  else if(f.k==='ring'){const k=1-f.t/f.t0;ctx.strokeStyle=f.col;ctx.globalAlpha=1-k;ctx.lineWidth=4;gCircle(f.x,f.y,f.r*(.7+.3*k));ctx.stroke();ctx.globalAlpha=1;}
  else if(f.k==='chain'){ctx.strokeStyle=f.col;ctx.globalAlpha=f.t/f.t0;ctx.lineWidth=3;ctx.beginPath();f.pts.forEach((q,i)=>{const s=w2s(q[0]+(i?rand(-6,6):0),q[1]+(i?rand(-6,6):0),34);i?ctx.lineTo(s.x,s.y):ctx.moveTo(s.x,s.y);});ctx.stroke();ctx.globalAlpha=1;}
  else if(f.k==='arc'){const k=1-f.t/f.t0;ctx.fillStyle=f.col;ctx.globalAlpha=.5*(1-k);gCone(f.x,f.y,f.ang,f.range,f.arc);ctx.fill();ctx.globalAlpha=1;}}
 /* 몹 체력·정예 표시·기절 */
 ctx.textAlign='center';
 for(const e of G.enemies){if(e instanceof Elite||dist2(e.x,e.y,G.cam.x,G.cam.y)>1300*1300)continue;const s=w2s(e.x,e.y,headY(e)),w=Math.max(18,scrR(e.x,e.y,e.r*2,0));
  if(e.type==='pack'){ctx.fillStyle=COL.packRim;ctx.font='800 12px sans-serif';ctx.fillText(e.pd.icon+' '+e.pd.affix,s.x,s.y-12);}
  if(e.stun>0){ctx.fillStyle='#ffe066';ctx.font='700 12px sans-serif';ctx.fillText('기절',s.x,s.y-2);}
  else if(e.hp<e.maxHp){ctx.fillStyle='#000';ctx.fillRect(s.x-w/2,s.y-4,w,4);ctx.fillStyle='#d24b3f';ctx.fillRect(s.x-w/2,s.y-4,w*e.hp/e.maxHp,4);}}
 for(const e of G.enemies)if(e instanceof Elite){const s=w2s(e.x,e.y,headY(e));ctx.fillStyle=e.isBoss?'#ff9a7a':'#ffb36b';ctx.font='800 13px sans-serif';ctx.fillText(e.name,s.x,s.y-6);if(e.roarT>0){ctx.fillStyle='#ff9a4a';ctx.fillText('분노!',s.x,s.y-22);}}
 /* 데미지 숫자 */
 for(const n of G.nums){const s=w2s(n.x,n.y,60);ctx.globalAlpha=Math.min(1,n.t*3);ctx.font=`800 ${Math.round(15*n.s)}px sans-serif`;ctx.lineWidth=3;ctx.strokeStyle='#000';ctx.strokeText(n.txt,s.x,s.y);ctx.fillStyle=n.col;ctx.fillText(n.txt,s.x,s.y);}ctx.globalAlpha=1;
}
/* HUD: 와이어프레임 배치(꾸미기는 P2 이후) */
function box(x,y,w,h,fill,line){if(fill){ctx.fillStyle=fill;ctx.fillRect(x,y,w,h);}if(line){ctx.strokeStyle=line;ctx.lineWidth=1;ctx.strokeRect(x+.5,y+.5,w-1,h-1);}}
function txt(s,x,y,size,col,align){ctx.font=`700 ${size}px sans-serif`;ctx.fillStyle=col||'#ddd';ctx.textAlign=align||'left';ctx.fillText(s,x,y);}
function drawHud(){const P=G.P,cx=VW/2,by=VH-24,R=D.player.rune;
 /* 체력 · 룬빛 · 경험치 */
 box(cx-260,by-118,520,18,'#000','#555');box(cx-260,by-118,520*P.hp/P.maxHp,18,'#c0392b');txt(Math.ceil(P.hp)+' / '+Math.round(P.maxHp),cx,by-104,13,'#fff','center');txt('Lv '+P.lv,cx-268,by-104,13,'#9fd8ff','right');
 box(cx-260,by-96,520,12,'#000','#3a4a66');box(cx-260,by-96,520*P.rb/R.max,12,P.skills.whirl.active?'#7fd0ff':'#3d8bff');for(const c of[25,50,75])box(cx-260+520*c/100,by-96,1,12,'rgba(0,0,0,.6)');txt(R.name+' '+Math.floor(P.rb),cx+268,by-86,12,'#8fb7ff','left');
 box(cx-260,by-80,520,4,'#000');box(cx-260,by-80,520*P.xp/xpNeed(P.lv),4,'#5ab0ff');
 /* 스킬 칸 */
 const KN=KEYNAME(),slots=[['basic',KN.basic],['cleave',KN.cleave],['whirl',KN.whirl],['rush',KN.rush],['smash',KN.smash],['ult',KN.ult],['dash','Space'],['flask',KN.flask]],sw=64,gap=10,tw=slots.length*sw+(slots.length-1)*gap;
 slots.forEach(([id,key],i)=>{const x=cx-tw/2+i*(sw+gap),y=by-sw+4;box(x,y,sw,sw-4,'#15171b','#666');const h=sw-4;
  let name,cdT=0,cd=1,extra='',fill=-1,cost='',poor=false;const Dd=D.player.dash,F=D.player.flask;
  if(id==='dash'){name='대시';cdT=P.dashCd;cd=Dd.cd;}
  else if(id==='ult'){name=P.skills.ult.d.name;const U=D.skills.ult;fill=P.ultG/U.gauge;if(fill>=1){extra='준비';}else{cdT=1-fill;cd=1;}}
  else if(id==='flask'){name='플라스크';extra='×'+Math.floor(P.flask);cdT=P.flask>=1?0:1;fill=P.flask<F.count?P.flask%1:-1;}
  else if(id==='basic'){name=P.skills.basic.d.name;cost='+룬빛';}
  else if(id==='cleave'){name=P.skills.cleave.d.name;cost=String(D.skills.cleave.cost);poor=P.rb<D.skills.cleave.cost;}
  else if(id==='whirl'){name=P.skills.whirl.d.name;cost=D.skills.whirl.costPerSec+'/초';poor=!P.skills.whirl.active&&P.rb<D.skills.whirl.costPerSec*D.skills.whirl.minDur;if(P.skills.whirl.active)box(x,y,sw,h,'rgba(127,208,255,.18)');}
  else{const s=P.skills[id];name=s.d.name;cdT=s.cdT;cd=s.cd;}
  if(fill>=0)box(x+2,y+h-5,(sw-4)*fill,3,id==='flask'?COL.orb:'#9fd8ff');
  txt(name,x+sw/2,y+30,12,'#ddd','center');txt(key,x+4,y+13,11,'#9fd8ff');if(extra)txt(extra,x+sw-4,y+h-6,12,'#7dff9a','right');if(cost)txt(cost,x+sw-4,y+h-6,11,'#8fb7ff','right');
  if(poor){ctx.fillStyle='rgba(20,30,70,.6)';ctx.fillRect(x,y,sw,h);}
  if(cdT>0){ctx.fillStyle='rgba(0,0,0,.65)';ctx.fillRect(x,y+h*(1-cdT/cd),sw,h*cdT/cd);if(id!=='flask'&&id!=='ult')txt(cdT.toFixed(1),x+sw/2,y+h-8,13,'#fff','center');}});
 /* 자동 칸 표시 */
 const am=G.autoMode,names=['ember','blades','spark','shade'].map((k,i)=>(i<am?'● ':'○ ')+D.auto[k].name);txt('자동 '+am+'칸  ['+D.auto.toggleKey.toUpperCase()+']',cx-260,by-126,12,'#ffd98a');txt(names.join('   '),cx-260+92,by-126,12,'#bbb');
 /* 구역·목표 */
 const z=MAP.zones[G.zi],nz=MAP.zones[G.zi+1];txt(D.layers[D.map.layer].name+' · '+(G.zi+1)+'/'+MAP.zones.length+' '+z.name,16,28,16,'#eee');
 let obj;if(G.boss)obj='▶ '+(G.boss.isBoss?'보스':'네임드')+' 처치';else if(G.clearT>0||G.state==='clear')obj='완료';else if(z.named!==undefined&&!z.cleared)obj='▶ 길 끝 방 · 네임드';else if(z.boss!==undefined)obj='▶ 원형 제단 · 보스';else obj='▶ 길을 따라 · 다음 '+(nz?nz.name:'');
 const left=G.enemies.filter(e=>zoneAt(e.hx===undefined?e.x:e.hx).i===G.zi).length;
 txt(obj,16,52,14,'#ffd34d');txt('이 구역 남은 적 '+left+' · '+fmtT(G.stats.time)+' · 사망 '+G.stats.deaths,16,74,12,'#aaa');
 /* 보스 체력 */
 if(G.boss&&!G.boss.dead){const b=G.boss,w=Math.min(700,VW-360);box(cx-w/2,22,w,16,'#000','#777');box(cx-w/2,22,w*b.hp/b.maxHp,16,b.isBoss?'#c0504a':'#d08a4a');if(b.d.phase2)box(cx-w/2+w*b.d.phase2.at,20,2,20,'#fff');
  if(b.d.stagger){const gk=b.groggyT>0?b.groggyT/b.d.stagger.dur:b.stg/b.stgMax;box(cx-w/2,41,w,6,'#000','#555');box(cx-w/2,41,w*gk,6,b.groggyT>0?'#fff3a8':'#e0b83a');if(b.groggyT>0)txt('무력화',cx,60,13,'#ffe066','center');}txt(b.name+(b.phase===2?' · 분노':''),cx,15,14,'#fff','center');}
 drawMinimap();
 /* 구역 안내 */
 if(G.banner){const a=Math.min(1,G.banner.t);ctx.globalAlpha=a;txt(G.banner.txt,cx,VH*.26,34,'#fff','center');if(G.banner.sub)txt(G.banner.sub,cx,VH*.26+30,16,'#ccc','center');ctx.globalAlpha=1;}
 txt('조작: '+(SET.ctrl==='mouse'?'마우스 이동':'WASD')+' (Esc에서 전환)',VW-12,VH-26,11,'rgba(255,255,255,.45)','right');txt(D.version+' · 그레이박스',VW-12,VH-10,11,'rgba(255,255,255,.45)','right');
}
/* 미니맵: 내 주변 2600 범위, 길·방 모양 그대로. 가 본 곳은 밝게, 안 가 본 곳은 흐리게 */
function drawMinimap(){const P=G.P,S=220,mx=VW-S-16,my=16,span=2600,k=S/span,ox=P.x-span/2,oy=P.y-span/2,X=x=>mx+(x-ox)*k,Y=y=>my+(y-oy)*k,hw=D.map.hw;
 ctx.save();box(mx,my,S,S,'rgba(0,0,0,.55)','#555');ctx.beginPath();ctx.rect(mx,my,S,S);ctx.clip();
 for(const pass of[0,1]){ctx.strokeStyle=ctx.fillStyle=pass?'rgba(150,160,175,.85)':'rgba(90,96,108,.35)';ctx.lineCap='round';
  for(const sg of MAP.segs){const a=MAP.nodes.find(n=>n.x===sg.ax&&n.y===sg.ay),b=MAP.nodes.find(n=>n.x===sg.bx&&n.y===sg.by),lit=a&&b&&a.seen&&b.seen;if(lit!==!!pass)continue;ctx.lineWidth=hw*2*k;ctx.beginPath();ctx.moveTo(X(sg.ax),Y(sg.ay));ctx.lineTo(X(sg.bx),Y(sg.by));ctx.stroke();}
  for(const r of MAP.rooms){if(!!r.seen!==!!pass)continue;ctx.beginPath();ctx.arc(X(r.x),Y(r.y),r.r*k,0,TAU);ctx.fill();}}
 if(G.arena){ctx.strokeStyle='#c0392b';ctx.lineWidth=2;ctx.beginPath();ctx.arc(X(G.arena.x),Y(G.arena.y),G.arena.r*k,0,TAU);ctx.stroke();}
 for(const e of G.enemies){if(Math.abs(e.x-P.x)>span/2||Math.abs(e.y-P.y)>span/2)continue;const el=e instanceof Elite,s=el?5:2;ctx.fillStyle=el?'#ff9a4a':(e.state==='idle'?'#a55':'#f55');ctx.fillRect(X(e.x)-s/2,Y(e.y)-s/2,s,s);}
 ctx.fillStyle='#5ab0ff';ctx.beginPath();ctx.arc(X(P.x),Y(P.y),3.5,0,TAU);ctx.fill();
 ctx.restore();box(mx,my,S,S,null,'#555');}
const fmtT=s=>Math.floor(s/60)+':'+String(Math.floor(s%60)).padStart(2,'0');
