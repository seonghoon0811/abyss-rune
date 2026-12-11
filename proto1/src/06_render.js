/* ===== 06 그리기: 월드(회색 박스) → HUD 와이어프레임. 색 규칙: 내 공격=청·백, 적 공격·예고=붉은색 ===== */
const COL={bg:'#1b1d22',grid:'#23262d',wall:'#3a3f4a',rock:'#4a505c',gate:'#c0392b',gateOpen:'#2e7d4f',player:'#e8f4ff',grunt:'#8a8f98',archer:'#9aa36b',brute:'#8f6f5a',pack:'#a29a86',packRim:'#d8b04a',orb:'#ffd98a',named:'#d08a4a',boss:'#c0504a',tele:'255,70,55'};
function render(){
 ctx.setTransform(DPR,0,0,DPR,0,0);ctx.fillStyle=COL.bg;ctx.fillRect(0,0,VW,VH);if(!G)return;
 const sx=(rnd()-.5)*G.shakeA,sy=(rnd()-.5)*G.shakeA;
 ctx.setTransform(DPR*ZOOM,0,0,DPR*ZOOM,DPR*(VW/2+sx-G.cam.x*ZOOM),DPR*(VH/2+sy-G.cam.y*ZOOM));
 drawWorld();
 ctx.setTransform(DPR,0,0,DPR,0,0);drawHud();
}
function drawWorld(){const w=D.map.wall,x0=G.cam.x-VW/2/ZOOM-100,x1=G.cam.x+VW/2/ZOOM+100;
 ctx.strokeStyle=COL.grid;ctx.lineWidth=1;ctx.beginPath();for(let x=Math.floor(x0/100)*100;x<x1;x+=100){ctx.moveTo(x,0);ctx.lineTo(x,MAP.H);}for(let y=0;y<=MAP.H;y+=100){ctx.moveTo(Math.max(0,x0),y);ctx.lineTo(Math.min(MAP.W,x1),y);}ctx.stroke();
 ctx.fillStyle=COL.wall;ctx.fillRect(0,0,MAP.W,w);ctx.fillRect(0,MAP.H-w,MAP.W,w);ctx.fillRect(0,0,w,MAP.H);ctx.fillRect(MAP.W-w,0,w,MAP.H);
 for(const z of MAP.zones){if(z.x1<x0-200||z.x0>x1+200)continue;
  ctx.fillStyle='rgba(255,255,255,.05)';ctx.font='700 64px sans-serif';ctx.textAlign='center';ctx.fillText(z.name,(z.x0+z.x1)/2,140);
  if(z.boss){ctx.strokeStyle='rgba(200,80,74,.25)';ctx.lineWidth=4;ctx.beginPath();ctx.arc(z.x0+z.w*.62,MAP.H/2,620,0,TAU);ctx.stroke();}
  if(z.i<MAP.zones.length-1){ctx.fillStyle=z.cleared?COL.gateOpen:COL.gate;ctx.globalAlpha=z.cleared?.35:.9;ctx.fillRect(z.x1-8,w,16,MAP.H-w*2);ctx.globalAlpha=1;}
  for(const r of z.rocks){ctx.fillStyle='rgba(0,0,0,.3)';ctx.beginPath();ctx.ellipse(r.x,r.y+r.r*.35,r.r,r.r*.5,0,0,TAU);ctx.fill();ctx.fillStyle=COL.rock;ctx.beginPath();ctx.arc(r.x,r.y,r.r,0,TAU);ctx.fill();}}
 /* 예고 장판: 바깥선 + 차오르는 안쪽 */
 for(const h of G.hazards){const k=1-Math.max(0,h.tele)/h.t0;ctx.strokeStyle=`rgba(${COL.tele},.9)`;ctx.lineWidth=3;ctx.fillStyle=`rgba(${COL.tele},${.12+.25*k})`;
  if(h.shape==='circle'){ctx.beginPath();ctx.arc(h.x,h.y,h.r,0,TAU);ctx.stroke();ctx.fill();ctx.beginPath();ctx.arc(h.x,h.y,h.r*k,0,TAU);ctx.fill();}
  else if(h.shape==='cone'){const a=h.arc*Math.PI/360;ctx.beginPath();ctx.moveTo(h.x,h.y);ctx.arc(h.x,h.y,h.range,h.ang-a,h.ang+a);ctx.closePath();ctx.stroke();ctx.fill();ctx.beginPath();ctx.moveTo(h.x,h.y);ctx.arc(h.x,h.y,h.range*k,h.ang-a,h.ang+a);ctx.closePath();ctx.fill();}
  else{ctx.save();ctx.translate(h.x,h.y);ctx.rotate(h.ang);ctx.strokeRect(0,-h.w/2,h.len,h.w);ctx.fillRect(0,-h.w/2,h.len,h.w);ctx.fillRect(0,-h.w/2,h.len*k,h.w);ctx.restore();}}
 for(const f of G.fx)if(f.k==='mark'){const k=1-f.t/f.t0;ctx.strokeStyle='rgba(160,220,255,.8)';ctx.lineWidth=2;ctx.beginPath();ctx.arc(f.x,f.y,f.r,0,TAU);ctx.stroke();ctx.fillStyle=`rgba(160,220,255,${.1+.2*k})`;ctx.beginPath();ctx.arc(f.x,f.y,f.r*k,0,TAU);ctx.fill();}
 /* 빛 방울 */
 for(const o of G.orbs){const k=.7+.3*Math.sin(G.t*6+o.x);ctx.fillStyle='rgba(255,217,138,.18)';ctx.beginPath();ctx.arc(o.x,o.y,16*k+6,0,TAU);ctx.fill();ctx.fillStyle=COL.orb;ctx.beginPath();ctx.arc(o.x,o.y,7,0,TAU);ctx.fill();}
 /* 적 */
 for(const e of G.enemies){const elite=e instanceof Elite;
  ctx.fillStyle='rgba(0,0,0,.35)';ctx.beginPath();ctx.ellipse(e.x,e.y+e.r*.6,e.r,e.r*.45,0,0,TAU);ctx.fill();
  /* 일반 몹 공격 준비: 붉은 예고 대신 몸이 살짝 부풀고 밝아지는 정도만 */
  const wind=!elite&&e.atkT>0,rr=wind?e.r*(e.type==='brute'?1.15:1.08):e.r;ctx.fillStyle=e.flash>0?'#ffffff':elite?(e.isBoss?COL.boss:COL.named):COL[e.type];ctx.beginPath();ctx.arc(e.x,e.y,rr,0,TAU);ctx.fill();if(wind){ctx.fillStyle='rgba(255,255,255,.22)';ctx.fill();}
  if(e.type==='pack'){ctx.strokeStyle=COL.packRim;ctx.lineWidth=3;ctx.beginPath();ctx.arc(e.x,e.y,rr+4,0,TAU);ctx.stroke();ctx.fillStyle=COL.packRim;ctx.font='800 13px sans-serif';ctx.textAlign='center';ctx.fillText(e.pd.icon+' '+e.pd.affix,e.x,e.y-e.r-14);}
  if(elite){ctx.strokeStyle=e.phase===2?'#ff9a4a':'#2a2a2a';ctx.lineWidth=4;ctx.stroke();if(e.roarT>0){ctx.strokeStyle='rgba(255,154,74,.6)';ctx.beginPath();ctx.arc(e.x,e.y,e.r+20+Math.sin(G.t*30)*6,0,TAU);ctx.stroke();}}
  if(elite&&e.groggyT>0){ctx.strokeStyle='#ffe066';ctx.lineWidth=3;for(let i=0;i<3;i++){const a=G.t*4+i*TAU/3;ctx.beginPath();ctx.arc(e.x+Math.cos(a)*e.r*.7,e.y-e.r-12+Math.sin(a)*5,4,0,TAU);ctx.stroke();}}
  if(e.stun>0){ctx.fillStyle='#ffe066';ctx.font='700 14px sans-serif';ctx.textAlign='center';ctx.fillText('기절',e.x,e.y-e.r-8);}
  else if(!elite&&e.hp<e.maxHp){ctx.fillStyle='#000';ctx.fillRect(e.x-e.r,e.y-e.r-8,e.r*2,4);ctx.fillStyle='#d24b3f';ctx.fillRect(e.x-e.r,e.y-e.r-8,e.r*2*e.hp/e.maxHp,4);}}
 /* 화살: 빛나는 구슬(탄막 느낌) 대신 가는 화살 선 */
 for(const p of G.projs){const L=D.enemies.archer.arrowLen||26,c=Math.cos(p.ang),s=Math.sin(p.ang);ctx.strokeStyle='#d9c9a8';ctx.lineWidth=2;ctx.beginPath();ctx.moveTo(p.x-c*L,p.y-s*L);ctx.lineTo(p.x,p.y);ctx.stroke();ctx.fillStyle='#e8e0cc';ctx.beginPath();ctx.moveTo(p.x+c*5,p.y+s*5);ctx.lineTo(p.x-s*3,p.y+c*3);ctx.lineTo(p.x+s*3,p.y-c*3);ctx.fill();}
 /* 마우스 이동 목표 */
 if(ATK_T&&!ATK_T.dead&&!BOT){ctx.strokeStyle='rgba(255,224,102,.7)';ctx.lineWidth=2;ctx.beginPath();ctx.arc(ATK_T.x,ATK_T.y,ATK_T.r+6,0,TAU);ctx.stroke();}
 if(MOVE_T&&!BOT){ctx.strokeStyle='rgba(159,216,255,.5)';ctx.lineWidth=2;ctx.beginPath();ctx.arc(MOVE_T.x,MOVE_T.y,8,0,TAU);ctx.stroke();}
 /* 플레이어 */
 const P=G.P;ctx.fillStyle='rgba(0,0,0,.4)';ctx.beginPath();ctx.ellipse(P.x,P.y+P.r*.6,P.r,P.r*.45,0,0,TAU);ctx.fill();
 ctx.globalAlpha=P.iframe>0?.55:1;ctx.fillStyle=P.flash>0?'#ff6b5e':COL.player;ctx.beginPath();ctx.arc(P.x,P.y,P.r,0,TAU);ctx.fill();
 ctx.fillStyle='#5ab0ff';ctx.beginPath();ctx.moveTo(P.x+Math.cos(P.face)*(P.r+12),P.y+Math.sin(P.face)*(P.r+12));ctx.lineTo(P.x+Math.cos(P.face+2.5)*P.r*.8,P.y+Math.sin(P.face+2.5)*P.r*.8);ctx.lineTo(P.x+Math.cos(P.face-2.5)*P.r*.8,P.y+Math.sin(P.face-2.5)*P.r*.8);ctx.fill();ctx.globalAlpha=1;
 /* 자동 칸: 서리 칼날·잿불 구슬 */
 const AK=P.auto,B=D.auto.blades;if(AK.bladeOn){ctx.fillStyle=B.col;for(let i=0;i<B.n;i++){const a=AK.bladeAng+i*TAU/B.n,bx=P.x+Math.cos(a)*B.radius,by=P.y+Math.sin(a)*B.radius;ctx.save();ctx.translate(bx,by);ctx.rotate(a+Math.PI/2);ctx.beginPath();ctx.moveTo(0,-B.bladeR);ctx.lineTo(5,0);ctx.lineTo(0,B.bladeR);ctx.lineTo(-5,0);ctx.closePath();ctx.fill();ctx.restore();}}
 for(const m of G.mine){ctx.fillStyle='rgba(232,132,58,.3)';ctx.beginPath();ctx.arc(m.x,m.y,m.r+6,0,TAU);ctx.fill();ctx.fillStyle=D.auto.ember.col;ctx.beginPath();ctx.arc(m.x,m.y,m.r,0,TAU);ctx.fill();}
 if(P.skills.whirl.active){ctx.strokeStyle='rgba(127,208,255,.5)';ctx.lineWidth=3;ctx.beginPath();ctx.arc(P.x,P.y,D.skills.whirl.radius,G.t*14,G.t*14+4);ctx.stroke();}
 /* 이펙트 */
 for(const f of G.fx){if(f.k==='p'){ctx.fillStyle=f.col;ctx.globalAlpha=Math.min(1,f.t*3);ctx.fillRect(f.x-f.s/2,f.y-f.s/2,f.s,f.s);ctx.globalAlpha=1;}
  else if(f.k==='ring'){const k=1-f.t/f.t0;ctx.strokeStyle=f.col;ctx.globalAlpha=1-k;ctx.lineWidth=4;ctx.beginPath();ctx.arc(f.x,f.y,f.r*(.7+.3*k),0,TAU);ctx.stroke();ctx.globalAlpha=1;}
  else if(f.k==='chain'){ctx.strokeStyle=f.col;ctx.globalAlpha=f.t/f.t0;ctx.lineWidth=3;ctx.beginPath();f.pts.forEach((q,i)=>{const jx=i&&i<f.pts.length?rand(-6,6):0,jy=i?rand(-6,6):0;i?ctx.lineTo(q[0]+jx,q[1]+jy):ctx.moveTo(q[0],q[1]);});ctx.stroke();ctx.globalAlpha=1;}
  else if(f.k==='arc'){const k=1-f.t/f.t0,a=f.arc*Math.PI/360;ctx.fillStyle=f.col;ctx.globalAlpha=.55*(1-k);ctx.beginPath();ctx.moveTo(f.x,f.y);ctx.arc(f.x,f.y,f.range,f.ang-a,f.ang+a);ctx.closePath();ctx.fill();ctx.globalAlpha=1;}}
 ctx.textAlign='center';for(const n of G.nums){ctx.globalAlpha=Math.min(1,n.t*3);ctx.font=`800 ${Math.round(15*n.s)}px sans-serif`;ctx.lineWidth=3;ctx.strokeStyle='#000';ctx.strokeText(n.txt,n.x,n.y);ctx.fillStyle=n.col;ctx.fillText(n.txt,n.x,n.y);}ctx.globalAlpha=1;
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
