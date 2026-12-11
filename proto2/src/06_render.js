/* ===== 06 그리기: 3D 쿼터뷰 월드(three.js, 그레이박스) + 2D 덧그림(예고·효과·숫자·HUD)
   색 규칙: 내 공격 = 청·백, 적 공격 예고 = 붉은색, 정예 = 금색. 어둠 속 내 불빛(Q1 분위기 확인용) ===== */
const COL={wall:'#3a3f4a',rock:'#4a505c',gate:'#c0392b',gateOpen:'#2e7d4f',player:'#e8f4ff',grunt:'#8a8f98',archer:'#9aa36b',brute:'#8f6f5a',pack:'#a29a86',packRim:'#d8b04a',orb:'#ffd98a',named:'#d08a4a',boss:'#c0504a',tele:'255,70,55'};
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
const MATC={};
function mat(col,em){const k=col+'|'+(em||'');if(!MATC[k])MATC[k]=new THREE.MeshLambertMaterial({color:col,emissive:em||0x000000});return MATC[k];}
function boxM(w,h,d,col){return new THREE.Mesh(new THREE.BoxGeometry(w,h,d),mat(col));}
function cylM(r1,r2,h,col,seg){return new THREE.Mesh(new THREE.CylinderGeometry(r1,r2,h,seg||8),mat(col));}

/* ---------- 땅·벽·문·바위·소품 ---------- */
const ZONECOL=[0x3a3833,0x3b372e,0x34383a,0x313338,0x382e30];
function build3dWorld(){if(!R3)return;const E=R3.env;while(E.children.length)E.remove(E.children[0]);R3.gates=[];vseed=99;
 const H=MAP.H,w=D.map.wall;
 for(const z of MAP.zones){
  const g=new THREE.Mesh(new THREE.PlaneGeometry(z.w,H),mat(ZONECOL[z.i%ZONECOL.length]));g.rotation.x=-Math.PI/2;g.position.set((z.x0+z.x1)/2,0,H/2);E.add(g);
  /* 땅 얼룩(단조로움 줄이기) */
  for(let k=0;k<30;k++){const r=25+vr()*55,p=new THREE.Mesh(new THREE.CircleGeometry(r,10),mat(vr()<.5?0x403d37:0x46423a));p.rotation.x=-Math.PI/2;p.position.set(z.x0+vr()*z.w,.5+vr()*.4,vr()*H);E.add(p);}
  for(const r of z.rocks){const m=new THREE.Mesh(new THREE.DodecahedronGeometry(r.r,0),mat(0x4a505c));m.scale.y=.75;m.position.set(r.x,r.r*.45,r.y);m.rotation.y=vr()*6;E.add(m);}
  props(z);
  if(z.i<MAP.zones.length-1){const gate=new THREE.Group();for(let y=w;y<H-w;y+=70){const bar=cylM(5,5,150,0x6b2a22,6);bar.position.set(0,75,y+35);gate.add(bar);}const top=boxM(14,14,H-w*2,0x3a2a24);top.position.set(0,150,H/2);gate.add(top);gate.position.set(z.x1,0,0);E.add(gate);R3.gates.push({z,g:gate});}
 }
 /* 바깥 벽: 위쪽(카메라 반대편)은 높게, 아래쪽은 낮게(시야 가림 방지) */
 const W=MAP.W,top=boxM(W,140,w,0x30343c);top.position.set(W/2,70,w/2);E.add(top);
 const bot=boxM(W,24,w,0x30343c);bot.position.set(W/2,12,H-w/2);E.add(bot);
 const lft=boxM(w,140,H,0x30343c);lft.position.set(w/2,70,H/2);E.add(lft);const rgt=boxM(w,140,H,0x30343c);rgt.position.set(W-w/2,70,H/2);E.add(rgt);
 /* 위쪽 벽 너머 어두운 실루엣(깊이감) */
 for(let x=0;x<W;x+=160+vr()*120){const h=120+vr()*260,m=boxM(60+vr()*90,h,60+vr()*60,0x15171b);m.position.set(x,h/2,-60-vr()*200);E.add(m);}
}
/* 구역 성격별 소품(충돌 없음, 가장자리 위주). 화로는 불빛 위치 후보 */
function props(z){const E=R3.env,H=MAP.H,edge=()=>vr()<.5?60+vr()*220:H-60-vr()*160,X=()=>z.x0+60+vr()*(z.w-120);z.braziers=[];
 const tree=(x,y)=>{const g=new THREE.Group(),t=cylM(5,9,90+vr()*50,0x3b3128,6);t.position.y=55;g.add(t);for(let i=0;i<3;i++){const b=cylM(2,4,50,0x3b3128,5);b.position.set(0,80+i*12,0);b.rotation.z=(vr()-.5)*2.2;b.rotation.y=vr()*6;g.add(b);}g.position.set(x,0,y);E.add(g);};
 const grave=(x,y)=>{const s=boxM(22,30+vr()*16,7,0x55575c);s.position.set(x,15,y);s.rotation.y=(vr()-.5)*.5;s.rotation.z=(vr()-.5)*.25;E.add(s);};
 const pillar=(x,y,h)=>{const p=cylM(16,18,h,0x4c4a46,8);p.position.set(x,h/2,y);E.add(p);};
 const fence=(x,y)=>{const g=new THREE.Group();for(let i=0;i<4;i++){const p=boxM(5,34,5,0x4a3a2a);p.position.set(i*26,17,0);g.add(p);}const r=boxM(84,4,4,0x4a3a2a);r.position.set(39,24,0);g.add(r);g.position.set(x,0,y);g.rotation.y=(vr()-.5)*.6;E.add(g);};
 const brazier=(x,y)=>{const b=cylM(14,8,34,0x3a3430,8);b.position.set(x,17,y);E.add(b);const f=new THREE.Mesh(new THREE.ConeGeometry(10,22,6),new THREE.MeshBasicMaterial({color:0xffa040}));f.position.set(x,45,y);E.add(f);z.braziers.push({x,y});};
 const wallSeg=(x,y,l)=>{const m=boxM(l,60+vr()*60,22,0x3d3f44);m.position.set(x,m.geometry.parameters.height/2,y);m.rotation.y=(vr()-.5)*.4;E.add(m);};
 const th=['field','farm','wall','yard','altar'][z.i]||'field';
 if(th==='field'){for(let i=0;i<9;i++)tree(X(),edge());for(let i=0;i<6;i++)grave(X(),edge());brazier(z.x0+z.w*.5,140);}
 if(th==='farm'){for(let i=0;i<8;i++)fence(X(),edge());for(let i=0;i<4;i++)tree(X(),edge());const hx=z.x0+z.w*.6;wallSeg(hx,150,180);wallSeg(hx-90,230,120);brazier(z.x0+z.w*.3,150);brazier(z.x0+z.w*.8,H-140);}
 if(th==='wall'){for(let i=0;i<7;i++)wallSeg(X(),edge(),80+vr()*140);for(let i=0;i<5;i++)pillar(X(),edge(),80+vr()*120);brazier(z.x0+z.w*.25,130);brazier(z.x0+z.w*.75,130);}
 if(th==='yard'){for(let i=0;i<16;i++)grave(X(),edge());for(let i=0;i<3;i++)tree(X(),edge());brazier(z.x0+z.w*.3,H/2-420);brazier(z.x0+z.w*.7,H/2+420);}
 if(th==='altar'){const cx=z.x0+z.w*.62,cy=H/2;for(let i=0;i<10;i++){const a=i/10*TAU;pillar(cx+Math.cos(a)*600,cy+Math.sin(a)*600,90+(i%3)*50);}const al=boxM(120,30,80,0x3a3436);al.position.set(cx,15,cy-520);E.add(al);brazier(cx-480,cy-360);brazier(cx+480,cy-360);brazier(cx-480,cy+360);brazier(cx+480,cy+360);}
}

/* ---------- 사람 모양 캐릭터(상자·원통 조립, 키 약 64 × 크기) ---------- */
function makeHuman(o){const s=o.s||1,g=new THREE.Group(),body=new THREE.MeshLambertMaterial({color:o.body}),skin=new THREE.MeshLambertMaterial({color:o.head||o.body}),dark=mat(o.dark||0x222222);
 const hips=new THREE.Group();hips.position.y=26;g.add(hips);
 const leg=(x)=>{const p=new THREE.Group();p.position.set(x,0,0);const m=new THREE.Mesh(new THREE.BoxGeometry(7,26,8),dark);m.position.y=-13;p.add(m);hips.add(p);return p;};
 const lL=leg(-5),lR=leg(5);
 const torso=new THREE.Group();hips.add(torso);const tm=new THREE.Mesh(new THREE.BoxGeometry(19,24,11),body);tm.position.y=12;torso.add(tm);
 const head=new THREE.Mesh(new THREE.SphereGeometry(7,10,8),skin);head.position.y=31;torso.add(head);
 const arm=(x)=>{const p=new THREE.Group();p.position.set(x,22,0);const m=new THREE.Mesh(new THREE.BoxGeometry(6,22,6),body);m.position.y=-11;p.add(m);torso.add(p);return p;};
 const aL=arm(-13),aR=arm(13);
 if(o.weapon==='sword'){const w=new THREE.Mesh(new THREE.BoxGeometry(3,34,5),mat(0xcfd8e6));w.position.set(0,-24,8);w.rotation.x=1.1;aR.add(w);const hd=new THREE.Mesh(new THREE.BoxGeometry(10,2,4),mat(0x6a5a40));hd.position.set(0,-21,2);aR.add(hd);}
 if(o.weapon==='club'){const w=new THREE.Mesh(new THREE.CylinderGeometry(3,7,34,6),mat(0x5a4632));w.position.set(0,-26,8);w.rotation.x=1.1;aR.add(w);}
 if(o.weapon==='bow'){const w=new THREE.Mesh(new THREE.TorusGeometry(15,1.5,4,12,Math.PI),mat(0x6a5030));w.position.set(0,-22,8);w.rotation.y=Math.PI/2;aL.add(w);}
 if(o.weapon==='axe'){const ax=new THREE.Group();ax.position.set(0,-22,0);ax.rotation.x=1.1;const h=new THREE.Mesh(new THREE.CylinderGeometry(2.5,2.5,44,6),mat(0x4a3a2a));h.position.y=-10;ax.add(h);const b=new THREE.Mesh(new THREE.BoxGeometry(4,16,16),mat(0x8a8f98));b.position.set(0,-28,8);ax.add(b);aR.add(ax);}
 if(o.horns){for(const sx of[-1,1]){const h=new THREE.Mesh(new THREE.ConeGeometry(2.5,12,5),mat(0xd8cfb8));h.position.set(sx*5,37,0);h.rotation.z=-sx*.6;torso.add(h);}}
 if(o.lantern){const l=new THREE.Mesh(new THREE.BoxGeometry(6,8,6),new THREE.MeshBasicMaterial({color:0xffd27a}));l.position.set(0,-24,0);aL.add(l);}
 if(o.cape){const c=new THREE.Mesh(new THREE.BoxGeometry(18,30,2),mat(o.cape));c.position.set(0,6,-7);torso.add(c);}
 if(o.rim){const r=new THREE.Mesh(new THREE.TorusGeometry(15,1.6,4,18),new THREE.MeshBasicMaterial({color:o.rim}));r.rotation.x=Math.PI/2;r.position.y=1;g.add(r);}
 const sh=new THREE.Mesh(new THREE.CircleGeometry(13,14),new THREE.MeshBasicMaterial({color:0x000000,transparent:true,opacity:.35,depthWrite:false}));sh.rotation.x=-Math.PI/2;sh.position.y=.8;g.add(sh);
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
function faceTo(m,a){m.g.rotation.y=Math.PI/2-a;}
function sync3d(dt){const seen=new Set(),list=[G.P,...G.enemies];
 for(const e of list){if(e.dead)continue;seen.add(e);let m=R3.meshes.get(e);if(!m){m=humanFor(e);R3.meshes.set(e,m);R3.ents.add(m.g);}
  m.g.position.set(e.x,0,e.y);const P=G.P,a=e===P?P.face:(e.atkT>0&&e.atkAng!==undefined?e.atkAng:Math.atan2(P.y-e.y,P.x-e.x));faceTo(m,a);animHuman(m,e,dt);
  if(e.atkT>0&&!(e instanceof Elite)){const k=1+.06*Math.sin(G.t*40);m.g.scale.setScalar(m.s*k);}else m.g.scale.setScalar(m.s);}
 for(const [e,m] of R3.meshes)if(!seen.has(e)){R3.ents.remove(m.g);R3.meshes.delete(e);}
 for(const gt of R3.gates){const open=gt.z.cleared;gt.g.position.y=lerp(gt.g.position.y,open?-160:0,Math.min(1,dt*3));}
 /* 현재 구역 근처 화로 불빛 */
 const z=MAP.zones[G.zi],bz=[...(z.braziers||[]),...((MAP.zones[G.zi+1]||{}).braziers||[])];R3.lights.forEach((l,i)=>{const b=bz[i];if(b){l.position.set(b.x,70,b.y);l.intensity=1.6+Math.sin(G.t*9+i)*.25;}else l.intensity=0;});}
let lastR=0;
function render(){ctx.setTransform(DPR,0,0,DPR,0,0);ctx.clearRect(0,0,VW,VH);
 if(!G){if(R3){R3.renderer.setClearColor(0x07080b);R3.renderer.clear();}return;}
 const now=performance.now(),dt=Math.min(.05,(now-(lastR||now))/1000);lastR=now;
 if(R3){if(G.built!==R3){build3dWorld();G.built=R3;R3.meshes.forEach(m=>R3.ents.remove(m.g));R3.meshes.clear();}
  const sx=(rnd()-.5)*G.shakeA,sy=(rnd()-.5)*G.shakeA,cx=G.cam.x+sx,cy=G.cam.y+sy,zk=1;
  R3.cam.position.set(cx,CAM.h*zk,cy+CAM.back*zk);R3.cam.lookAt(cx,0,cy);R3.cam.updateMatrixWorld();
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
 for(const e of G.enemies){if(e instanceof Elite)continue;const s=w2s(e.x,e.y,headY(e)),w=Math.max(18,scrR(e.x,e.y,e.r*2,0));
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
function drawHud(){const P=G.P,cx=VW/2,by=VH-24;
 /* 체력·경험치 */
 box(cx-260,by-96,520,18,'#000','#555');box(cx-260,by-96,520*P.hp/P.maxHp,18,'#c0392b');txt(Math.ceil(P.hp)+' / '+Math.round(P.maxHp),cx,by-82,13,'#fff','center');
 box(cx-260,by-74,520,5,'#000');box(cx-260,by-74,520*P.xp/xpNeed(P.lv),5,'#5ab0ff');txt('Lv '+P.lv,cx-268,by-82,13,'#9fd8ff','right');
 /* 스킬 칸 */
 const KN=KEYNAME(),slots=[['basic',KN.basic],['cleave',KN.cleave],['whirl',KN.whirl],['rush',KN.rush],['smash',KN.smash],['ult',KN.ult],['dash','Space'],['flask',KN.flask]],sw=64,gap=10,tw=slots.length*sw+(slots.length-1)*gap;
 slots.forEach(([id,key],i)=>{const x=cx-tw/2+i*(sw+gap),y=by-sw;box(x,y,sw,sw,'#15171b','#666');
  let name,cdT=0,cd=1,extra='',fill=-1;const Dd=D.player.dash,F=D.player.flask;
  if(id==='dash'){name='대시';cdT=P.dashCd;cd=Dd.cd;}
  else if(id==='ult'){name=P.skills.ult.d.name;const U=D.skills.ult;fill=P.ultG/U.gauge;if(fill>=1){extra='준비';}else{cdT=1-fill;cd=1;}}
  else if(id==='flask'){name='플라스크';extra='×'+Math.floor(P.flask);cdT=P.flask>=1?0:1;fill=P.flask<F.count?P.flask%1:-1;}
  else if(id==='basic'){name=P.skills.basic.d.name;}
  else{const s=P.skills[id];name=s.d.name;cdT=s.cdT;cd=s.cd;}
  if(fill>=0)box(x+2,y+sw-5,(sw-4)*fill,3,id==='flask'?COL.orb:'#9fd8ff');
  txt(name,x+sw/2,y+30,12,'#ddd','center');txt(key,x+4,y+13,11,'#9fd8ff');if(extra)txt(extra,x+sw-4,y+sw-6,12,'#7dff9a','right');
  if(cdT>0){ctx.fillStyle='rgba(0,0,0,.65)';ctx.fillRect(x,y+sw*(1-cdT/cd),sw,sw*cdT/cd);if(id!=='flask'&&id!=='ult')txt(cdT.toFixed(1),x+sw/2,y+sw-8,13,'#fff','center');}});
 /* 자동 칸 표시 */
 const am=G.autoMode,names=['ember','blades','spark','shade'].map((k,i)=>(i<am?'● ':'○ ')+D.auto[k].name);txt('자동 '+am+'칸  ['+D.auto.toggleKey.toUpperCase()+']',cx-260,by-104,12,'#ffd98a');txt(names.join('   '),cx-260+92,by-104,12,'#bbb');
 /* 구역·목표 */
 const z=MAP.zones[G.zi];txt(D.layers[D.map.layer].name+' · '+(G.zi+1)+'/'+MAP.zones.length+' '+z.name,16,28,16,'#eee');
 let obj;if(z.cleared)obj=G.zi<MAP.zones.length-1?'▶ 오른쪽 문으로 이동':'클리어!';else if(G.boss)obj='▶ '+(G.boss.isBoss?'보스':'네임드')+' 처치';else{const left=G.enemies.length+z.waves.slice(G.waveI).reduce((s,w)=>s+Object.values(w.mobs).reduce((a,b)=>a+b,0),0);obj='남은 적 '+left;}if(z.cleared&&G.zi>=MAP.zones.length-1)obj='완료';
 txt(obj,16,52,14,'#ffd34d');txt(fmtT(G.stats.time)+' · 사망 '+G.stats.deaths,16,74,12,'#aaa');
 /* 보스 체력 */
 if(G.boss&&!G.boss.dead){const b=G.boss,w=Math.min(700,VW-360);box(cx-w/2,22,w,16,'#000','#777');box(cx-w/2,22,w*b.hp/b.maxHp,16,b.isBoss?'#c0504a':'#d08a4a');if(b.d.phase2)box(cx-w/2+w*b.d.phase2.at,20,2,20,'#fff');
  if(b.d.stagger){const gk=b.groggyT>0?b.groggyT/b.d.stagger.dur:b.stg/b.stgMax;box(cx-w/2,41,w,6,'#000','#555');box(cx-w/2,41,w*gk,6,b.groggyT>0?'#fff3a8':'#e0b83a');if(b.groggyT>0)txt('무력화',cx,60,13,'#ffe066','center');}txt(b.name+(b.phase===2?' · 분노':''),cx,15,14,'#fff','center');}
 /* 미니맵 */
 const mw=220,mh=mw*MAP.H/MAP.W*3,mx=VW-mw-16,my=16,k=mw/MAP.W;box(mx,my,mw,mh,'rgba(0,0,0,.5)','#555');
 for(const zz of MAP.zones){box(mx+zz.x0*k,my,zz.w*k,mh,zz.i===G.zi?'rgba(90,176,255,.12)':null,'#333');if(zz.i<MAP.zones.length-1)box(mx+zz.x1*k-1,my,2,mh,zz.cleared?COL.gateOpen:COL.gate);}
 for(const e of G.enemies){ctx.fillStyle=e instanceof Elite?'#ff9a4a':'#c55';ctx.fillRect(mx+e.x*k-1,my+e.y*k*3-1,e instanceof Elite?4:2,e instanceof Elite?4:2);}
 ctx.fillStyle='#5ab0ff';ctx.fillRect(mx+P.x*k-2,my+P.y*k*3-2,5,5);
 /* 구역 안내 */
 if(G.banner){const a=Math.min(1,G.banner.t);ctx.globalAlpha=a;txt(G.banner.txt,cx,VH*.26,34,'#fff','center');if(G.banner.sub)txt(G.banner.sub,cx,VH*.26+30,16,'#ccc','center');ctx.globalAlpha=1;}
 txt('조작: '+(SET.ctrl==='mouse'?'마우스 이동':'WASD')+' (Esc에서 전환)',VW-12,VH-26,11,'rgba(255,255,255,.45)','right');txt(D.version+' · 그레이박스',VW-12,VH-10,11,'rgba(255,255,255,.45)','right');
}
const fmtT=s=>Math.floor(s/60)+':'+String(Math.floor(s%60)).padStart(2,'0');
