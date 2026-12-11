/* ===== 02 개체: Entity → Player / Enemy → (Grunt·Archer·Brute·Elite) / Hazard·Projectile·이펙트 ===== */
let G=null; // 현재 판(06에서 만든다)

class Entity{
 constructor(x,y,r,hp){this.x=x;this.y=y;this.r=r;this.hp=hp;this.maxHp=hp;this.vx=0;this.vy=0;this.flash=0;this.dead=false;this.stun=0;}
 push(kx,ky){this.vx+=kx;this.vy+=ky;}
 physics(dt){this.x+=this.vx*dt;this.y+=this.vy*dt;const f=Math.pow(.0015,dt);this.vx*=f;this.vy*=f;if(this.flash>0)this.flash-=dt;if(this.stun>0)this.stun-=dt;}
}

class Player extends Entity{
 constructor(x,y){const d=D.player;super(x,y,d.r,d.hp);this.lv=1;this.xp=0;this.face=0;this.aimX=x+1;this.aimY=y;
  this.dashT=0;this.dashCd=0;this.dashHeld=false;this.ultG=0;this.iframe=0;this.dashVx=0;this.dashVy=0;this.flask=d.flask.count;this.potCd=0;this.potHeld=false;this.hurtT=0;
  this.skills={basic:new BasicAttack(),cleave:new Cleave(),whirl:new Whirl(),rush:new Rush(),smash:new Smash(),ult:new Ult()};this.auto=new AutoKit();}
 get dmg(){return D.player.dmg*(1+D.player.level.dmgPer*(this.lv-1));}
 get maxHpNow(){return D.player.hp+D.player.level.hpPer*(this.lv-1);}
 rollDmg(mul){const c=rnd()<D.player.crit;return{d:this.dmg*mul*(c?D.player.critMul:1)*rand(.92,1.08),crit:c};}
 gainXp(n){const L=D.player.level;this.xp+=n;let need=xpNeed(this.lv);while(this.xp>=need&&this.lv<L.max){this.xp-=need;this.lv++;this.maxHp=this.maxHpNow;this.hp=Math.min(this.maxHp,this.hp+this.maxHp*.25);need=xpNeed(this.lv);sfx('level');addNum(this.x,this.y-40,'레벨 '+this.lv,'#9fd8ff',1.2);}}
 takeHit(dmg,sx,sy,src){if(this.iframe>0||this.dead||G.state!=='play')return false;G.stats.lastHit=src||'알 수 없음';this.hp-=dmg;this.flash=.15;this.hurtT=.25;const a=Math.atan2(this.y-sy,this.x-sx),kb=Math.min(D.player.hurtKnockMax,dmg*D.player.hurtKnockPerDmg);this.push(Math.cos(a)*kb,Math.sin(a)*kb);
  addNum(this.x,this.y-30,Math.round(dmg),'#ff6b5e',.9);shake(.6);hitstop(.05);sfx('hurt');G.stats.dmgTaken+=dmg;if(this.hp<=0){this.hp=0;this.dead=true;onPlayerDeath();}return true;}
 update(dt,inp){
  const d=D.player;this.aimX=inp.aimX;this.aimY=inp.aimY;this.face=Math.atan2(this.aimY-this.y,this.aimX-this.x);
  for(const k in this.skills)this.skills[k].tick(dt);
  if(this.dashCd>0)this.dashCd-=dt;if(this.iframe>0)this.iframe-=dt;if(this.potCd>0)this.potCd-=dt;if(this.hurtT>0)this.hurtT-=dt;if(this.swingT>0)this.swingT-=dt;
  this.hp=Math.min(this.maxHp,this.hp+d.regen*dt);
  if(this.dashT>0){this.dashT-=dt;this.x+=this.dashVx*dt;this.y+=this.dashVy*dt;}
  else if(!this.skills.rush.active){
   let mx=inp.mx,my=inp.my;const l=Math.hypot(mx,my);if(l>0){mx/=l;my/=l;}
   const sp=d.speed*(this.skills.whirl.active?D.skills.whirl.moveMul:1);this.x+=mx*sp*dt;this.y+=my*sp*dt;
   /* 대시: 재사용 대기형(충전 없음). 마우스 방식은 커서 쪽, WASD 방식은 움직이는 쪽(멈춰 있으면 커서 쪽) */
   if(inp.dash&&!this.dashHeld&&this.dashCd<=0){const a=(l>0&&!inp.dashAim)?Math.atan2(my,mx):this.face,v=d.dash.dist/d.dash.time;this.dashVx=Math.cos(a)*v;this.dashVy=Math.sin(a)*v;this.dashT=d.dash.time;this.iframe=d.dash.iframe;this.dashCd=d.dash.cd;sfx('dash');G.stats.dashes++;}
  }
  this.dashHeld=!!inp.dash;
  /* 빛 플라스크: 1칸 이상일 때 F. 빈 상태로 누른 횟수도 센다(답답함 확인용) */
  if(inp.potion&&!this.potHeld){if(this.flask>=1&&this.potCd<=0&&this.hp<this.maxHp){this.flask--;this.potCd=1;this.hp=Math.min(this.maxHp,this.hp+this.maxHp*d.flask.heal);sfx('potion');addNum(this.x,this.y-40,'회복','#7dff9a',1);G.stats.flaskUsed++;}else if(this.flask<1)G.stats.flaskEmpty++;}
  this.potHeld=!!inp.potion;
  if(inp.atk)this.skills.basic.tryFire(this);
  if(inp.cleave)this.skills.cleave.tryFire(this);
  if(inp.whirl)this.skills.whirl.tryFire(this);
  if(inp.rush)this.skills.rush.tryFire(this);
  if(inp.smash)this.skills.smash.tryFire(this);
  if(inp.ult)this.skills.ult.tryFire(this);
  this.auto.update(dt,this);
  this.physics(dt);
 }
}
const xpNeed=lv=>Math.round(D.player.level.xpBase*Math.pow(lv,D.player.level.xpPow));

/* 일반 몹: 접촉 피해 없음. 공격 동작(짧은 준비 → 타격/발사)으로만 피해를 준다. 붉은 예고는 쓰지 않는다(네임드·보스 전용) */
class Enemy extends Entity{
 constructor(type,x,y,mul){const d=D.enemies[type]||{};super(x,y,d.r||14,(d.hp||40)*mul.hp);this.type=type;this.d=d;this.mul=mul;this.cd=rand(.3,1);this.name=d.name||'적';this.atkT=0;}
 get speed(){return this.d.speed;}
 takeHit(dmg,kx,ky,stun){if(this.dead)return;this.hp-=dmg;this.flash=D.feel.flashT;const res=this.knockRes||0;this.push(kx*(1-res),ky*(1-res));if(stun){this.stun=Math.max(this.stun,stun*(1-res*.6));this.atkT=0;}if(this.hp<=0)this.die();}
 die(){this.dead=true;G.stats.kills++;G.P.gainXp(this.d.xp||1);burst(this.x,this.y,this.r>30?26:8,'#c9b8a6');sfx('die');dropOrb(this);G.P.auto.onKill(this);}
 chase(dt,p,keep){const a=Math.atan2(p.y-this.y,p.x-this.x),d=Math.sqrt(dist2(p.x,p.y,this.x,this.y));let dir=1;if(keep){if(d<keep*.8)dir=-1;else if(d<keep*1.1)dir=0;}this.x+=Math.cos(a)*this.speed*dir*dt;this.y+=Math.sin(a)*this.speed*dir*dt;return d;}
 gap(p){return Math.sqrt(dist2(p.x,p.y,this.x,this.y))-this.r-p.r;}
 /* 공통 흐름: 준비 중이면 기다렸다가 attack(), 아니면 move(). 몹마다 canStart·attack·move만 다르다 */
 update(dt){const p=G.P;this.physics(dt);if(this.swingT>0)this.swingT-=dt;if(this.stun>0)return;this.cd-=dt;
  if(this.atkT>0){this.atkT-=dt;if(this.atkT<=0)this.attack(p);return;}
  this.move(dt,p);if(this.cd<=0&&this.canStart(p)){this.atkT=this.d.windup;this.atkAng=Math.atan2(p.y-this.y,p.x-this.x);}}
 move(dt,p){this.chase(dt,p);}
 canStart(p){return this.gap(p)<this.d.reach;}
 attack(p){this.cd=this.d.atkCd;this.swingT=.2;}
}
/* 근접 몹: 준비(0.4초) 때 정한 방향으로 부채꼴(90도) 한 번. 그려지는 부채꼴 = 맞는 범위 */
class Grunt extends Enemy{
 get reachR(){return this.r+this.d.reach+8;}
 attack(p){super.attack(p);this.push(Math.cos(this.atkAng)*160,Math.sin(this.atkAng)*160);const R=this.reachR,arc=this.d.arc||90;slash(this.x,this.y,this.atkAng,R,arc,'#b9a48a',.14);
  if(inCone(p.x,p.y,this.x,this.y,this.atkAng,R,arc,p.r))p.takeHit(this.d.dmg*this.mul.dmg,this.x,this.y,this.name);}
}
/* 정예 무리: 일반 망자 바탕 + 접사 1개(빠름). 금빛 테두리와 » 표시로 구분(붉은색은 예고 전용이라 쓰지 않음) */
class PackMob extends Grunt{
 constructor(type,x,y,mul){super(D.enemies.pack.base,x,y,mul);const pd=D.enemies.pack,b=D.enemies[pd.base];this.type='pack';this.pd=pd;this.d=Object.assign({},b,{dmg:pd.dmg,xp:pd.xp});this.name=pd.name;this.hp=this.maxHp=b.hp*pd.hpMul*mul.hp;this.r=b.r+3;}
 get speed(){return this.d.speed*this.pd.speedMul;}
}
/* 궁수: 사거리 안이면 멈춰 서서 쏜다. 다가와도 뒤로 도망치지 않는다(시험판 A 피드백) */
class Archer extends Enemy{
 move(dt,p){const d=Math.sqrt(dist2(p.x,p.y,this.x,this.y));if(d>this.d.keep)this.chase(dt,p);}
 canStart(p){return dist2(p.x,p.y,this.x,this.y)<(this.d.keep+80)**2;}
 attack(p){this.cd=this.d.shotCd;this.swingT=.2;const a=Math.atan2(p.y-this.y,p.x-this.x);G.projs.push(new Projectile(this.x,this.y,a,this.d.projSpeed,this.d.dmg*this.mul.dmg,this.name));}
}
class Brute extends Enemy{
 constructor(...a){super(...a);this.knockRes=.7;}
 attack(p){super.attack(p);slash(this.x,this.y,this.atkAng,this.r+this.d.reach,this.d.arc,'#c9a27a',.18);sfx('heavy');shake(.3);
  if(inCone(p.x,p.y,this.x,this.y,this.atkAng,this.r+this.d.reach,this.d.arc,p.r))p.takeHit(this.d.dmg*this.mul.dmg,this.x,this.y,this.name);}
}
/* 네임드·보스: 패턴 목록(데이터)을 가중치로 고르고, 예고(Hazard) → 실행 → 빈틈(idle) */
class Elite extends Enemy{
 constructor(def,x,y,mul,isBoss){super('elite',x,y,mul);this.d=def;this.name=def.name;this.r=def.r;this.hp=this.maxHp=def.hp*mul.hp;this.knockRes=.92;this.isBoss=isBoss;this.phase=1;this.idleT=1.5;this.act=null;this.cd=0;this.stg=0;this.stgMax=def.stagger?def.stagger.max:0;this.groggyT=0;}
 /* 무력화: 손 스킬의 고정 수치가 쌓여 가득 차면 잠깐 멈추고 받는 피해 증가. 다음 게이지는 더 커진다 */
 addStagger(v){const S=this.d.stagger;if(!S||this.groggyT>0||this.roarT>0||this.dead)return;this.stg+=v;if(this.stg>=this.stgMax){this.stg=0;this.stgMax*=S.grow;this.groggyT=S.dur;this.act=null;G.hazards=G.hazards.filter(h=>h.owner!==this);G.stats.groggy++;shake(1);sfx('boom');addNum(this.x,this.y-this.r-30,'무력화!','#ffe066',1.6);}}
 get speed(){return this.d.speed*(this.phase===2&&this.d.phase2?this.d.phase2.speedMul:1);}
 get teleMul(){return this.phase===2&&this.d.phase2?this.d.phase2.teleMul:1;}
 takeHit(dmg,kx,ky,stun){if(this.roarT>0)return;if(this.groggyT>0)dmg*=1+this.d.stagger.vuln;super.takeHit(dmg,kx,ky,stun);const p2=this.d.phase2;if(p2&&this.phase===1&&this.hp>0&&this.hp<this.maxHp*p2.at){this.phase=2;this.roarT=p2.roar;this.act=null;G.hazards=G.hazards.filter(h=>h.owner!==this);shake(1);sfx('boom');addNum(this.x,this.y-80,'분노!','#ff9a4a',1.5);const p=G.P,a=Math.atan2(p.y-this.y,p.x-this.x);p.push(Math.cos(a)*700,Math.sin(a)*700);}}
 die(){super.die();G.hazards=G.hazards.filter(h=>h.owner!==this);if(this.isBoss)onBossDead();else onZoneCheck();}
 update(dt){const p=G.P;this.physics(dt);
  if(this.roarT>0){this.roarT-=dt;return;}
  if(this.groggyT>0){this.groggyT-=dt;return;}
  if(this.stun>0)return;
  const d=Math.sqrt(dist2(p.x,p.y,this.x,this.y));
  if(this.act){this.act.t-=dt;this.runAct(dt);if(this.act.t<=0){this.idleT=this.act.recover||(this.phase===2&&this.d.phase2?this.d.phase2.idle:this.d.idle);this.act=null;}return;}
  if(this.idleT>0){this.idleT-=dt;if(d>this.r+60)this.chase(dt,p);return;}
  this.startPattern();
 }
 startPattern(){const p=G.P,list=this.d.patterns.filter(x=>!x.phase||x.phase<=this.phase),pt=pickW(list),tm=this.teleMul,dm=this.mul.dmg;
  const a=Math.atan2(p.y-this.y,p.x-this.x);sfx('tele');
  if(pt.type==='cone'){G.hazards.push(new Hazard('cone',this.x,this.y,{ang:a,range:pt.range+this.r,arc:pt.arc,tele:pt.tele*tm,dmg:pt.dmg*dm,owner:this}));this.act={t:pt.tele*tm+.25};}
  else if(pt.type==='charge'){const len=pt.len;G.hazards.push(new Hazard('line',this.x,this.y,{ang:a,len,w:pt.width,tele:pt.tele*tm,dmg:pt.dmg*dm,owner:this}));this.act={t:pt.tele*tm+pt.time,kind:'charge',wait:pt.tele*tm,ang:a,v:len/pt.time,recover:pt.recover};}
  else if(pt.type==='rain'){for(let i=0;i<pt.count;i++){const ox=i===0?0:rand(-160,160),oy=i===0?0:rand(-160,160);G.hazards.push(new Hazard('circle',p.x+ox,p.y+oy,{r:pt.radius,tele:pt.tele*tm+i*pt.gap,dmg:pt.dmg*dm,owner:this}));}this.act={t:pt.tele*tm+pt.count*pt.gap+.2};}
  else if(pt.type==='nova'){G.hazards.push(new Hazard('circle',this.x,this.y,{r:pt.radius,tele:pt.tele*tm,dmg:pt.dmg*dm,owner:this,follow:this}));this.act={t:pt.tele*tm+.3};}
  else if(pt.type==='summon'){for(let i=0;i<pt.count;i++){const b=rand(0,TAU);spawnMob(pt.mob,this.x+Math.cos(b)*(this.r+60),this.y+Math.sin(b)*(this.r+60));}burst(this.x,this.y,16,'#a06cff');this.act={t:.8};}
 }
 /* 돌진 중 벽·바위에 막히면 그 자리에서 멈추고 비틀거린다(미끄러지며 튕기던 문제 수정, 빈틈 제공) */
 onBlocked(){if(!this.act||this.act.kind!=='charge'||this.act.wait>0)return;this.act=null;this.vx=this.vy=0;this.stun=this.d.wallStun||1;this.idleT=.4;shake(.8);sfx('boom');burst(this.x,this.y,18,'#c9b8a6');addNum(this.x,this.y-this.r-20,'충돌!','#ffe066',1.3);}
 runAct(dt){const A=this.act;if(A.kind==='charge'){A.wait-=dt;if(A.wait<=0){this.x+=Math.cos(A.ang)*A.v*dt;this.y+=Math.sin(A.ang)*A.v*dt;}}}
}

class Hazard{
 constructor(shape,x,y,o){this.shape=shape;this.x=x;this.y=y;Object.assign(this,o);this.t0=this.tele;this.done=false;this.counted=this.owner instanceof Elite;if(this.counted)G.stats.patterns++;}
 update(dt){if(this.follow){this.x=this.follow.x;this.y=this.follow.y;}if(this.owner&&this.owner.dead){this.done=true;return;}this.tele-=dt;if(this.tele<=0){this.done=true;this.fire();}}
 hits(px,py,pr){if(this.shape==='circle')return dist2(px,py,this.x,this.y)<(this.r+pr)*(this.r+pr);if(this.shape==='cone')return inCone(px,py,this.x,this.y,this.ang,this.range,this.arc,pr);return inLine(px,py,this.x,this.y,this.ang,this.len,this.w,pr);}
 fire(){const p=G.P;if(this.hits(p.x,p.y,p.r))p.takeHit(this.dmg,this.x,this.y,(this.owner?this.owner.name+' ':'')+({circle:'낙하',cone:'휘두르기',line:'돌진'}[this.shape]||''));else if(this.counted)G.stats.dodged++;
  if(this.shape==='circle'){ring(this.x,this.y,this.r,'#ff5a4a');if(this.r>150){shake(.8);sfx('boom');}else sfx('heavy');}else if(this.shape==='cone'){shake(.7);sfx('boom');ring(this.x+Math.cos(this.ang)*this.range*.5,this.y+Math.sin(this.ang)*this.range*.5,this.range*.5,'#ff5a4a');}}
}
class Projectile{
 constructor(x,y,a,v,dmg,src){this.x=x;this.y=y;this.vx=Math.cos(a)*v;this.vy=Math.sin(a)*v;this.dmg=dmg;this.src=src;this.life=1.6;this.r=5;this.ang=a;this.dead=false;}
 update(dt){this.x+=this.vx*dt;this.y+=this.vy*dt;this.life-=dt;const p=G.P;if(dist2(p.x,p.y,this.x,this.y)<(p.r+this.r)**2){if(p.takeHit(this.dmg,this.x-this.vx,this.y-this.vy,(this.src||'')+' 화살')||p.iframe<=0)this.dead=true;}if(this.life<=0||blocked(this.x,this.y))this.dead=true;}
}
/* 이펙트(그리기 전용) */
function addNum(x,y,txt,col,s){G.nums.push({x,y,txt:String(txt),col,s:s||1,t:D.feel.dmgNumT});}
function burst(x,y,n,col){for(let i=0;i<n;i++){const a=rand(0,TAU),v=rand(60,260);G.fx.push({k:'p',x,y,vx:Math.cos(a)*v,vy:Math.sin(a)*v,t:rand(.25,.55),col,s:rand(2,5)});}}
function ring(x,y,r,col){G.fx.push({k:'ring',x,y,r,t:.25,t0:.25,col});}
function slash(x,y,ang,range,arc,col,t){G.fx.push({k:'arc',x,y,ang,range,arc,t:t||.14,t0:t||.14,col});}
function shake(a){const m=D.feel.shake[SET.shake]||0;G.shakeA=Math.max(G.shakeA,a*14*m);}
function hitstop(t){if(!SET.hitstop)return;G.hitstop=Math.min(D.feel.hitstopMax,Math.max(G.hitstop,t));}

/* 빛 방울: 처치 시 낮은 확률(또는 일정 수 처치마다 보장)로 떨어지고, 주우면 빛 플라스크가 1/3칸 찬다 */
function dropOrb(e){const F=D.player.flask;G.orbPity++;const elite=e instanceof Elite;if(!elite&&rnd()>=F.orbChance&&G.orbPity<F.pity)return;G.orbPity=0;G.orbs.push({x:e.x,y:e.y,t:30});}
function updateOrbs(dt){const P=G.P,F=D.player.flask;for(const o of G.orbs){o.t-=dt;if(P.flask<F.count&&dist2(o.x,o.y,P.x,P.y)<(F.pickR+P.r)**2){o.t=0;P.flask=Math.min(F.count,P.flask+F.orbFill);G.stats.orbs++;sfx('orb');addNum(P.x,P.y-36,'빛 +','#ffd98a',.9);}}G.orbs=G.orbs.filter(o=>o.t>0);}
