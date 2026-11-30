/* ================= 적 갱신 ================= */
function bossAI(e,dt,dx,dy,sl){
 e.atkT-=dt;e.patT-=dt;
 if(P._lx!==undefined&&dt>0){const k=Math.min(1,dt*8),vx=(P.x-P._lx)/dt,vy=(P.y-P._ly)/dt,o=P._pv||{x:0,y:0};P._pv={x:o.x+(vx-o.x)*k,y:o.y+(vy-o.y)*k};}P._lx=P.x;P._ly=P.y;/* 집중 포화 예측용 이동 속도 */
 if(!e.enr&&e.hp<e.maxHp*.4){e.enr=true;e.spd*=1.3;setBanner(e.name+' · 격노');S.shake=12;SFX('boss');}
 const enr=e.enr?.68:1;
 if(e.slamTo){e.slamTo.t-=dt;if(e.slamTo.t<=0){e.x=e.slamTo.x;e.y=e.slamTo.y;e.slamTo=null;burst(e.x,e.y,e.color,24);}}
 if(e.spiral>0){e.spiral-=dt;e.spA+=dt*4;e.spTick-=dt;if(e.spTick<=0){e.spTick=.065;for(const k of [0,Math.PI,Math.PI/2,-Math.PI/2])shoot(e.x,e.y,Math.cos(e.spA+k),Math.sin(e.spA+k),230,e.dmg*.55,6,e.color);}}
 if(e.brand){e.brand.t-=dt;if(e.brand.t<=0){e.brand.t=.5;e.brand.n--;S.estrikes.push({x:P.x,y:P.y,t:1.0,max:1.0,R:72,dmg:e.dmg*.9,brand:1});SFX('eshot');if(e.brand.n<=0)e.brand=null;}}
 if(e.barr){e.barr.t-=dt;if(e.barr.t<=0){e.barr.t=.55;e.barr.n--;const pv=P._pv||{x:0,y:0},lead=.4,tx=P.x+pv.x*lead,ty=P.y+pv.y*lead,b=Math.atan2(ty-e.y,tx-e.x);for(let i=0;i<7;i++){const a=b+(i-3)*.11;shoot(e.x,e.y,Math.cos(a),Math.sin(a),280,e.dmg*.45,6,e.color);}SFX("eshot");if(e.barr.n<=0)e.barr=null;}}
 if(e.vol){e.vol.t-=dt;if(e.vol.t<=0){e.vol.t=.26;e.vol.n--;const b=Math.atan2(P.y-e.y,P.x-e.x);for(let i=0;i<9;i++){const a=b+(i-4)*.13;shoot(e.x,e.y,Math.cos(a),Math.sin(a),330,e.dmg*.6,6,e.color);}SFX('eshot');if(e.vol.n<=0)e.vol=null;}}
 if(e.charge>0){e.charge-=dt;e.vx=e.cdx*640;e.vy=e.cdy*640;if(e.charge<=0&&e.chainN>0){e.chainN--;const a=Math.atan2(P.y-e.y,P.x-e.x);e.cdx=Math.cos(a);e.cdy=Math.sin(a);e.windup=.32;}return;}
 if(e.windup>0){e.windup-=dt;e.vx=0;e.vy=0;if(e.windup<=0)e.charge=.55;return;}
 if(e.cast>0){e.cast-=dt;e.vx=e.vy=0;return;}
 const s=Math.max(sl,.6);e.vx=dx*e.spd*s;e.vy=dy*e.spd*s;
 if(e.atkT<=0){e.atkT=Math.max(1.2,2.4-gsIdx()*.006)*enr;const n=14+Math.min(18,S.act*2),off=rand(0,TAU);for(let i=0;i<n;i++){const a=off+i*TAU/n;shoot(e.x,e.y,Math.cos(a),Math.sin(a),170+Math.min(140,gsIdx()),e.dmg*.7,7,e.color);}}
 if(e.patT<=0){e.patT=(e.mid?4.2:3.3)*BOSS_K.pat*enr*rand(.85,1.15);bossPattern(e,e.pats[e.pi++%e.pats.length],dx,dy);if(e.fin&&e.enr&&!e.dbl)e.dbl=.9;}
 if(e.dbl>0){e.dbl-=dt;if(e.dbl<=0){e.dbl=0;const k2=['brand','barrage','meteor','spiral'][Math.floor(Math.random()*4)];bossPattern(e,k2,dx,dy);}}/* 최종 보스 격노: 패턴 두 개를 겹쳐 씀 */
}
function bossPattern(e,k,dx,dy){
 const D=e.dmg;e.castRT=S.t;
 if(k==='shotgun')e.vol={n:e.enr?4:3,t:0};
 else if(k==='brand')e.brand={n:e.enr?6:5,t:0};/* 낙인: 플레이어가 지금 선 자리에 0.5초 간격으로 예고 장판 */
 else if(k==='barrage')e.barr={n:3,t:0};/* 집중 포화: 플레이어가 움직이는 방향을 예측해 부채꼴 3회 */
 else if(k==='cross'){const a0=Math.random()<.5?0:Math.PI/4;for(let r=0;r<2;r++)for(let i=0;i<4;i++){const a=a0+i*Math.PI/2+(r?Math.PI/4:0);for(let j=1;j<=7;j++)S.estrikes.push({x:P.x+Math.cos(a)*j*46,y:P.y+Math.sin(a)*j*46,t:1+r*.8,max:1+r*.8,R:30,dmg:D*.7});}S.estrikes.push({x:P.x,y:P.y,t:1,max:1,R:34,dmg:D*.7});}
 else if(k==='chase'){for(let i=0;i<(e.enr?7:5);i++){const a=i*TAU/(e.enr?7:5);S.eproj.push({x:e.x+Math.cos(a)*40,y:e.y+Math.sin(a)*40,vx:Math.cos(a)*90,vy:Math.sin(a)*90,dmg:D*.6,r:9,color:e.color,life:6,home:110});}}
 else if(k==='checker'){const c=56;for(let gx=-3;gx<=3;gx++)for(let gy=-3;gy<=3;gy++){const odd=(gx+gy+4)%2;S.estrikes.push({x:P.x+gx*c,y:P.y+gy*c,t:1.1+odd*.9,max:1.1+odd*.9,R:30,dmg:D*.75});}}
 else if(k==='slam'){const tx=P.x,ty=P.y;S.estrikes.push({x:tx,y:ty,t:1.1,max:1.1,R:110,dmg:D*1.3,big:1});e.slamTo={x:tx,y:ty,t:1.1};e.cast=1.2;}
 else if(k==='beamline'){const a0=Math.atan2(P.y-e.y,P.x-e.x);S.ebeams.push({b:e,a:a0,n:e.enr?2:1,t:-.85,dur:.9,rs:0,len:700,w:30,dmg:D*1.1,col:e.color});e.cast=1.6;}
 else if(k==='rings'){for(let w=0;w<3;w++){const o=w*.13+rand(0,.3),n=14+w*2;for(let i=0;i<n;i++){const a=o+i*TAU/n;shoot(e.x,e.y,Math.cos(a),Math.sin(a),150+w*55,D*.5,6,e.color);}}SFX('eshot');}
 else if(k==='clones'){for(let i=0;i<2;i++){const c=spawnEnemy(pickType(),true,e.x+rand(-80,80),e.y+rand(-80,80));c.name=e.name.replace('수호자 · ','')+'의 분신';c.hp=c.maxHp=e.maxHp*.08;c.color=e.color;}burst(e.x,e.y,e.color,24);}
 else if(k==='cage'){/* 플레이어를 강제로 움직이지 않음: 바닥 예고로 빠져나가게 */const cx=P.x,cy=P.y;for(let i=0;i<12;i++){const a=i*TAU/12;S.estrikes.push({x:cx+Math.cos(a)*150,y:cy+Math.sin(a)*150,t:1.2,max:1.2,R:52,dmg:D*.8});}S.estrikes.push({x:cx,y:cy,t:1.9,max:1.9,R:120,dmg:D*1.1,big:1});}
 else if(k==='mines'){for(let i=0;i<10;i++)S.estrikes.push({x:P.x+rand(-260,260),y:P.y+rand(-260,260),t:rand(1.1,1.7),max:1.7,R:62,dmg:D*.9});}
 else if(k==='wave'||k==='quake'){const n=k==='quake'?5:3;for(let i=0;i<n;i++)S.ewaves.push({x:e.x,y:e.y,r:e.r,spd:k==='quake'?330:270,max:620,w:24,dmg:D*.85,delay:i*.5,col:e.color,hit:false,gap:Math.atan2(P.y-e.y,P.x-e.x)+(i%2?1:-1)*rand(.6,1.4),gw:.32});e.cast=.5;S.shake=10;}
 else if(k==='laser'){const n=e.enr?4:3,a0=Math.atan2(P.y-e.y,P.x-e.x);S.ebeams.push({b:e,a:a0+.5,n,t:-1,dur:2.8,rs:(Math.random()<.5?-1:1)*.5,len:540,w:24,dmg:D*.8,col:e.color});e.cast=3.6;}
 else if(k==='meteor'){for(let i=0;i<8;i++){const a=rand(0,TAU),r=i?rand(40,220):0;S.estrikes.push({x:P.x+Math.cos(a)*r,y:P.y+Math.sin(a)*r,t:.9+i*.14,max:1.4,R:84,dmg:D*1.1,big:1});}}
 else if(k==='charge3'){e.chainN=2;e.windup=.55;e.cdx=dx;e.cdy=dy;}
 else if(k==='teleport'){burst(e.x,e.y,e.color,20);const a=Math.atan2(P.dy,P.dx)+Math.PI;e.x=P.x+Math.cos(a)*95;e.y=P.y+Math.sin(a)*95;burst(e.x,e.y,e.color,20);S.estrikes.push({x:e.x,y:e.y,t:.65,max:.65,R:140,dmg:D*1.2});e.cast=.7;}
 else if(k==='spiral'){e.spiral=2.6;e.spTick=0;}
 else if(k==='summon'){const n=e.mid?8:12;for(let i=0;i<n;i++){const a=i*TAU/n;spawnEnemy(pickType(),false,e.x+Math.cos(a)*90,e.y+Math.sin(a)*90);}if(!e.mid)for(let i=0;i<2;i++)spawnEnemy(pickType(),true,e.x+rand(-60,60),e.y+rand(-60,60));S.fx.push({k:'ring',x:e.x,y:e.y,R:110,life:.5,max:.5,color:e.color});}
 else if(k==='frost'){const o=rand(0,TAU);for(let i=0;i<26;i++){const a=o+i*TAU/26;shoot(e.x,e.y,Math.cos(a),Math.sin(a),150,D*.55,8,'#bfe8ff',1.5);}}
 else if(k==='lava'){for(let i=0;i<10;i++)S.estrikes.push({x:P.x+rand(-160,160),y:P.y+rand(-160,160),t:rand(.8,1.3),max:1.3,R:74,dmg:D*.85});}
 else if(k==='poison'){for(let i=0;i<8;i++){const a=i*TAU/8,r=rand(60,200);S.epools.push({x:P.x+Math.cos(a)*r,y:P.y+Math.sin(a)*r,r:58,life:5,max:5,dps:D*.7,col:'#80d040',k:'poison',warn:.9});}}
 else if(k==='storm'){for(let i=0;i<12;i++)S.estrikes.push({x:P.x+rand(-240,240),y:P.y+rand(-240,240),t:rand(.6,1.4),max:1.4,R:56,dmg:D*.9,zap:1});}
 SFX('bosscast');
}
/* v0.9.40 공정성 규칙: 바닥 예고는 '반지름+몸통'을 이동속도 75%로 빠져나갈 시간 + 0.15초 이상 */
function fairTele(){const v=Math.max(120,P.stats.speed*.75);for(const s of S.estrikes){if(s.fair)continue;s.fair=1;const need=(s.R+P.r)/v+.15;if(s.t<need){s.max+=need-s.t;s.t=need;}}}
function updateBossFx(dt){fairTele();
 for(const w of S.ewaves){if(w.delay>0){w.delay-=dt;continue;}w.r+=w.spd*dt;const d=Math.hypot(P.x-w.x,P.y-w.y);if(!w.hit&&Math.abs(d-w.r)<w.w/2+P.r){const pa=Math.atan2(P.y-w.y,P.x-w.x),ga=w.gap!=null?Math.abs(((pa-w.gap+Math.PI*3)%TAU)-Math.PI):9;if(ga>w.gw){w.hit=true;hurtPlayer(w.dmg,w.x,w.y);}}}
 S.ewaves=S.ewaves.filter(w=>w.r<w.max);
 for(const b of S.ebeams){b.t+=dt;if(b.b.dead){b.t=b.dur;continue;}if(b.t>0){b.a+=b.rs*dt;for(let i=0;i<b.n;i++){const a=b.a+i*TAU/b.n,cx=Math.cos(a),cy=Math.sin(a),px=P.x-b.b.x,py=P.y-b.b.y,al=px*cx+py*cy,pe=Math.abs(-px*cy+py*cx);if(al>0&&al<b.len&&pe<b.w/2+P.r)hurtPlayer(b.dmg,b.b.x,b.b.y);}}}
 S.ebeams=S.ebeams.filter(b=>b.t<b.dur);
 for(const q of S.epools){q.life-=dt;if(q.warn>0){q.warn-=dt;continue;}if((P.x-q.x)**2+(P.y-q.y)**2<(q.r+P.r*.5)**2&&P.dashT<=0){P.hp-=q.dps*dt*P.stats.taken*armorK();S.hurt=Math.max(S.hurt,.08);if(q.k==='poison')slowPlayer(.2);}}
 S.epools=S.epools.filter(q=>q.life>0);
}
const CC_IMM=BALANCE.CC_IMM;
const LEAP=BALANCE.LEAP;
function updateEnemies(dt){
 const far=Math.hypot(VW,VH)*.9+220,kd=Math.pow(.002,dt);
 for(const e of S.enemies){
  if(e.dead)continue;
  const T=ETYPES[e.type]||{};
  e.flash-=dt;e.slowT-=dt;e.freezeT-=dt;e.ph+=dt*8;
  if(e.bleedT>0){e.bleedT-=dt;e.btick=(e.btick||0)-dt;if(e.btick<=0){e.btick=.5;const bd=e.bleed*.5;e.hp-=bd;if(S.nums.length<90)S.nums.push({x:e.x,y:e.y-e.r,v:Math.round(bd),life:.5,crit:false,bl:1});if(e.hp<=0){kill(e);continue;}}}
  if(e.burnT>0||e.poisT>0){e.burnT-=dt;e.poisT-=dt;e.dtick=(e.dtick||0)-dt;if(e.dtick<=0){e.dtick=.5;let v=0;if(e.burnT>0)v+=e.burn;if(e.poisT>0)v+=e.pois;else{e.pois=0;e.pStk=0;}if(e.burnT<=0)e.burn=0;if(v>0){e.hp-=v;if(S.nums.length<90)S.nums.push({x:e.x+rand(-8,8),y:e.y-e.r,v:Math.round(v),life:.5,crit:false,dc:e.burnT>0?'#ff9a4a':'#8be07a'});if(e.hp<=0){kill(e);continue;}}}}
  if(e.doomT>0){e.doomT-=dt;if(e.doomT<=0){const v=e.doomD||0;e.hp-=v;if(S.fx.length<480)S.fx.push({k:'ring',x:e.x,y:e.y,R:e.r*2.4,life:.35,max:.35,color:'#b07aff'});if(S.nums.length<90)S.nums.push({x:e.x,y:e.y-e.r-10,v:Math.round(v),life:.7,crit:false,dc:'#c9a0ff'});if(e.hp<=0){kill(e);continue;}}}
  if(!e.boss){/* v0.10.20 제어 내성: 둔화·빙결·강한 넉백을 짧은 시간에 1.6초 넘게 받으면 2.5초 동안 제어 면역 + 이동 속도 ×1.15(붉은 고리). 강한 스킬 하나로 몹이 영영 못 다가오는 것 방지. 수치 data/balance.json CC_IMM */
   if(e.ccImm>0)e.ccImm-=dt;else{const cc=e.freezeT>0||e.slowT>0||(e.kbx*e.kbx+e.kby*e.kby)>CC_IMM.kb*CC_IMM.kb;e.ccA=cc?(e.ccA||0)+dt:Math.max(0,(e.ccA||0)-dt*CC_IMM.decay);
    if(e.ccA>=CC_IMM.lim){e.ccImm=CC_IMM.dur;e.ccA=0;e.freezeT=0;e.slowT=0;e.kbx*=.2;e.kby*=.2;}}}
  const sl=(e.freezeT>0?0:e.slowT>0?(e.boss||e.named?CC_RES.slow:.5):1)*(e.ccImm>0?CC_IMM.spd:1);
  let dx=P.x-e.x,dy=P.y-e.y;const d=Math.hypot(dx,dy)||1;dx/=d;dy/=d;e.fa=Math.atan2(dy,dx);
  let vx,vy;
  if(e.named)namedAI(e,dt,d);
  if(e.boss){bossAI(e,dt,dx,dy,sl);vx=e.vx;vy=e.vy;}
  else{
   let mx=dx,my=dy;
   if(!T.fly&&!T.ghost){const f=flowDir(e.x,e.y);if(f){mx=f[0];my=f[1];e.detour=0;}}
   if(e.detour>0){e.detour-=dt;const a=e.dsign*1.25,c=Math.cos(a),s=Math.sin(a);mx=dx*c-dy*s;my=dx*s+dy*c;}
   if(T.ranged){const keep=T.keep||220,w=d>keep+20?1:d<keep-60?-.6:0;vx=mx*e.spd*w*sl;vy=my*e.spd*w*sl;e.shootT-=dt*(sl>0?1:0);
    if(e.shootT<=0&&d<MOB_SHOT.range){e.shootT=T.ranged.cd*MOB_SHOT.cd*rand(.85,1.15);if(S.eproj.length>=MOB_SHOT.max){e.shootT*=.5;}else{const R=T.ranged,nn=R.n||1,b0=Math.atan2(dy,dx);if(R.mode==='lob'){if(S.estrikes.filter(q=>q.mob).length>=MOB_TELE.max){e.shootT=1;}else{const lx=P.x+P.dx*rand(20,70)+rand(-30,30),ly=P.y+P.dy*rand(20,70)+rand(-30,30);S.estrikes.push({x:lx,y:ly,t:1.15,max:1.15,R:(R.aoe||60)*MOB_TELE.r,dmg:e.dmg*1.3,mob:1});S.fx.push({k:'ring',x:e.x,y:e.y,R:22,life:.3,max:.3,color:R.col});e.shootT*=MOB_TELE.cd;}}
     else if(R.mode==='ring'){const o=rand(0,TAU),nn=Math.ceil((R.n||6)*.6);for(let k=0;k<nn;k++){const a=o+k*TAU/nn;mobShot(e.x,e.y,Math.cos(a),Math.sin(a),R.spd,e.dmg,R.r,R.col,R.slow);}}
     else if(R.mode==='burst'){e.burstN=Math.max(1,(R.burst||3)-1);e.burstT=0;}
     else for(let k=0;k<nn;k++){const a=b0+(k-(nn-1)/2)*.22;mobShot(e.x,e.y,Math.cos(a),Math.sin(a),R.spd*1.1,e.dmg,R.r,R.col,R.slow);}}}
    if(e.burstN>0){e.burstT-=dt;if(e.burstT<=0){e.burstT=.13;e.burstN--;const a=Math.atan2(dy,dx)+rand(-.06,.06);mobShot(e.x,e.y,Math.cos(a),Math.sin(a),T.ranged.spd*1.1,e.dmg*.8,T.ranged.r,T.ranged.col,T.ranged.slow);}}}
   else{vx=mx*e.spd*sl;vy=my*e.spd*sl;}
   if(T.charge&&sl>0){e.chT=(e.chT??rand(1,3))-dt;
    if(e.chD>0){e.chD-=dt;vx=Math.cos(e.chA)*e.spd*3.4;vy=Math.sin(e.chA)*e.spd*3.4;}
    else if(e.chW>0){e.chW-=dt;vx=vy=0;if(e.chW<=0)e.chD=.42;}
    else if(e.chT<=0&&d<320&&d>60){e.chT=rand(3,4.5);e.chW=.4;e.chA=Math.atan2(dy,dx);}}
   if(T.blink&&sl>0){e.blT=(e.blT??rand(2,5))-dt;if(e.blT<=0&&d<520){e.blT=rand(4,6);burst(e.x,e.y,e.color,6);const a=rand(0,TAU),rr=rand(120,190);e.x=P.x+Math.cos(a)*rr;e.y=P.y+Math.sin(a)*rr;burst(e.x,e.y,e.color,6);}}
   if(T.trail){e.trT=(e.trT||0)-dt;if(e.trT<=0&&S.epools.filter(q=>q.trail).length<MOB_SHOT.trail&&(e.x-P.x)**2+(e.y-P.y)**2<600*600){e.trT=1.6;S.epools.push({trail:1,x:e.x,y:e.y,r:e.r+6,life:1.8,max:1.8,dps:e.dmg*.9,col:T.trail==='fire'?'#ff6020':T.trail==='frost'?'#a0d0ff':'#80c040',k:T.trail});}}
   if(T.heavy&&sl>0){e.hvT=(e.hvT??rand(2,3))-dt;if(e.hvT<=0&&d<150){e.hvT=rand(3.5,4.5);S.estrikes.push({x:e.x+dx*40,y:e.y+dy*40,t:.9,max:.9,R:105,dmg:e.dmg*1.2});e.stunSelf=.9;}}
   if(e.stunSelf>0){e.stunSelf-=dt;vx=0;vy=0;}
   if(T.quake&&sl>0){e.qT=(e.qT??rand(3,5))-dt;if(e.qT<=0&&d<230){e.qT=rand(5,7);S.estrikes.push({x:e.x,y:e.y,t:.85,max:.85,R:120,dmg:e.dmg*1.1});}}
   if(T.summon&&sl>0){e.sumT-=dt;if(e.sumT<=0&&S.enemies.length<BALQ()+50){e.sumT=6.5;for(let i=0;i<3;i++)spawnEnemy(T.summon,false,e.x+rand(-40,40),e.y+rand(-40,40));S.fx.push({k:'ring',x:e.x,y:e.y,R:50,life:.4,max:.4,color:'#b080ff'});}}
   if(T.leap){/* v0.10.21 도약: 0.35초 웅크림 → 0.55초 비행(착지점은 예고 원), 착지 피해는 예고 원(estrike)이 줌 */
    if(e.lpF>0){e.lpF-=dt;const k=Math.min(1,1-e.lpF/LEAP.fly);e.x=e.lpSx+(e.lpTx-e.lpSx)*k;e.y=e.lpSy+(e.lpTy-e.lpSy)*k;e.lpH=Math.sin(k*Math.PI)*46;vx=vy=0;e.kbx=e.kby=0;if(e.lpF<=0)e.lpH=0;}
    else if(e.lpW>0){e.lpW-=dt;vx=vy=0;if(e.lpW<=0){e.lpF=LEAP.fly;e.lpSx=e.x;e.lpSy=e.y;}}
    else if(sl>0){e.lpT=(e.lpT??rand(1.5,3))-dt;if(e.lpT<=0&&d<LEAP.range&&d>LEAP.min&&S.estrikes.filter(q=>q.mob).length<MOB_TELE.max+4){e.lpT=rand(LEAP.cd[0],LEAP.cd[1]);e.lpW=LEAP.wind;
     const tx=P.x+(P.dx||0)*LEAP.lead,ty=P.y+(P.dy||0)*LEAP.lead,o=arenaPt(tx,ty,e.r);e.lpTx=o.x;e.lpTy=o.y;S.estrikes.push({mob:1,x:o.x,y:o.y,t:LEAP.wind+LEAP.fly,max:LEAP.wind+LEAP.fly,R:LEAP.R,dmg:e.dmg*LEAP.dmgK});}}}
   if(T.bomb&&d<e.r+P.r+14){kill(e);continue;}
   query(e.x,e.y,e.r*2+10,o=>{if(o===e||o.boss)return;const sx=e.x-o.x,sy=e.y-o.y,dd=sx*sx+sy*sy,rr=e.r+o.r;if(dd<rr*rr&&dd>.01){const l=Math.sqrt(dd),p=(rr-l)/rr*90;vx+=sx/l*p;vy+=sy/l*p;}});
  }
  const px=e.x,py=e.y;
  e.x+=(vx+e.kbx)*dt;e.y+=(vy+e.kby)*dt;e.kbx*=kd;e.kby*=kd;if(T.fly||T.ghost||e.boss)arenaClamp(e,e.r);
  if(e.boss&&d>760){const a=rand(0,TAU);e.x=P.x+Math.cos(a)*380;e.y=P.y+Math.sin(a)*380;arenaClamp(e,e.r);e.charge=0;e.windup=0;S.fx.push({k:'ring',x:e.x,y:e.y,R:70,life:.5,max:.5,color:e.color});}
  if(!T.fly&&!T.ghost&&!e.boss){resolve(e,e.r);const want=Math.hypot(vx,vy)*dt,moved=Math.hypot(e.x-px,e.y-py);
   if(want>.4&&moved<want*.35){e.stk+=dt;if(e.stk>.2){e.detour=.8;e.dsign=Math.random()<.5?-1:1;e.stk=0;}}else e.stk=0;}
  if(d<e.r+P.r)hurtPlayer(e.dmg*(e.weakT>S.t?.7:1),e.x,e.y);
  if(!e.boss&&!e.elite&&d>far){const a=rand(0,TAU),R=Math.hypot(VW,VH)/2+70;e.x=P.x+Math.cos(a)*R;e.y=P.y+Math.sin(a)*R;arenaClamp(e,e.r);if(!T.fly&&!T.ghost)resolve(e,e.r);}
 }
}

/* ================= 투사체·지면 효과 ================= */
function bombBoom(p){p.dead=true;explode(p.x,p.y,p.aoe,p.dmg,p.col);if(p.pool)S.pools.push({x:p.x,y:p.y,r:p.aoe*.9,dps:p.pool,life:p.pdur,max:p.pdur,tick:0,col:p.col});}
function updateProj(dt){
 for(const p of S.proj){CUR_SRC=p.sid||null;
  if(p.k==='boomer'){p.life-=dt;p.spin+=dt*14;
   if(p.out){p.x+=Math.cos(p.a)*p.spd*dt;p.y+=Math.sin(p.a)*p.spd*dt;p.dist+=p.spd*dt;if(p.dist>=p.range){p.out=false;p.hit.clear();}}
   else{const dx=P.x-p.x,dy=P.y-p.y,d=Math.hypot(dx,dy)||1;p.x+=dx/d*p.spd*1.15*dt;p.y+=dy/d*p.spd*1.15*dt;if(d<22)p.dead=true;}
   query(p.x,p.y,p.r+40,e=>{if(p.hit.has(e))return;if((e.x-p.x)**2+(e.y-p.y)**2<(e.r+p.r)**2){p.hit.add(e);hit(e,p.dmg,{kb:100,fx:p.x,fy:p.y});if(p.boom)explode(e.x,e.y,p.boom,p.dmg*.5,p.col);}});
   if(p.life<=0)p.dead=true;continue;}
  if(p.home){p.ht=(p.ht||0)-dt;if(p.ht<=0){p.ht=.12;p.htg=nearest(p.x,p.y,320);}const g=p.htg;if(g&&!g.dead){const sp=Math.hypot(p.vx,p.vy),ca=Math.atan2(p.vy,p.vx),ta=Math.atan2(g.y-p.y,g.x-p.x);let da=((ta-ca+Math.PI*3)%TAU)-Math.PI;const na=ca+clamp(da,-7*dt,7*dt);p.vx=Math.cos(na)*sp;p.vy=Math.sin(na)*sp;}}
  p.x+=p.vx*dt;p.y+=p.vy*dt;p.life-=dt;
  if(p.emit){p.et-=dt;if(p.et<=0){p.et=.16;p.ea=(p.ea||0)+.9;for(let k=0;k<3;k++){const a=p.ea+k*TAU/3;S.proj.push({sid:p.sid,k:'shot',look:'shard',col:p.col,x:p.x,y:p.y,vx:Math.cos(a)*420,vy:Math.sin(a)*420,r:5,dmg:p.emit,pierce:0,hit:new Set(),life:.6,slow:1,boom:0,zap:0,zr:0,zt:0});}}}
  if(p.zap){p.zt-=dt;if(p.zt<=0){p.zt=.3;const pts=[];query(p.x,p.y,p.zr+40,e=>{if(pts.length>=3)return;if((e.x-p.x)**2+(e.y-p.y)**2<(p.zr+e.r)**2){hit(e,p.zap,{});pts.push([e.x,e.y]);}});for(const q of pts)S.fx.push({k:'bolt',pts:[[p.x,p.y],q],life:.15,max:.15,color:p.col});}}
  if(p.k==='shot'){query(p.x,p.y,p.r+40,e=>{if(p.dead||p.hit.has(e))return;if((e.x-p.x)**2+(e.y-p.y)**2<(e.r+p.r)**2){p.hit.add(e);hit(e,p.dmg,{kb:90,fx:p.x-p.vx,fy:p.y-p.vy,slow:p.slow,freeze:p.frz});if(p.vuln)e.vulnT=S.t+3;if(p.hook&&!e.boss){const dx=P.x-e.x,dy=P.y-e.y,d=Math.hypot(dx,dy)||1;e.kbx=dx/d*Math.min(900,d*3);e.kby=dy/d*Math.min(900,d*3);}if(p.chainHit)chainFrom(e.x,e.y,p.chainHit,p.dmg*.6,p.col,e);if(p.boom)explode(p.x,p.y,p.boom,p.dmg*.5,p.col);if(--p.pierce<0)p.dead=true;}});}
  else if(p.lob){if(p.life<=0)bombBoom(p);}
  else{query(p.x,p.y,p.r+40,e=>{if(p.dead)return;if((e.x-p.x)**2+(e.y-p.y)**2<(e.r+p.r)**2)bombBoom(p);});if(!p.dead&&p.life<=0)bombBoom(p);}
  if(p.life<=0)p.dead=true;
 }
 S.proj=S.proj.filter(p=>!p.dead);
 for(const t of S.torn){CUR_SRC=t.sid||null;
  t.life-=dt;t.ph+=dt*9;t.tick-=dt;
  const tg=nearest(t.x,t.y,300);let ta=t.a;if(tg)ta=Math.atan2(tg.y-t.y,tg.x-t.x);if((t.x-P.x)**2+(t.y-P.y)**2>480*480)ta=Math.atan2(P.y-t.y,P.x-t.x);
  let da=((ta-t.a+Math.PI*3)%TAU)-Math.PI;t.a+=clamp(da,-2.5*dt,2.5*dt)+rand(-.4,.4)*dt;
  t.x+=Math.cos(t.a)*t.spd*dt;t.y+=Math.sin(t.a)*t.spd*dt;
  if(t.pull)query(t.x,t.y,t.r*2.6,e=>{if(e.boss||e.named)return;const dx=t.x-e.x,dy=t.y-e.y,d=Math.hypot(dx,dy)||1;if(d<t.r*2.6&&d>8){e.x+=dx/d*t.pull*dt;e.y+=dy/d*t.pull*dt;}});
  if(t.tick<=0){t.tick=.25;query(t.x,t.y,t.r+40,e=>{if((e.x-t.x)**2+(e.y-t.y)**2<(t.r+e.r)**2)hit(e,t.dmg,{});});}
 }
 S.torn=S.torn.filter(t=>t.life>0);
 for(const q of S.pools){CUR_SRC=q.sid||null;q.life-=dt;q.tick-=dt;if(q.tick<=0){q.tick=.3;query(q.x,q.y,q.r+40,e=>{if(ETYPES[e.type]&&ETYPES[e.type].fly)return;/* v0.10.21 비행 몹은 바닥 장판 무시 */if((e.x-q.x)**2+(e.y-q.y)**2<(q.r+e.r)**2)hit(e,q.dps*.3,{slow:q.slow});if(q.vuln)e.vulnT=S.t+.6;});}}
 for(const q of S.pools){if(!q.pull)continue;query(q.x,q.y,q.r*1.6,e=>{if(e.boss||e.named||(ETYPES[e.type]&&ETYPES[e.type].fly))return;const dx=q.x-e.x,dy=q.y-e.y,d=Math.hypot(dx,dy)||1;if(d>8){e.x+=dx/d*q.pull*dt;e.y+=dy/d*q.pull*dt;}});}
 S.pools=S.pools.filter(q=>q.life>0);
 for(const q of S.traps){CUR_SRC=q.sid||null;q.life-=dt;q.arm-=dt;q.ph+=dt*4;if(q.arm>0)continue;let trig=false;query(q.x,q.y,70,e=>{if(!trig&&!(ETYPES[e.type]&&ETYPES[e.type].fly)&&(e.x-q.x)**2+(e.y-q.y)**2<(30+e.r)**2)trig=true;});
  if(trig){q.life=0;explode(q.x,q.y,q.aoe,q.dmg,q.col,{kb:220});S.shake=Math.min(12,S.shake+2);for(let i=0;i<q.cl;i++){const a=i*TAU/q.cl;S.strikes.push({x:q.x+Math.cos(a)*q.aoe*.8,y:q.y+Math.sin(a)*q.aoe*.8,t:.15+i*.08,max:.2,dmg:q.dmg*.6,R:q.aoe*.6,look:'boom',col:q.col});}}}
 S.traps=S.traps.filter(q=>q.life>0);
 for(const q of S.turrets){CUR_SRC=q.sid||null;q.life-=dt;q.t-=dt;if(q.t<=0){const tg=nearest(q.x,q.y,380);if(tg){q.t=q.rate;const a=Math.atan2(tg.y-q.y,tg.x-q.x);q.fa=a;for(let h=0;h<q.heads;h++){const aa=a+(h-(q.heads-1)/2)*.25;if(q.shot)S.proj.push({sid:q.sid,k:'shot',look:'bolt',col:q.col,x:q.x,y:q.y-10,vx:Math.cos(aa)*820,vy:Math.sin(aa)*820,r:5,dmg:q.dmg,pierce:2,hit:new Set(),life:.9,boom:0,zap:0});else S.proj.push({sid:q.sid,k:'bomb',col:q.col,x:q.x,y:q.y-10,vx:Math.cos(aa)*380,vy:Math.sin(aa)*380,r:7,dmg:q.dmg,aoe:q.aoe,life:1.2,max:1.2,pool:0,pdur:0});}}else q.t=.2;}}
 S.turrets=S.turrets.filter(q=>q.life>0);
 for(const b of S.beams){b.life-=dt;b.x=P.x;b.y=P.y;}S.beams=S.beams.filter(b=>b.life>0);
 for(const b of S.eproj){if(b.home){const hx=P.x-b.x,hy=P.y-b.y,hl=Math.hypot(hx,hy)||1;b.vx+=(hx/hl*b.home-b.vx)*dt*1.2;b.vy+=(hy/hl*b.home-b.vy)*dt*1.2;}b.x+=b.vx*dt;b.y+=b.vy*dt;b.life-=dt;
  if(blockedPt(b.x,b.y)){b.life=0;burst(b.x,b.y,b.color,3);continue;}
  if((b.x-P.x)**2+(b.y-P.y)**2<(b.r*EPROJ_HIT.k+P.r*EPROJ_HIT.pk)**2){hurtPlayer(b.dmg,b.x-b.vx,b.y-b.vy);if(b.slow)slowPlayer(b.slow);b.life=0;}}
 S.eproj=S.eproj.filter(b=>b.life>0);
 for(const s of S.strikes){CUR_SRC=s.sid||null;s.t-=dt;if(s.t<=0){explode(s.x,s.y,s.R,s.dmg,s.col,{kb:s.kb});if(s.pool)S.pools.push({sid:s.sid,x:s.x,y:s.y,r:s.R*.8,dps:s.pool,life:2,max:2,tick:0,col:'#ff5020'});if(s.look!=='arrowrain')S.shake=Math.min(12,S.shake+2);if(isWarSlam(s.sid)){const T=BALANCE.SLAM_TUNE;S.fx.push({k:'slam',x:s.x,y:s.y,R:s.R*T.fxR,life:.45,max:.45,color:s.col||'#e0a060'});burst(s.x,s.y,'#b09070',6);S.shake=Math.min(14,S.shake+T.shake);if(!(S.slamHs>S.t)){S.hs=Math.max(S.hs||0,T.hs);S.slamHs=S.t+.25;}SFX('heavy');}}}/* v0.10.28 광전사 내려찍기 타격감: 균열 고리·먼지·흔들림·짧은 멈춤 */
 S.strikes=S.strikes.filter(s=>s.t>0);CUR_SRC=null;
 for(const s of S.estrikes){s.t-=dt;if(s.t<=0){S.fx.push({k:s.zap?'smite':'boom',x:s.x,y:s.y,R:s.R,life:.4,max:.4,color:s.zap?'#c0e0ff':'#ff4020'});SFX(s.zap?'zap':'boom',.5);if((P.x-s.x)**2+(P.y-s.y)**2<(s.R+P.r)**2)hurtPlayer(s.dmg,s.x,s.y);}}
 S.estrikes=S.estrikes.filter(s=>s.t>0);
}
function updatePickups(dt){
 const st=P.stats;
 for(const g of S.pick){
  const dx=P.x-g.x,dy=P.y-g.y,d=Math.hypot(dx,dy)||1,rad=g.k==='item'?st.magnet*.6:st.magnet;
  if(g.gather){const s=Math.max(1300,d*2.2);g.x+=dx/d*s*dt;g.y+=dy/d*s*dt;}
  else if(g.pull||d<rad){g.pull=true;const s=Math.max(440,760-d);g.x+=dx/d*s*dt;g.y+=dy/d*s*dt;}
  if(d<P.r+(g.gather?28:10)){g.dead=true;
   if(g.k==='xp'){gainXp(g.v);}
   else if(g.k==='item'){takeItem(g.it);SFX('item',g.it.rar);}
   else if(g.k==='potion'){if(P.potions<P.potMax)P.potions++;else heal(st.maxHp*.15);}
   else if(g.k==='soul'){S.souls+=g.v;toast(`<span class="soul">영혼석 +${g.v}</span>`);}
   else if(g.k==='magnet'){for(const o of S.pick)if(o.k==='xp')o.pull=true;}}
 }
 S.pick=S.pick.filter(g=>!g.dead);
}
/* v0.9.62 제단 재사용(SHRINE_CD초 뒤 다시 활성) · v0.9.63 보물 상자는 열면 사라지고 경계 안 무작위 위치에 새로 생김 */
const SHRINE_CD=75,CHEST_RE={min:700,max:1800};
function respawnChest(){const A=S.arena;for(let k=0;k<30;k++){const a=rand(0,TAU),d=rand(CHEST_RE.min,CHEST_RE.max),x=P.x+Math.cos(a)*d,y=P.y+Math.sin(a)*d;if(A&&(x-A.x)**2+(y-A.y)**2>(A.R-120)**2)continue;if(blockedPt(x,y))continue;const c=getChunk(Math.floor(x/CH),Math.floor(y/CH));c.objs.push({t:'chest',x,y,r:14});return true;}return false;}
function shrineTick(){for(const c of chunks.values())for(const o of c.objs)if(o.done&&o.readyAt&&S.t>=o.readyAt){o.done=false;o.readyAt=0;}}
function touchObj(o,quiet){
 if(o.t==='altar'){if(!quiet&&state==='play')openAltar(o);return;}/* v0.10.24 */
 if(o.t==='npc'){if(!quiet&&state==='play')openNpc(o);return;}/* v0.10.25 */
 o.done=true;burst(o.x,o.y,'#c8b090',10);
 if(o.t==='shrine')o.readyAt=S.t+SHRINE_CD;
 if(o.t==='chest'&&!quiet){const c=getChunk(Math.floor(o.x/CH),Math.floor(o.y/CH));const i=c.objs.indexOf(o);if(i>=0)c.objs.splice(i,1);respawnChest();}
 if(o.t==='urn'){for(let i=0;i<ri(2,5);i++)dropGem(o.x+rand(-14,14),o.y+rand(-14,14),ri(1,3)*Math.ceil(gsIdx()/3));const r=Math.random();if(r<.1)dropPot(o.x,o.y);else if(r<.16)dropItem(o.x,o.y,0);else if(r<.2)S.pick.push({k:'soul',x:o.x,y:o.y,v:1});else if(r<.23)S.pick.push({k:'magnet',x:o.x,y:o.y});}
 else if(o.t==='chest'){dropItem(o.x-14,o.y,1);if(Math.random()<.5)dropItem(o.x+14,o.y,1);dropPot(o.x,o.y+16);for(let i=0;i<8;i++)dropGem(o.x+rand(-20,20),o.y+rand(-20,20),3*Math.ceil(gsIdx()/2));if(!quiet)toast('보물 상자를 열었습니다');}
 else{const SH=SHRINES[o.kind];if(SH.t)P.buffs[o.kind]=SH.t;else if(o.kind==='life'){P.hp=P.stats.maxHp;P.potions=P.potMax;}else P.ult=100;recalc();setBanner(SH.n);toast(SH.d);SFX('shrine');S.fx.push({k:'ring',x:o.x,y:o.y,R:80,life:.6,max:.6,color:SH.col});}
}

/* ================= 메인 갱신 ================= */
function update(dt){
 S.t+=dt;S.shT=(S.shT||0)-dt;if(S.shT<=0){S.shT=1;shrineTick();}if(!S.boss&&!S.portal&&!S.gather)S.stT+=dt;S.actT=S.stT;if(S.gather)updateGather(dt);
 visChunks(420);
 let ch=false;for(const k in P.buffs)if(P.buffs[k]>0){P.buffs[k]-=dt;if(P.buffs[k]<=0)ch=true;}
 if(P.altar&&P.altar.length){for(const a of P.altar)if(a&&a.t>0){a.t-=dt;if(a.t<=0){ch=true;toast(`제단 효과 끝 · ${BALANCE.ALTAR.opts[a.k].n}`);}}if(ch)P.altar=P.altar.filter(a=>!(a&&a.t<=0));}
 if(P.cryT>0){P.cryT-=dt;if(P.cryT<=0)ch=true;}
 if(P.whirling>0)P.whirling-=dt;
 if(P.rage>0){P.rage-=dt;if(P.rage<=0)ch=true;}
 if(ch)recalc();
 const st=P.stats;
 let mx=0,my=0;
 if(keys.has('KeyW')||keys.has('ArrowUp'))my--;if(keys.has('KeyS')||keys.has('ArrowDown'))my++;
 if(keys.has('KeyA')||keys.has('ArrowLeft'))mx--;if(keys.has('KeyD')||keys.has('ArrowRight'))mx++;
 if(joy.on){mx=joy.dx;my=joy.dy;}
 const ml=Math.hypot(mx,my);if(ml>.15){mx/=ml;my/=ml;P.dx=mx;P.dy=my;}else{mx=0;my=0;}
 P.moving=mx!==0||my!==0;if(Math.abs(mx)>.1)P.face=mx<0?-1:1;
 if(P.hot){P.hot.t-=dt;heal(P.hot.v*dt);if(P.hot.t<=0)P.hot=null;}P.dashCd-=dt;P.iframe-=dt;P.slowT-=dt;P.slowImm=(P.slowImm||0)-dt;
 let sp=st.speed*(P.slowT>0?MOVE_FREE.slow:1);
 const near=nearChunks();let inHaz=false;
 for(const c of near)for(const h of c.haz)if((P.x-h.x)**2+(P.y-h.y)**2<h.r*h.r)inHaz=true;
 if(inHaz){if(actInfo().hazFx==='burn'){P.hp-=(5+gsIdx()*.8)*dt*st.taken;S.hurt=Math.max(S.hurt,.06);}else sp*=.62;}
 if(P.hasteT>0){P.hasteT-=dt;sp*=1.3;}
 if(P.whirling>0)sp*=1.15;
 if(P.dashT>0){P.dashT-=dt;const ch=P.dashK==='charge';sp*=ch?3.6:3.0;mx=P.ddx;my=P.ddy;if(Math.random()<.7)S.fx.push({k:'ghost',x:P.x,y:P.y,life:.22,max:.22});
  if(ch){query(P.x,P.y,P.r+50,e=>{if(P.dashHit.has(e))return;if((e.x-P.x)**2+(e.y-P.y)**2<(e.r+P.r+8)**2){P.dashHit.add(e);hit(e,22,{kb:340});}});
   if(P.dashT<=0){explode(P.x,P.y,100*st.area,28,'#ff6040');S.fx.push({k:'ring',x:P.x,y:P.y,R:110*st.area,life:.35,max:.35,color:'#ff8a50'});S.shake=Math.min(12,S.shake+5);}}}
 if(P.leap){const L=P.leap;L.t+=dt;const k=Math.min(1,L.t/L.d);P.x=L.sx+(L.tx-L.sx)*k;P.y=L.sy+(L.ty-L.sy)*k;P.hop=L.low?0:Math.sin(Math.PI*k)*70;if(L.path)query(P.x,P.y,60,e=>{if(L.ph.has(e))return;if((e.x-P.x)**2+(e.y-P.y)**2<(e.r+40)**2){L.ph.add(e);hit(e,L.path,{kb:380,fx:L.sx,fy:L.sy});}});P.iframe=Math.max(P.iframe,.1);
  if(k>=1){P.leap=null;P.hop=0;resolve(P,P.r);explode(P.x,P.y,L.aoe,L.dmg,L.col,{kb:L.kb});S.fx.push({k:'slam',x:P.x,y:P.y,R:L.aoe,life:.5,max:.5,color:L.col});S.shake=Math.min(16,S.shake+8);SFX('heavy');
   if(L.fis)for(let d=0;d<8;d++){const a=d*TAU/8;for(let j=1;j<=6;j++)S.strikes.push({x:P.x+Math.cos(a)*j*42,y:P.y+Math.sin(a)*j*42,t:.04*j,max:.04*j,dmg:L.dmg*.4,R:44,look:'fissure',col:L.col,kb:120});}}}
 else{P.x+=mx*sp*dt;P.y+=my*sp*dt;resolve(P,P.r);}
 arenaClamp(P,P.r);
 if(st.regen)heal(st.regen*dt);
 if(P.shMax>0&&P.sh<P.shMax){if(P.shBrk!=null){if(S.t-P.shBrk>=SHIELD.rebuild){P.sh=P.shMax;P.shBrk=null;S.fx.push({k:'ring',x:P.x,y:P.y,R:P.r*3.5,life:.4,max:.4,color:'#7fc8ff'});toast('마력 보호막 재생성');}}else if(S.t-(P.shT||-99)>SHIELD.delay)P.sh=Math.min(P.shMax,P.sh+P.shMax*SHIELD.rate*dt);}/* v0.10.44 다 깨지면 10초 뒤 한 번에 다시 생김, 덜 깨졌으면 기존처럼 천천히 참 */
 for(const c of near)for(const o of c.objs){if(o.done)continue;const rr=P.r+o.r+4;if((P.x-o.x)**2+(P.y-o.y)**2<rr*rr)touchObj(o);}
 if(S.pools.length>INST_TOT.pools)S.pools.splice(0,S.pools.length-INST_TOT.pools);if(S.strikes.length>INST_TOT.strikes){const fz=S.strikes.filter(x=>x.look==='fissure').slice(-40),ot=S.strikes.filter(x=>x.look!=='fissure');S.strikes=fz.concat(ot.slice(Math.max(0,ot.length-INST_TOT.strikes)));}/* v0.10.28 균열은 전체 상한 16과 따로(최대 40) */buildGrid();FF.t-=dt;if(FF.t<=0){FF.t=.3;flowBuild();}spawnLogic(dt);updateEnemies(dt);updateBossFx(dt);updateWeapons(dt);updateUlt(dt);updateProj(dt);updatePickups(dt);
 S.hfx=0;S.hsCD=(S.hsCD||0)-dt;for(const f of S.fx){f.life-=dt;if(f.k==='spark'){f.x+=f.vx*dt;f.y+=f.vy*dt;f.vx*=.9;f.vy*=.9;}else if(f.k==='ember'){f.x+=f.vx*dt;f.y+=f.vy*dt;f.vx*=.96;}else if(f.k==='hspark'||f.k==='crit')S.hfx++;}
 S.fx=S.fx.filter(f=>f.life>0);
 if(S.dfx){let j=0,nm=0,ns=0;for(const f of S.dfx){f.life-=dt;if(f.life>0){S.dfx[j++]=f;if(f.t==='shard')ns++;else nm++;}}S.dfx.length=j;S.dfxN=nm;S.dfxS=ns;}/* v0.10.53 처치 연출 수명·개수 */
 for(const n of S.nums){n.life-=dt;n.y-=40*dt;}S.nums=S.nums.filter(n=>n.life>0);
 S.enemies=S.enemies.filter(e=>!e.dead);
 S.shake*=Math.pow(.001,dt);S.hurt-=dt;S.flash-=dt;if(S.banner)S.banner.t-=dt;
 if(S.portal&&(P.x-S.portal.x)**2+(P.y-S.portal.y)**2<40*40&&state==='play')nextAct();
 if(P.hp<=0){
  if(meta.up.revive&&!S.revived){S.revived=true;P.hp=P.stats.maxHp*.5;P.iframe=2.5;S.flash=.6;query(P.x,P.y,260,e=>hit(e,40,{kb:500}));setBanner('불사의 룬 발동');plog('revive',{src:P.lastHurt&&P.lastHurt.src});}
  else{P.hp=0;P.dieRT=performance.now();plog('death',{src:P.lastHurt?P.lastHurt.src:'unknown',d:P.lastHurt?P.lastHurt.d:0,maxHp:P.stats.maxHp,enemies:S.enemies.length});endRun(false);}
 }
 else if(S.pendingLv>0&&state==='play')openLevel();
}
function nextAct(){
 for(const g of S.pick){if(g.k==='item')takeItem(g.it);else if(g.k==='xp')gainXp(g.v);}
 P.altar=[];/* v0.10.24 제단 효과는 막이 바뀌면 끝 */
 S.act++;S.actT=0;S.stage=1;S.stT=0;S.gather=null;S.epools=[];S.ewaves=[];S.ebeams=[];S.bossSpawned=false;S.portal=null;S.enemies=[];S.eproj=[];S.strikes=[];S.estrikes=[];S.pools=[];S.epools=[];S.ewaves=[];S.ebeams=[];S.torn=[];S.traps=[];S.turrets=[];S.beams=[];S.pick=[];S.events=[];S.eliteT=22;S.spawnAcc=0;
 S.ksnSt=null;recalc();/* v0.10.48 막이 바뀌면 장비 치명타 상한·제단 해제를 바로 반영 */
 const pt0=S.potName||'치유 물약';resetWorld();setArena();prewarm();heal(P.stats.maxHp*.4);{const pt=potTier();if(pt0&&pt.name!==pt0)setTimeout(()=>toast(`물약 진화 · <b style="color:#ff8a8a">${pt.name}</b> (회복 ${Math.round(pt.heal*100)}%${pt.hot?` + 3초간 ${Math.round(pt.hot*100)}%`:''})`),1200);S.potName=pt.name;}setBanner(actInfo().name+(S.act>ACT_N?` · 윤회 ${Math.floor((S.act-1)/ACT_N)}`:''));SFX('portal');plog('act',{});plogSave();
}
function dash(){
 if(state!=='play'||P.dashCd>0)return;
 const c=P.cls;P.dashCd=DASH[c].cd;P.ddx=P.dx;P.ddy=P.dy;SFX(c==='mage'?'magic':'dash');
 if(c==='mage'){const ox=P.x,oy=P.y,B=BALANCE.BLINK;let tx=ox,ty=oy;/* v0.10.43 벽·장애물을 넘어 끝까지. 도착점이 막혀 있으면 뒤로 물러나며 가장 먼 빈 자리, 전장 경계 밖은 안 됨 */
  const inA=(x,y)=>{const A=S.arena;return!A||(x-A.x)**2+(y-A.y)**2<(A.R-P.r-6)**2;};
  for(let d=B.range;d>0;d-=B.step){const nx=ox+P.dx*d,ny=oy+P.dy*d;if(inA(nx,ny)&&!blockedPt(nx,ny)&&!blockedPt(nx+P.r*.7,ny)&&!blockedPt(nx-P.r*.7,ny)&&!blockedPt(nx,ny+P.r*.7)&&!blockedPt(nx,ny-P.r*.7)){tx=nx;ty=ny;break;}}
  P.x=tx;P.y=ty;resolve(P,P.r);P.iframe=Math.max(P.iframe,.35);buildGrid();
  explode(ox,oy,90*P.stats.area,18,'#8fd8ff',{freeze:.9});S.fx.push({k:'ring',x:ox,y:oy,R:70,life:.4,max:.4,color:'#8fd8ff'},{k:'ring',x:P.x,y:P.y,R:45,life:.3,max:.3,color:'#c0a0ff'});burst(ox,oy,'#8fd8ff',14);burst(P.x,P.y,'#c0a0ff',12);return;}
 if(c==='warrior'){P.dashT=.24;P.dashK='charge';P.dashHit=new Set();P.iframe=Math.max(P.iframe,.32);}
 else{P.dashT=.22;P.dashK='roll';P.iframe=Math.max(P.iframe,.5);P.hasteT=1.5;for(let i=0;i<10;i++){const a=i*TAU/10;S.proj.push({k:'shot',look:'arrow',col:'#9be38a',x:P.x,y:P.y,vx:Math.cos(a)*560,vy:Math.sin(a)*560,r:5,dmg:12,pierce:1,hit:new Set(),life:.7});}}
}
/* v0.9.61 물약 진화: 막이 오르면 자동으로 다음 단계(즉시 회복 + 3초 지속 회복) */
const POT_T=BALANCE.POT_T;
const potTier=()=>{let t=POT_T[0];for(const p of POT_T)if(((S.act-1)%ACT_N)+1>=p.act||S.act>ACT_N)t=p;return t;};
function potion(){if(state!=='play'||P.potions<=0||P.hp>=P.stats.maxHp)return;P.potions--;const PT=potTier();heal(P.stats.maxHp*PT.heal);if(PT.hot)P.hot={v:P.stats.maxHp*PT.hot/3,t:3};SFX('potion');S.fx.push({k:'ring',x:P.x,y:P.y,R:50,life:.4,max:.4,color:'#ff6b6b'});}
const setBanner=t=>{S.banner={text:t,t:2.6};};

