/* ===== 04 월드: 길 따라가는 던전(통로 + 방). 구역은 왼쪽 → 오른쪽으로 이어진다 =====
   걸을 수 있는 곳 = 방(원) ∪ 통로(점과 점을 잇는 폭 hw*2 띠) ∪ 이음목(점마다 반경 hw 원). 그 밖은 어둠·바위 */
const MAP={zones:[],H:0,W:0,minY:0,maxY:0,nodes:[],segs:[],rooms:[],rocks:[]};
function buildMap(){const M=D.map,hw=M.hw;let x=0,maxY=0,minY=1e9;MAP.nodes=[];MAP.segs=[];MAP.rooms=[];
 MAP.zones=M.zones.map((z,i)=>{const o=Object.assign({},z,{i,x0:x,x1:x+z.w,cleared:false,started:false,rocks:(z.rocks||[]).map(r=>({x:x+r[0],y:r[1],r:r[2]}))});
  o.nodes=z.nodes.map((n,k)=>({x:x+n[0],y:n[1],r:n[2]||0,zi:i,k}));
  /* 다음 구역 첫 점과 같은 자리면 하나로 합친다(이음 중복 방지) */
  for(const n of o.nodes){const last=MAP.nodes[MAP.nodes.length-1];if(last&&Math.abs(last.x-n.x)<1&&Math.abs(last.y-n.y)<1){if(n.r>last.r)last.r=n.r;continue;}MAP.nodes.push(n);maxY=Math.max(maxY,n.y+(n.r||hw));minY=Math.min(minY,n.y-(n.r||hw));}
  x+=z.w;return o;});
 MAP.W=x;MAP.H=maxY+500;MAP.minY=minY;MAP.maxY=maxY;MAP.rocks=MAP.zones.flatMap(z=>z.rocks);
 MAP.nodes.forEach((n,i)=>{n.gi=i;if(n.r>0)MAP.rooms.push(n);const b=MAP.nodes[i+1];if(b)MAP.segs.push({ax:n.x,ay:n.y,bx:b.x,by:b.y,zi:n.zi});});}
const allRocks=()=>MAP.rocks;
/* 클릭한 곳이 길 밖이면 가장 가까운 길 위 점으로 */
function walkPoint(x,y){const o={x,y,r:16};projectWalk(o);return{x:o.x,y:o.y};}
const zoneAt=x=>{for(const z of MAP.zones)if(x<z.x1)return z;return MAP.zones[MAP.zones.length-1];};
/* 선분 위 가장 가까운 점 */
function segClosest(s,x,y){const dx=s.bx-s.ax,dy=s.by-s.ay,L=dx*dx+dy*dy||1;let t=((x-s.ax)*dx+(y-s.ay)*dy)/L;t=t<0?0:t>1?1:t;return{x:s.ax+dx*t,y:s.ay+dy*t};}
/* (x,y)에 반경 pad인 몸이 들어갈 수 있나 */
function inWalk(x,y,pad){const hw=D.map.hw;pad=pad||0;
 for(const r of MAP.rooms){if(Math.abs(r.x-x)>r.r+60)continue;const m=r.r-pad;if(m>0&&dist2(x,y,r.x,r.y)<=m*m)return true;}
 const m=hw-pad;if(m<=0)return false;
 for(const s of MAP.segs){if(x<Math.min(s.ax,s.bx)-hw-10||x>Math.max(s.ax,s.bx)+hw+10)continue;const c=segClosest(s,x,y);if(dist2(x,y,c.x,c.y)<=m*m)return true;}
 for(const n of MAP.nodes){if(Math.abs(n.x-x)>hw+10)continue;if(dist2(x,y,n.x,n.y)<=m*m)return true;}
 return false;}
/* 걸을 수 없는 곳이면 가장 가까운 걸을 수 있는 점으로 밀어낸다(벽을 따라 미끄러짐) */
function projectWalk(e){if(inWalk(e.x,e.y,e.r))return false;const hw=D.map.hw,pad=e.r;let best=null,bd=1e18;
 const cand=(cx,cy,R)=>{const m=R-pad;if(m<=0)return;const dx=e.x-cx,dy=e.y-cy,d=Math.hypot(dx,dy)||1,k=Math.min(d,m)/d,px=cx+dx*k,py=cy+dy*k,dd=dist2(px,py,e.x,e.y);if(dd<bd){bd=dd;best={x:px,y:py};}};
 for(const r of MAP.rooms)if(Math.abs(r.x-e.x)<r.r+900)cand(r.x,r.y,r.r);
 for(const s of MAP.segs){if(e.x<Math.min(s.ax,s.bx)-900||e.x>Math.max(s.ax,s.bx)+900)continue;const c=segClosest(s,e.x,e.y);cand(c.x,c.y,hw);}
 if(best){e.x=best.x;e.y=best.y;}return true;}
function blocked(x,y){if(!inWalk(x,y,0))return true;for(const r of allRocks())if(dist2(x,y,r.x,r.y)<r.r*r.r)return true;return false;}
/* 보스방 잠금: 보스가 깨어 있으면 원형 방 밖으로 못 나감 */
function collide(e){projectWalk(e);
 if(G&&G.arena&&(e===G.P||e.inArena)){const A=G.arena,m=A.r-e.r-6,dx=e.x-A.x,dy=e.y-A.y,d=Math.hypot(dx,dy);if(d>m){e.x=A.x+dx/d*m;e.y=A.y+dy/d*m;}}
 for(const r of allRocks()){if(Math.abs(r.x-e.x)>r.r+e.r+4)continue;const dx=e.x-r.x,dy=e.y-r.y,m=r.r+e.r,d2=dx*dx+dy*dy;if(d2<m*m&&d2>0){const d=Math.sqrt(d2);e.x=r.x+dx/d*m;e.y=r.y+dy/d*m;}}}
/* 두 점 사이가 막히지 않았나(몸 반경 pad 기준, 30 간격 표본) */
function lineClear(ax,ay,bx,by,pad){const L=Math.hypot(bx-ax,by-ay),n=Math.max(1,Math.ceil(L/30));for(let i=1;i<=n;i++){const t=i/n;if(!inWalk(ax+(bx-ax)*t,ay+(by-ay)*t,pad))return false;}return true;}
const nearestNode=(x,y)=>{let bi=0,bd=1e18;MAP.nodes.forEach((n,i)=>{const d=dist2(x,y,n.x,n.y);if(d<bd){bd=d;bi=i;}});return bi;};
/* 길 찾기(단순): 곧장 갈 수 있으면 곧장, 아니면 길 점들 중 보이는 가장 먼 점으로 */
function pathDir(ax,ay,bx,by,pad){pad=pad||16;if(lineClear(ax,ay,bx,by,pad))return{x:bx,y:by,direct:true};
 const i=nearestNode(ax,ay),j=nearestNode(bx,by),st=j>=i?1:-1;let wp=MAP.nodes[i];
 for(let k=i;k!==j+st;k+=st){const n=MAP.nodes[k];if(lineClear(ax,ay,n.x,n.y,pad))wp=n;else if(k!==i)break;}
 if(Math.abs(wp.x-ax)<8&&Math.abs(wp.y-ay)<8){const n=MAP.nodes[i+st];if(n)wp=n;}return{x:wp.x,y:wp.y};}
/* 적끼리 겹치지 않게(격자 해시) */
function separate(list){const C=64,grid=new Map();for(const e of list){const k=(Math.floor(e.x/C))+','+(Math.floor(e.y/C));let b=grid.get(k);if(!b)grid.set(k,b=[]);b.push(e);}
 for(const e of list){const cx=Math.floor(e.x/C),cy=Math.floor(e.y/C);for(let ix=-1;ix<=1;ix++)for(let iy=-1;iy<=1;iy++){const b=grid.get((cx+ix)+','+(cy+iy));if(!b)continue;for(const o of b){if(o===e)continue;const dx=e.x-o.x,dy=e.y-o.y,m=e.r+o.r,d2=dx*dx+dy*dy;if(d2<m*m&&d2>.01){const d=Math.sqrt(d2),push=(m-d)*.5,wE=o.r*o.r/(e.r*e.r+o.r*o.r);e.x+=dx/d*push*wE*2;e.y+=dy/d*push*wE*2;}}}}}
function zoneMul(z){const L=D.layers[D.map.layer];return{hp:L.hp*z.diff,dmg:L.dmg*z.diff};}
const MOBCLS={grunt:Grunt,archer:Archer,brute:Brute,pack:PackMob};
let PACK_ID=0;
function spawnMob(type,x,y,pack){const z=zoneAt(x),e=new MOBCLS[type](type,x,y,zoneMul(z));collide(e);e.hx=e.x;e.hy=e.y;e.pack=pack===undefined?(++PACK_ID):pack;e.state=pack===0?'chase':'idle';G.enemies.push(e);return e;}
/* 무리 배치: 통로를 따라 packSpacing마다 한 무리, 방에는 큰 무리. 정예 무리는 방에. 네임드·보스는 지정한 방 가운데(잠든 채) */
function populate(){const A=D.ai;
 for(const z of MAP.zones){const mix=Object.entries(z.mix||{});if(!mix.length&&!z.named&&!z.boss)continue;
  const pick=()=>{let s=0;for(const [,w] of mix)s+=w;let r=rnd()*s;for(const [t,w] of mix){r-=w;if(r<=0)return t;}return mix[0][0];};
  const putPack=(x,y,n,spread)=>{const id=++PACK_ID;for(let i=0;i<n;i++){const a=rnd()*TAU,d=rnd()*spread;spawnMob(pick(),x+Math.cos(a)*d,y+Math.sin(a)*d,id);}};
  const ns=z.nodes;
  if(mix.length){
   /* 통로: 점과 점 사이를 따라 일정 간격 */
   for(let k=0;k<ns.length-1;k++){const a=ns[k],b=ns[k+1],L=Math.hypot(b.x-a.x,b.y-a.y);for(let t=A.packSpacing*.6;t<L-60;t+=A.packSpacing){const f=t/L,x=a.x+(b.x-a.x)*f,y=a.y+(b.y-a.y)*f;if(z.i===0&&dist2(x,y,ns[0].x,ns[0].y)<500*500)continue;putPack(x,y,Math.round(rand(z.packSize[0],z.packSize[1])),70);}}
   /* 방 */
   ns.forEach((n,k)=>{if(n.r<=0||k===z.named||k===z.boss)return;if(z.i===0&&k===0)return;putPack(n.x,n.y,Math.round(rand(z.packSize[0],z.packSize[1]))+z.roomBonus,n.r*.55);});}
  /* 정예 무리: 방 안 */
  const rooms=ns.filter((n,k)=>n.r>0&&!(z.i===0&&k===0));for(let i=0;i<(z.elitePacks||0)&&rooms.length;i++){const n=rooms[i%rooms.length],id=++PACK_ID,a=rnd()*TAU;for(let j=0;j<4;j++)spawnMob('pack',n.x+Math.cos(a)*n.r*.4+rand(-40,40),n.y+Math.sin(a)*n.r*.4+rand(-40,40),id);}
  if(z.named!==undefined){const n=ns[z.named],e=new Elite(D.named,n.x,n.y,zoneMul(z),false);e.room=n;e.hx=n.x;e.hy=n.y;G.enemies.push(e);}
  if(z.boss!==undefined){const n=ns[z.boss],e=new Elite(D.boss,n.x,n.y,zoneMul(z),true);e.room=n;e.hx=n.x;e.hy=n.y;e.inArena=true;G.enemies.push(e);}}}
