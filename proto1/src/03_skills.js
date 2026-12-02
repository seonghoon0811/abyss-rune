/* ===== 03 스킬: 모두 tick / tryFire / fire 같은 이름을 쓴다 ===== */
class Skill{
 constructor(id){this.id=id;this.d=D.skills[id];this.cdT=0;this.active=false;}
 get cd(){return this.d.cd||this.d.interval;}
 get ready(){return this.cdT<=0;}
 tick(dt){if(this.cdT>0)this.cdT-=dt;}
 tryFire(p){if(!this.ready||p.dashT>0)return false;if(p.skills.rush.active&&this!==p.skills.rush)return false;this.cdT=this.cd;this.fire(p);if(this.id!=='basic')G.stats.casts[this.id]=(G.stats.casts[this.id]||0)+1;return true;}
 fire(p){}
}
/* 범위 안 적에게 피해. 맞힌 수에 따라 멈춤 길이를 조금 늘린다 */
function strike(p,test,mul,knock,stun,hsBase){let n=0;for(const e of G.enemies){if(e.dead||!test(e))continue;const r=p.rollDmg(mul),a=Math.atan2(e.y-p.y,e.x-p.x);e.takeHit(r.d,Math.cos(a)*knock,Math.sin(a)*knock,stun);addNum(e.x+rand(-6,6),e.y-e.r-6,Math.round(r.d),r.crit?'#ffd34d':'#ffffff',r.crit?1.3:1);G.stats.dealt+=r.d;n++;}
 if(n){hitstop(hsBase+Math.min(.03,n*.004));sfx(hsBase>=D.feel.hitstopSkill?'heavy':'hit');if(hsBase>=D.feel.hitstopSkill)shake(Math.min(1,.25+n*.04));}return n;}

class BasicAttack extends Skill{
 constructor(){super('basic');}
 tryFire(p,auto){if(!this.ready||p.dashT>0||p.skills.whirl.active||p.skills.rush.active)return false;
  const d=this.d,near=G.enemies.some(e=>!e.dead&&dist2(e.x,e.y,p.x,p.y)<(d.range+e.r+40)**2);if(!near)return false;this.cdT=d.interval;this.fire(p);return true;}
 fire(p){const d=this.d;slash(p.x,p.y,p.face,d.range,d.arc,'#bfe6ff');sfx('swing');strike(p,e=>inCone(e.x,e.y,p.x,p.y,p.face,d.range,d.arc,e.r),d.mul,d.knock,0,D.feel.hitstopBasic);}
}
class Cleave extends Skill{
 constructor(){super('cleave');}
 fire(p){const d=this.d;slash(p.x,p.y,p.face,d.range,d.arc,'#7fd0ff',.2);sfx('swing');strike(p,e=>inCone(e.x,e.y,p.x,p.y,p.face,d.range,d.arc,e.r),d.mul,d.knock,.15,D.feel.hitstopSkill);}
}
class Whirl extends Skill{
 constructor(){super('whirl');this.t=0;this.tickT=0;}
 tick(dt){super.tick(dt);if(!this.active)return;this.t-=dt;this.tickT-=dt;const p=G.P;
  if(this.tickT<=0){this.tickT=this.d.tick;const r=this.d.radius;ring(p.x,p.y,r,'#7fd0ff');sfx('swing');strike(p,e=>dist2(e.x,e.y,p.x,p.y)<(r+e.r)**2,this.d.mul,this.d.knock,0,D.feel.hitstopBasic);}
  if(this.t<=0)this.active=false;}
 fire(p){this.active=true;this.t=this.d.dur;this.tickT=0;}
}
class Rush extends Skill{
 constructor(){super('rush');this.t=0;this.hit=new Set();}
 tick(dt){super.tick(dt);if(!this.active)return;const p=G.P,v=this.d.dist/this.d.time;p.x+=Math.cos(this.ang)*v*dt;p.y+=Math.sin(this.ang)*v*dt;p.iframe=Math.max(p.iframe,.05);this.t-=dt;
  const w=this.d.width;strike(p,e=>!this.hit.has(e)&&dist2(e.x,e.y,p.x,p.y)<(w+e.r)**2&&(this.hit.add(e),true),this.d.mul,this.d.knock,.2,D.feel.hitstopSkill*.6);
  burst(p.x,p.y,1,'#9fd8ff');if(this.t<=0)this.active=false;}
 fire(p){this.active=true;this.t=this.d.time;this.ang=p.face;this.hit=new Set();sfx('dash');}
}
class Smash extends Skill{
 constructor(){super('smash');this.t=0;}
 tick(dt){super.tick(dt);if(!this.active)return;this.t-=dt;if(this.t<=0){this.active=false;const p=G.P,d=this.d,x=this.tx,y=this.ty;ring(x,y,d.radius,'#9fe0ff');burst(x,y,30,'#9fe0ff');shake(1);sfx('boom');strike({x,y,rollDmg:m=>p.rollDmg(m)},e=>dist2(e.x,e.y,x,y)<(d.radius+e.r)**2,d.mul,d.knock,d.stun,D.feel.hitstopMax);}}
 fire(p){const d=this.d,dx=p.aimX-p.x,dy=p.aimY-p.y,l=Math.hypot(dx,dy),k=l>d.reach?d.reach/l:1;this.tx=p.x+dx*k;this.ty=p.y+dy*k;this.active=true;this.t=d.windup;G.fx.push({k:'mark',x:this.tx,y:this.ty,r:d.radius,t:d.windup,t0:d.windup});}
}
