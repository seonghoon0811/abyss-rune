/* ===== 03 스킬: 모두 tick / tryFire / fire 같은 이름을 쓴다 ===== */
class Skill{
 constructor(id){this.id=id;this.d=D.skills[id];this.cdT=0;this.active=false;}
 get cd(){return this.d.cd||this.d.interval;}
 get ready(){return this.cdT<=0;}
 tick(dt){if(this.cdT>0)this.cdT-=dt;}
 tryFire(p){if(!this.ready||p.dashT>0)return false;if(p.skills.rush.active&&this!==p.skills.rush)return false;this.cdT=this.cd;this.fire(p);G.stats.casts[this.id]=(G.stats.casts[this.id]||0)+1;return true;}
 fire(p){}
}
/* 범위 안 적에게 피해. 맞힌 수에 따라 멈춤 길이를 조금 늘린다 */
/* stg = 스킬의 고정 무력화 수치(네임드·보스만, 장비로 안 늘어남) */
function strike(p,test,mul,knock,stun,hsBase,stg){let n=0;for(const e of G.enemies){if(e.dead||!test(e))continue;const r=p.rollDmg(mul),a=Math.atan2(e.y-p.y,e.x-p.x);e.takeHit(r.d,Math.cos(a)*knock,Math.sin(a)*knock,stun);if(stg&&e.addStagger)e.addStagger(stg);addNum(e.x+rand(-6,6),e.y-e.r-6,Math.round(r.d),r.crit?'#ffd34d':'#ffffff',r.crit?1.3:1);G.stats.dealt+=r.d;n++;}
 if(n&&p===G.P){const U=D.skills.ult;p.ultG=Math.min(U.gauge,p.ultG+Math.min(U.gainCapPerCast,n*U.gainHand));}
 if(n){hitstop(hsBase+Math.min(.03,n*.004));sfx(hsBase>=D.feel.hitstopSkill?'heavy':'hit');if(hsBase>=D.feel.hitstopSkill)shake(Math.min(1,.25+n*.04));}return n;}

/* 좌클릭 내려베기: 대기시간 없음. 누르고 있으면 0.38초마다 계속 나간다(적이 없어도 휘두름) */
class BasicAttack extends Skill{
 constructor(){super('basic');}
 tryFire(p){if(!this.ready||p.dashT>0||p.skills.whirl.active||p.skills.rush.active)return false;this.cdT=this.d.interval;this.fire(p);G.stats.casts.basic=(G.stats.casts.basic||0)+1;return true;}
 fire(p){const d=this.d;p.swingT=.22;slash(p.x,p.y,p.face,d.range,d.arc,'#bfe6ff');sfx('swing');strike(p,e=>inCone(e.x,e.y,p.x,p.y,p.face,d.range,d.arc,e.r),d.mul,d.knock,0,D.feel.hitstopBasic,d.stagger);}
}
class Cleave extends Skill{
 constructor(){super('cleave');}
 fire(p){const d=this.d;p.swingT=.22;slash(p.x,p.y,p.face,d.range,d.arc,'#7fd0ff',.2);sfx('swing');strike(p,e=>inCone(e.x,e.y,p.x,p.y,p.face,d.range,d.arc,e.r),d.mul,d.knock,.15,D.feel.hitstopSkill,d.stagger);}
}
class Whirl extends Skill{
 constructor(){super('whirl');this.t=0;this.tickT=0;}
 tick(dt){super.tick(dt);if(!this.active)return;this.t-=dt;this.tickT-=dt;const p=G.P;
  if(this.tickT<=0){this.tickT=this.d.tick;const r=this.d.radius;ring(p.x,p.y,r,'#7fd0ff');sfx('swing');strike(p,e=>dist2(e.x,e.y,p.x,p.y)<(r+e.r)**2,this.d.mul,this.d.knock,0,D.feel.hitstopBasic,this.d.stagger);}
  if(this.t<=0)this.active=false;}
 fire(p){this.active=true;this.t=this.d.dur;this.tickT=0;}
}
class Rush extends Skill{
 constructor(){super('rush');this.t=0;this.hit=new Set();}
 tick(dt){super.tick(dt);if(!this.active)return;const p=G.P,v=this.d.dist/this.d.time;p.x+=Math.cos(this.ang)*v*dt;p.y+=Math.sin(this.ang)*v*dt;p.iframe=Math.max(p.iframe,.05);this.t-=dt;
  const w=this.d.width;strike(p,e=>!this.hit.has(e)&&dist2(e.x,e.y,p.x,p.y)<(w+e.r)**2&&(this.hit.add(e),true),this.d.mul,this.d.knock,.2,D.feel.hitstopSkill*.6,this.d.stagger);
  burst(p.x,p.y,1,'#9fd8ff');if(this.t<=0)this.active=false;}
 fire(p){this.active=true;this.t=this.d.time;this.ang=p.face;this.hit=new Set();sfx('dash');}
}
/* E 대지 분쇄: 커서 쪽 원형 내려찍기 */
class Smash extends Skill{
 constructor(){super('smash');this.t=0;}
 tick(dt){super.tick(dt);if(!this.active)return;this.t-=dt;if(this.t<=0){this.active=false;const p=G.P,d=this.d,x=this.tx,y=this.ty;ring(x,y,d.radius,'#9fe0ff');burst(x,y,30,'#9fe0ff');shake(1);sfx('boom');strike({x,y,rollDmg:m=>p.rollDmg(m)},e=>dist2(e.x,e.y,x,y)<(d.radius+e.r)**2,d.mul,d.knock,d.stun,D.feel.hitstopMax,d.stagger);}}
 fire(p){const d=this.d,dx=p.aimX-p.x,dy=p.aimY-p.y,l=Math.hypot(dx,dy),k=l>d.reach?d.reach/l:1;this.tx=p.x+dx*k;this.ty=p.y+dy*k;this.active=true;this.t=d.windup;G.fx.push({k:'mark',x:this.tx,y:this.ty,r:d.radius,t:d.windup,t0:d.windup});}
}
/* R 룬 해방(궁극기): 손으로 때린 만큼 게이지가 차고, 가득 차면 커서 쪽 넓은 폭발. 재사용 대기 대신 게이지 */
class Ult extends Skill{
 constructor(){super('ult');this.t=0;}
 get ready(){return G.P.ultG>=this.d.gauge&&!this.active;}
 get cd(){return 0;}
 tick(dt){if(!this.active)return;this.t-=dt;if(this.t<=0){this.active=false;const p=G.P,d=this.d,x=this.tx,y=this.ty;ring(x,y,d.radius,'#ffd98a');ring(x,y,d.radius*.6,'#9fe0ff');burst(x,y,40,'#ffd98a');shake(1);sfx('boom');
  strike({x,y,rollDmg:m=>p.rollDmg(m)},e=>dist2(e.x,e.y,x,y)<(d.radius+e.r)**2,d.mul,d.knock,d.stun,D.feel.hitstopMax,d.stagger);}}
 fire(p){const d=this.d,dx=p.aimX-p.x,dy=p.aimY-p.y,l=Math.hypot(dx,dy),k=l>260?260/l:1;p.ultG=0;this.tx=p.x+dx*k;this.ty=p.y+dy*k;this.active=true;this.t=d.windup;G.fx.push({k:'mark',x:this.tx,y:this.ty,r:d.radius,t:d.windup,t0:d.windup});}
}
/* 자동 칸 스킬: 내가 누르지 않아도 스스로 나간다. 숫자 1로 2칸(잿불·서리) ↔ 4칸(+번개·그림자) 전환.
   자동 피해는 타격 멈춤을 걸지 않는다(내 손 공격의 손맛을 덮지 않게) */
function autoHit(e,mul,col,kb,src){if(e.dead)return;const P=G.P,r=P.rollDmg(mul),a=Math.atan2(e.y-P.y,e.x-P.x);e.takeHit(r.d,Math.cos(a)*(kb||40),Math.sin(a)*(kb||40),0);addNum(e.x+rand(-8,8),e.y-e.r-6,Math.round(r.d),col,r.crit?1.1:.85);G.stats.dealt+=r.d;G.stats.autoDealt+=r.d;}
function nearestEnemy(x,y,range,skip){let n=null,nd=range*range;for(const e of G.enemies){if(e.dead||(skip&&skip.has(e)))continue;const d=dist2(e.x,e.y,x,y);if(d<nd){nd=d;n=e;}}return n;}
class AutoKit{
 constructor(){const A=D.auto;this.emberT=A.ember.every*.5;this.sparkT=A.spark.every*.7;this.bladeT=0;this.bladeOn=true;this.bladeCyc=A.blades.on;this.bladeAng=0;}
 get mode(){return G.autoMode||D.auto.default;}
 has(id){return id==='ember'||id==='blades'||this.mode>=4;}
 update(dt,P){const A=D.auto;
  /* 잿불 구슬: 가까운 적에게 구슬 발사 */
  this.emberT-=dt;if(this.emberT<=0){const t=nearestEnemy(P.x,P.y,A.ember.range);if(t){this.emberT=A.ember.every;const a=Math.atan2(t.y-P.y,t.x-P.x);G.mine.push({x:P.x,y:P.y,vx:Math.cos(a)*A.ember.speed,vy:Math.sin(a)*A.ember.speed,life:A.ember.range/A.ember.speed,r:9});sfx('ember');}else this.emberT=.2;}
  /* 서리 칼날: 몸 주위를 도는 칼날 3개. 켜짐 3초 ↔ 꺼짐 2.5초 */
  this.bladeCyc-=dt;if(this.bladeCyc<=0){this.bladeOn=!this.bladeOn;this.bladeCyc=this.bladeOn?A.blades.on:A.blades.off;}
  this.bladeAng+=dt*5;if(this.bladeOn){this.bladeT-=dt;if(this.bladeT<=0){this.bladeT=A.blades.tick;const B=A.blades;for(const e of G.enemies){if(e.dead)continue;for(let i=0;i<B.n;i++){const a=this.bladeAng+i*TAU/B.n,bx=P.x+Math.cos(a)*B.radius,by=P.y+Math.sin(a)*B.radius;if(dist2(e.x,e.y,bx,by)<(B.bladeR+e.r)**2){autoHit(e,B.mul,B.col,20);break;}}}}}
  if(this.mode<4)return;
  /* 번개 연쇄: 가까운 적부터 최대 4마리를 잇는다 */
  this.sparkT-=dt;if(this.sparkT<=0){const S=A.spark,hit=new Set();let cur=nearestEnemy(P.x,P.y,S.range),px=P.x,py=P.y;const pts=[[px,py]];
   if(!cur){this.sparkT=.2;return;}this.sparkT=S.every;sfx('zap');
   while(cur&&hit.size<S.chains){hit.add(cur);pts.push([cur.x,cur.y]);autoHit(cur,S.mul,S.col,10);px=cur.x;py=cur.y;cur=nearestEnemy(px,py,S.range*.7,hit);}
   G.fx.push({k:'chain',pts,t:.18,t0:.18,col:S.col});}
 }
 /* 그림자 파열: 4칸일 때, 처치한 자리에서 25% 확률로 터진다(파열로 죽은 적은 다시 터지지 않음) */
 onKill(e){if(this.mode<4||G.inShade)return;const S=D.auto.shade;if(rnd()>=S.chance)return;G.inShade=true;ring(e.x,e.y,S.radius,S.col);burst(e.x,e.y,10,S.col);
  for(const o of G.enemies){if(o.dead||o===e)continue;if(dist2(o.x,o.y,e.x,e.y)<(S.radius+o.r)**2)autoHit(o,S.mul,S.col,60);}G.inShade=false;}
}
/* 잿불 구슬 이동·명중 */
function updateMine(dt){const A=D.auto.ember;for(const m of G.mine){m.x+=m.vx*dt;m.y+=m.vy*dt;m.life-=dt;if(blocked(m.x,m.y)){m.life=0;continue;}
  for(const e of G.enemies){if(e.dead)continue;if(dist2(e.x,e.y,m.x,m.y)<(e.r+m.r)**2){autoHit(e,A.mul,A.col,60);burst(m.x,m.y,5,A.col);m.life=0;break;}}}G.mine=G.mine.filter(m=>m.life>0);}
