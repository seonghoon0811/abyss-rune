/* ===== 04 월드: 구역(가로로 이어짐)·문·바위·충돌·스폰 ===== */
const MAP={zones:[],H:0,W:0};
function buildMap(){const M=D.map;let x=0;MAP.H=M.h;MAP.zones=M.zones.map((z,i)=>{const o=Object.assign({},z,{i,x0:x,x1:x+z.w,cleared:false,started:false,rocks:(z.rocks||[]).map(r=>({x:x+r[0],y:r[1],r:r[2]}))});x+=z.w;return o;});MAP.W=x;}
const allRocks=()=>MAP.zones.flatMap(z=>z.rocks);
/* 지금 갈 수 있는 오른쪽 끝: 아직 깨지 않은 구역의 오른쪽 문 */
function rightLimit(){for(const z of MAP.zones)if(!z.cleared)return z.x1;return MAP.W;}
function blocked(x,y){if(x<0||y<0||x>MAP.W||y>MAP.H)return true;for(const r of allRocks())if(dist2(x,y,r.x,r.y)<r.r*r.r)return true;return false;}
function collide(e,lo,hi){const w=D.map.wall;e.x=clamp(e.x,Math.max(w,lo)+e.r,Math.min(MAP.W-w,hi)-e.r);e.y=clamp(e.y,w+e.r,MAP.H-w-e.r);
 for(const z of MAP.zones){if(e.x<z.x0-200||e.x>z.x1+200)continue;for(const r of z.rocks){const dx=e.x-r.x,dy=e.y-r.y,m=r.r+e.r,d2=dx*dx+dy*dy;if(d2<m*m&&d2>0){const d=Math.sqrt(d2);e.x=r.x+dx/d*m;e.y=r.y+dy/d*m;}}}}
/* 적끼리 겹치지 않게(격자 해시) */
function separate(list){const C=64,grid=new Map();for(const e of list){const k=(Math.floor(e.x/C))+','+(Math.floor(e.y/C));let b=grid.get(k);if(!b)grid.set(k,b=[]);b.push(e);}
 for(const e of list){const cx=Math.floor(e.x/C),cy=Math.floor(e.y/C);for(let ix=-1;ix<=1;ix++)for(let iy=-1;iy<=1;iy++){const b=grid.get((cx+ix)+','+(cy+iy));if(!b)continue;for(const o of b){if(o===e)continue;const dx=e.x-o.x,dy=e.y-o.y,m=e.r+o.r,d2=dx*dx+dy*dy;if(d2<m*m&&d2>.01){const d=Math.sqrt(d2),push=(m-d)*.5,wE=o.r*o.r/(e.r*e.r+o.r*o.r);e.x+=dx/d*push*wE*2;e.y+=dy/d*push*wE*2;}}}}}
function zoneMul(z){const L=D.layers[D.map.layer];return{hp:L.hp*z.diff,dmg:L.dmg*z.diff};}
const MOBCLS={grunt:Grunt,archer:Archer,brute:Brute,pack:PackMob};
function spawnMob(type,x,y){const z=MAP.zones[G.zi],e=new MOBCLS[type](type,x,y,zoneMul(z));collide(e,z.x0,z.x1);G.enemies.push(e);return e;}
/* 플레이어에게서 떨어진 구역 안 위치 */
function spawnPoint(z,minD){const p=G.P;for(let k=0;k<30;k++){const x=rand(z.x0+80,z.x1-80),y=rand(80,MAP.H-80);if(dist2(x,y,p.x,p.y)>minD*minD&&!blocked(x,y))return{x,y};}return{x:z.x1-120,y:MAP.H/2};}
function spawnWave(z,w){for(const t in w.mobs){const grp=t==='pack'?spawnPoint(z,460):null;/* 정예 무리는 한 자리에 모여 나온다 */
  for(let i=0;i<w.mobs[t];i++){const pt=grp||spawnPoint(z,380),s=grp?55:30;spawnMob(t,pt.x+rand(-s,s),pt.y+rand(-s,s));}}
 if(w.named){const e=new Elite(D.named,z.x0+z.w*.65,MAP.H/2,zoneMul(z),false);G.enemies.push(e);G.boss=e;addNum(e.x,e.y-60,D.named.name,'#ffb36b',1.6);}
 if(w.boss){const e=new Elite(D.boss,z.x0+z.w*.62,MAP.H/2,zoneMul(z),true);G.enemies.push(e);G.boss=e;G.stats.bossTries++;addNum(e.x,e.y-90,D.boss.name,'#ff7a5a',2);}}
