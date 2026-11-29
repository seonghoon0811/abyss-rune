/* v0.10.40 광선 계열 모양: 대검 참격선 / 활·석궁·쇠뇌 관통탄 / 그 밖(마법사) 줄기 */
const beamStyle=w=>w.wt==='gsword'?'slash':(w.wt==='bow'||w.wt==='xbow'||w.wt==='arb')?'bolt':'flow';
/* ================= 전투 ================= */
/* v0.9.75 원소 상태이상(소울스톤 서바이버의 Burn·Poison·Doom·Weakness·Vulnerable 참고). 지금 피해를 준 스킬(CUR_SRC)의 원소로 확률 적용 */
let CUR_SRC=null;
/* v0.10.9 직업 특색: 스킬 모양별 범위(전방위 omni·앞쪽 dir·그 밖 other)·둔화/빙결 시간(cc, 앞쪽 스킬 dirCC)·보스 피해(boss)·받는 피해(taken)를 직업마다 다르게. 수치는 data/balance.json CLS_K·SHAPE_G */
const CLS_K=BALANCE.CLS_K,SHAPE_G=BALANCE.SHAPE_G,CLS_K0={omni:1,dir:1,other:1,cc:1,dirCC:1,boss:1,taken:1};
const clsK=()=>CLS_K[P.cls]||CLS_K0;
const wGrpT=t=>SHAPE_G.omni.includes(t)?'omni':SHAPE_G.dir.includes(t)?'dir':'other';
const clsAT=t=>clsK()[wGrpT(t)];
const clsA=id=>{const w=id&&WEAPONS[id];return w?clsAT(w.type):1;};
const clsCC=()=>{const K=clsK(),w=CUR_SRC&&WEAPONS[CUR_SRC];return K.cc*(w&&wGrpT(w.type)==='dir'?K.dirCC:1);};
const ST_EL={
 fire:{p:.25,n:'화상',col:'#ff7a2a',f:(e,d)=>{e.burn=Math.max(e.burn||0,d*.4/6);e.burnT=3;}},
 poison:{p:.3,n:'중독',col:'#7ae07a',f:(e,d)=>{if((e.pStk||0)<5){e.pStk=(e.pStk||0)+1;e.pois=(e.pois||0)+d*.05;}e.poisT=4;}},
 dark:{p:.12,n:'파멸',col:'#b07aff',f:(e,d)=>{if(!(e.doomT>0)){e.doomT=2;e.doomD=d;}}},
 holy:{p:.25,n:'약화',col:'#fff0a0',f:e=>{e.weakT=S.t+3;}},
 arcane:{p:.2,n:'취약',col:'#c9a0ff',f:e=>{e.vulnT=Math.max(e.vulnT||0,S.t+2);}},
 ice:{p:.2,n:'둔화',col:'#8fd8ff',f:e=>{e.slowT=Math.max(e.slowT,clsCC()*(e.boss||e.named?CC_RES.dur:1));}},
 light:{p:.12,n:'감전',col:'#ffe34d',f:e=>{if(!e.boss)e.freezeT=Math.max(e.freezeT,.25*clsCC()*(e.named?CC_RES.dur:1));e.zapT=S.t+.3;}},
 blood:{p:.25,n:'출혈',col:'#ff4060',f:(e,d)=>{e.bleed=Math.max(e.bleed||0,d*.25);e.bleedT=2;}},
 phys:{p:.1,n:'강타',col:'#d8d0c0',f:null}
};
const ST_DESC={fire:'25% 확률 화상 — 3초 동안 피해의 40% 추가',poison:'30% 확률 중독 — 4초 동안 피해의 40%, 최대 5중첩',dark:'12% 확률 파멸 — 2초 뒤 같은 피해가 한 번 더',holy:'25% 확률 약화 — 3초 동안 그 적의 몸통 피해 -30%',arcane:'20% 확률 취약 — 2초 동안 받는 피해 +30%',ice:'20% 확률 둔화 1초',light:'12% 확률 감전 — 0.25초 경직(보스 제외)',blood:'25% 확률 출혈 — 2초 동안 피해의 50%',phys:'10% 확률 강타 — 그 한 번의 피해 +50%'};
const stEl=()=>{const w=CUR_SRC&&WEAPONS[CUR_SRC];return w&&w.type!=='rupture'?skillTags(w)[1]:null;};/* 출혈을 터뜨리는 스킬은 자기 출혈을 다시 쌓지 않게 */
const ELITE_BAR=BALANCE.ELITE_BAR;
function giveBar(e){const B=ELITE_BAR,full=e.barMax?e.maxHp/(1-B.hpCut):e.maxHp;e.barMax=full*B.k;e.bar=e.barMax;e.hp=e.maxHp=full*(1-B.hpCut);}/* 체력 일부(hpCut)를 보호막(k)으로 바꿈. 다시 불러도 한 번만 적용 */
function barBreak(e){e.bar=0;e.barBrk=S.t;e.freezeT=Math.max(e.freezeT,ELITE_BAR.stun);e.vulnT=Math.max(e.vulnT||0,S.t+ELITE_BAR.vuln);e.flash=.25;
 S.fx.push({k:'ring',x:e.x,y:e.y,R:e.r*3,life:.45,max:.45,color:'#9fe0ff'});burst(e.x,e.y,'#bfefff',16);S.hs=Math.max(S.hs||0,.05);SFX('ice');
 if(S.nums.length<150)S.nums.push({x:e.x,y:e.y-(e._H||e.r*3)-18,v:'보호막 파괴',life:.95,dc:'#9fe0ff'});}
function hit(e,base,o={}){if(S.arena&&!e.boss){const A=S.arena;if((e.x-A.x)**2+(e.y-A.y)**2>A.R*A.R)return false;}/* v0.9.48 경계 밖 적은 공격 불가 */
 if(e.dead)return;
 const st=P.stats,T=ETYPES[e.type]||{};let d=base*st.dmg*BAL.pdmg*(1+(P.lvl-1)*BAL.lvl)*rand(.9,1.1);if(e.boss||e.named)d*=(BOSS_WT[P.wtype]||1)*clsK().boss;if(e.vulnT>S.t)d*=1.3;SFX('hit');const crit=Math.random()<st.crit;if(crit)d*=st.critMul;
 if(T.armor)d*=T.armor;if(e.arm)d*=e.arm;
 const _el=stEl(),_se=_el&&ST_EL[_el];if(_se&&!_se.f&&Math.random()<_se.p)d*=1.5;
 const _bar=e.bar>0,_noCC=_bar||e.ccImm>0||e.lpF>0;/* v0.10.20 제어 내성(ccImm)·도약 중(lpF)에도 제어 무시 *//* v0.10.10 정예 보호막: 직접 피해를 먼저 막고, 남아 있는 동안 넉백·둔화·빙결·원소 제어 무시 */
 {const k=CUR_SRC||'__ba';const dl=Math.max(0,Math.min(d,Math.max(0,e.hp)+(_bar?e.bar:0)));const M=S.dmgBy||(S.dmgBy={});M[k]=(M[k]||0)+dl;if(dl>0){const D=e.hd||(e.hd={});D[k]=(D[k]||0)+dl;e.hn=(e.hn||0)+1;}}/* v0.10.51 스킬 샤워 지표: 이 적에게 스킬별로 준 피해·맞은 횟수 *//* v0.10.41 스킬별 피해(남은 체력까지만) */
 if(_bar){const ab=Math.min(e.bar,d);e.bar-=ab;e.hp-=d-ab;if(e.bar<=0)barBreak(e);}else e.hp-=d;
 e.flash=.08;if(!_noCC&&_se&&_se.f&&Math.random()<_se.p)_se.f(e,d);
 if(o.kb&&!e.boss&&!_noCC){const sx=o.fx??P.x,sy=o.fy??P.y,dx=e.x-sx,dy=e.y-sy,l=Math.hypot(dx,dy)||1,k=o.kb*(e.named?CC_RES.kb:e.elite?.35:1)*(T.kbRes||1);e.kbx+=dx/l*k;e.kby+=dy/l*k;}
 if(o.slow&&!_noCC)e.slowT=Math.max(e.slowT,o.slow*clsCC()*(e.boss||e.named?CC_RES.dur:1));
 if(o.bleed){e.bleed=Math.max(e.bleed||0,o.bleed);e.bleedT=2;}
 if(o.freeze&&!e.boss&&!_noCC)e.freezeT=Math.max(e.freezeT,o.freeze*clsCC()*(e.named?CC_RES.dur:1));
 if(meta.set.num===0||(meta.set.num===1&&crit)){const m=e._num;if(m&&m.life>.45&&!crit&&!m.crit){m.v+=Math.round(d);m.life=Math.max(m.life,.62);}else if(S.nums.length<140&&(crit||S.nums.length<90)){const nn={x:e.x+rand(-6,6),y:e.y-(e._H||e.r*3)-6,v:Math.round(d),life:.7,crit};S.nums.push(nn);if(!crit)e._num=nn;}}
 {const sx=o.fx??P.x,sy=o.fy??P.y,ha=Math.atan2(e.y-sy,e.x-sx),hy=e.y-(e._H||e.r*3)*.45;
  if(crit){if(S.hfx<60){S.hfx++;S.fx.push({k:'crit',x:e.x,y:hy,a:ha,life:.3,max:.3,s:e.boss?1.6:1});}if((e.boss||e.elite||d>e.maxHp*.3)&&!(S.hsCD>0)){S.hs=e.boss?.06:.045;S.hsCD=.3;}}
  else if(Q()>0&&S.hfx<34&&Math.random()<.55){S.hfx++;S.fx.push({k:'hspark',x:e.x-Math.cos(ha)*e.r*.4,y:hy,a:ha,life:.16,max:.16,s:rand(.8,1.15)*(d>40?1.3:1)});}}
 if(st.lifesteal>0)leech(d*st.lifesteal);
 if(CUR_SRC&&st.chain)chainProc(e,d);
 if(e.hp<=0)kill(e);
}
const heal=v=>{if(P.grievT>S.t)v*=.5;v*=(P.stats&&P.stats.healK)||1;P.hp=Math.min(P.stats.maxHp,P.hp+v);};/* v0.9.78 최종 보스 피격 시 치유 감소 */
/* 적중 회복(흡혈·스킬 흡수)은 합쳐서 초당 최대 체력의 2.5%까지만 */
/* v0.9.28 흡혈: 초당 회복 상한 최대 체력 2.5%→1.5%(스킬 흡수 회복 포함) */
const LEECH=BALANCE.LEECH;
/* v0.10.45 흡혈 재사용 대기: 피해마다 흡혈량을 모았다가 3초(LEECH.cd)에 한 번만 회복, 한 번에 최대 체력의 2%(LEECH.cap)까지 */
function leech(v){if(!(v>0))return;P.lsP=(P.lsP||0)+v;if(S.t-(P.lsT??-99)<LEECH.cd)return;P.lsT=S.t;const a=Math.min(P.lsP,P.stats.maxHp*LEECH.cap);P.lsP=0;if(a>=1){heal(a);if(S.nums.length<150)S.nums.push({x:P.x,y:P.y-26,v:'+'+Math.round(a),life:.7,dc:'#ff5a7a'});}}
const ULT_CH=BALANCE.ULT_CH;
const gainUlt=v=>{P.ult=Math.min(100,P.ult+v*P.stats.ultg);};
/* v0.10.50 스킬 샤워 지표: 일반 몹 처치마다 맞은 서로 다른 스킬 수(0~5+)를 스테이지·판 단위로 셈 */
function ksnAdd(e){if(e.boss||e.elite)return;const D=e.hd||{},cut=(e.maxHp+(e.barMax||0))*BALANCE.KSN.min;let n=0;for(const k in D)if(D[k]>=cut)n++;n=Math.min(5,n);const one=(e.hn||0)<=1?1:0;for(const k of ['ksnSt','ksnRun']){const H=S[k]||(S[k]=[0,0,0,0,0,0,0]);H[n]++;H[6]+=one;}}/* v0.10.51 체력의 10%(KSN.min) 이상을 준 스킬만 셈 + 한 방 처치(맞은 횟수 1) 수는 마지막 칸 */
function ksnMed(H){if(!H)return null;let t=0;for(let i=0;i<6;i++)t+=H[i];if(!t)return null;let c=0;for(let i=0;i<6;i++){c+=H[i];if(c*2>=t)return i;}return null;}
function kill(e){
 e.dead=true;S.kills++;ksnAdd(e);if((e.elite||e.boss)&&!(S.hsCD>0)){S.hs=e.boss?.22:.07;S.hsCD=.35;}if(S.fx.length<480){const H=e._H||e.r*3,c=(ETYPES[e.type]||{}).ghost?'#9fd6ff':'#ff7a30',n=Q()===0?(e.boss?10:e.elite?4:Math.random()<.4?1:0):e.boss?28:e.elite?14:4;for(let i=0;i<n;i++)S.fx.push({k:'ember',x:e.x+rand(-e.r,e.r),y:e.y-rand(0,H*.9),vx:rand(-20,20),vy:rand(-70,-25),life:rand(.4,.9),max:.9,color:c});}if(!(ETYPES[e.type]||{}).ghost)addBlood(e.x,e.y,e.r,e.boss||e.elite);if(!e.boss){(S.corpses||(S.corpses=[])).push({x:e.x,y:e.y,t:S.t});if(S.corpses.length>60)S.corpses.shift();}burst(e.x,e.y,e.color,e.boss?40:e.elite?18:5);
 if(CUR_SRC!=='__ult'){let v=e.boss?ULT_CH.boss:e.elite?ULT_CH.elite:ULT_CH.kill;if(!e.boss){v=Math.min(v,S.ultBud??ULT_CH.burst);S.ultBud=(S.ultBud??ULT_CH.burst)-v;}gainUlt(v);}/* v0.10.15 보스 외 처치 충전은 초당 perSec(최대 burst 저축)까지만 *//* v0.10.13 궁극기로 처치한 적은 궁극기 게이지를 채우지 않음(궁극기 연속 사용 방지) */
 const T=ETYPES[e.type]||{};
 if(T.bomb){const R=T.bomb;S.fx.push({k:'boom',x:e.x,y:e.y,R,life:.35,max:.35,color:'#a8c040'});if((P.x-e.x)**2+(P.y-e.y)**2<(R+P.r)**2)hurtPlayer(e.dmg);}
 if(T.split&&S.enemies.length<BALQ()+50)for(let i=0;i<2;i++)spawnEnemy(T.split,false,e.x+rand(-12,12),e.y+rand(-12,12));
 if(P.stats.boom>0&&Math.random()<P.stats.boom)explode(e.x,e.y,60,26,'#ff7040');
 if(e.boss){bossDead(e);return;}
 if(e.campSp)return;
 if(e.named){bonusXp('named');dropItem(e.x+22,e.y,Math.max(2,tierCap()-1));S.pick.push({k:'soul',x:e.x-12,y:e.y,v:5});toast(`<b style="color:#d080ff">${esc(e.name)}</b> 처치`);}
 if(e.elite){for(let i=0;i<7;i++)dropGem(e.x+rand(-24,24),e.y+rand(-24,24),Math.ceil(e.xp*1.5));dropItem(e.x,e.y,e.champ?2:1);S.pick.push({k:'soul',x:e.x+12,y:e.y,v:e.champ?4:ri(1,2)});if(Math.random()<.5)dropPot(e.x-14,e.y);return;}
 dropGem(e.x,e.y,e.xp);
 const r=Math.random();
 if(r<.008)dropPot(e.x,e.y);else if(r<.011)dropItem(e.x,e.y,0);else if(r<.012)S.pick.push({k:'magnet',x:e.x,y:e.y});
}
function bossDead(e){
 plog('boss',{name:e.name,kind:e.guard?'guard':e.mid?'mid':'final',sec:Math.round(S.t-(e.spawnT||S.t)),hp:Math.round(P.hp/P.stats.maxHp*100)});plogSave();
 S.boss=null;bonusXp(e.mid?'boss':'final');S.shake=14;S.flash=.4;SFX('bossdie');
 const lv=Math.ceil(gsIdx()/2);
 if(e.mid){S.souls+=3+S.act;dropItem(e.x,e.y,2);dropPot(e.x,e.y+30);for(let i=0;i<14;i++)dropGem(e.x+rand(-50,50),e.y+rand(-50,50),3*lv);
  S.estrikes=[];S.ebeams=[];S.ewaves=[];setBanner(e.guard?'수호자 처치':'중간 보스 처치');stageClear();return;}
 S.souls+=8+S.act*4;
 dropItem(e.x-30,e.y,2);dropItem(e.x+30,e.y,2);if(Math.random()<.35)dropItem(e.x,e.y-30,3);dropPot(e.x,e.y+30);
 for(let i=0;i<24;i++)dropGem(e.x+rand(-60,60),e.y+rand(-60,60),5*lv);
 for(const o of S.enemies)if(!o.dead){o.dead=true;burst(o.x,o.y,o.color,2);dropGem(o.x,o.y,o.xp);}
 S.eproj=[];S.estrikes=[];S.ebeams=[];S.ewaves=[];S.epools=[];
 startGather();
 if(S.act===ACT_N&&!S.won){S.won=true;S.souls+=80;setTimeout(()=>endRun(true),2600);}
}
/* 최종 보스 처치 후 맵 전체의 경험치·아이템·상자를 자동으로 끌어온다 */
function openSpot(x,y,d){for(let k=0;k<24;k++){const a=-Math.PI/2+(k%2?1:-1)*Math.ceil(k/2)*.5,r=d+Math.floor(k/12)*60,px=x+Math.cos(a)*r,py=y+Math.sin(a)*r;let ok=true;for(let j=0;j<8&&ok;j++){const b=j*TAU/8;if(blockedPt(px+Math.cos(b)*34,py+Math.sin(b)*34))ok=false;}if(ok&&!blockedPt(px,py))return{x:px,y:py};}return{x,y};}
function startGather(){
 S.gather={t:0,n:0};let opened=0;
 for(const c of chunks.values())for(const o of c.objs)if(!o.done&&o.t!=='shrine'){touchObj(o,true);opened++;}
 for(const g of S.pick)g.gather=true;S.gather.n=S.pick.length;
 setBanner('전리품 자동 수집 중');toast(`맵 전체 전리품 ${S.pick.length}개 수집${opened?` · 상자·항아리 ${opened}개 개봉`:''}`);SFX('gather');
}
function updateGather(dt){
 const G=S.gather;G.t+=dt;for(const g of S.pick)g.gather=true;
 if((!S.pick.length&&G.t>1)||G.t>7){S.gather=null;for(const g of S.pick)g.dead=true;S.pick=[];
  S.portal=openSpot(P.x,P.y,170);if(S.arena){const A=S.arena;if(Math.hypot(S.portal.x-A.x,S.portal.y-A.y)>A.R-60){const o=arenaPt(S.portal.x,S.portal.y,90);S.portal.x=o.x;S.portal.y=o.y;}}setBanner(S.act===ACT_N?'모든 막 정복':'포탈로 다음 막에 진입하세요');SFX('portal');}
}
/* v0.9.59 이동 제약 완화: 둔화 40%→20%, 한 번에 최대 0.6초, 풀린 뒤 1.5초 면역 · 피격 무적 0.3→0.45초 · 큰 피격 멈춤은 체력 20% 이상일 때만 */
const MOVE_FREE=BALANCE.MOVE_FREE;
function slowPlayer(t){if(P.slowImm>0)return;const n=Math.min(MOVE_FREE.slowMax,t);if(P.slowT<=0)P.slowImm=n+MOVE_FREE.imm;P.slowT=Math.max(P.slowT,n);}
/* v0.10.17 방어력은 적 수준(난이도 지수)에 비례해 효과가 줄어듦: 감소율 = 방어력 ÷ (방어력 + k0 + kg×지수), 최대 75%.
   예전 식(100 ÷ (100 + 방어력×6))은 장비 방어력이 쌓이면 후반 피해가 85% 넘게 줄어 몹 한 대가 최대 체력의 1% 안팎이 됐음. 수치는 data/balance.json ARMOR */
const ARMOR=BALANCE.ARMOR;
function armorK(){const a=Math.max(0,P.stats.armor);return 1-Math.min(ARMOR.cap,a/(a+ARMOR.k0+ARMOR.kg*gsIdx()));}
function hurtPlayer(d){
 if(P.iframe>0||P.dashT>0)return;
 let dmg=d;if(P.shMax>0){P.shT=S.t;if(P.sh>0){const need=dmg*SHIELD.cost;if(P.sh>=need){P.sh-=need;S.nums.push({x:P.x,y:P.y-20,v:Math.round(need),life:.6,crit:false,dc:'#7fc8ff'});dmg=0;}else{dmg-=P.sh/SHIELD.cost;P.sh=0;P.shBrk=S.t;S.fx.push({k:'ring',x:P.x,y:P.y,R:P.r*3,life:.3,max:.3,color:'#7fc8ff'});if(S.nums.length<150)S.nums.push({x:P.x,y:P.y-34,v:'보호막 파괴',life:.95,dc:'#9fe0ff'});}}}dmg*=armorK()*P.stats.taken;/* v0.10.44 보호막은 방어력·피해 감소 없이 원래 피해를 그대로 받고, 남은 피해만 방어력 적용 */if(dmg>0)P.lastHurt={src:plogSrc(),d:Math.round(dmg),t:S.t};P.hp-=dmg;if(S.boss&&S.boss.fin&&!S.boss.dead){if(!(P.grievT>S.t))setBanner('치유 감소 · 4초간 회복 절반');P.grievT=S.t+4;}if(dmg>P.stats.maxHp*MOVE_FREE.hsK&&!(S.hsCD>0)){S.hs=.06;S.hsCD=1;}P.iframe=MOVE_FREE.iframe;SFX('hurt');S.shake=Math.min(12,S.shake+5);S.hurt=.25;
 if(dmg>0)S.nums.push({x:P.x,y:P.y-20,v:Math.round(dmg),life:.7,crit:false,me:true});
}
const shoot=(x,y,dx,dy,spd,dmg,r,color,slow,life)=>S.eproj.push({x,y,vx:dx*spd,vy:dy*spd,dmg,r,color,life:life||6,slow});
function chainFrom(x,y,n,dmg,col,skip){let cx=x,cy=y;const hs=new Set(skip?[skip]:[]),pts=[[x,y]];
 for(let c=0;c<n;c++){let best=null,bd=200*200;for(const e of S.enemies){if(e.dead||hs.has(e))continue;const d=(e.x-cx)**2+(e.y-cy)**2;if(d<bd){bd=d;best=e;}}if(!best)break;hs.add(best);pts.push([best.x,best.y]);hit(best,dmg,{kb:30});cx=best.x;cy=best.y;}
 if(pts.length>1)S.fx.push({k:'bolt',pts,life:.18,max:.18,color:col});}
function explode(x,y,R,dmg,color,o={}){
 query(x,y,R+40,e=>{if((e.x-x)**2+(e.y-y)**2<(R+e.r)**2)hit(e,dmg,{kb:o.kb||150,fx:x,fy:y,freeze:o.freeze,slow:o.slow});});
 S.fx.push({k:'boom',x,y,R,life:.3,max:.3,color});SFX('boom',Math.min(1,.35+R/160));
}
function burst(x,y,color,n){for(let i=0;i<n&&S.fx.length<520;i++){const a=rand(0,TAU),s=rand(40,200);S.fx.push({k:'spark',x,y,vx:Math.cos(a)*s,vy:Math.sin(a)*s,life:rand(.25,.55),max:.55,color});}}
function gainXp(v){if(P.lvl>=LVMAX){P.xp=0;return;}P.xp+=v*P.stats.xp;while(P.xp>=P.need&&P.lvl<LVMAX){P.xp-=P.need;P.lvl++;P.need=xpNeed(P.lvl);S.pendingLv++;}if(P.lvl>=LVMAX)P.xp=0;}

/* ================= 무기 동작 ================= */
const wp0=id=>{const w=WEAPONS[id];return w.lv[Math.min(P.weapons[id],w.lv.length)-1];};
/* v0.9.74 유형·원소 패시브 배율을 피해 값에만 곱한 사본(레벨·배율이 바뀔 때만 새로 만듦) */
const wp=id=>{const L=wp0(id),m=wMul(id);if(m===1)return L;const C=P._wpc||(P._wpc={}),k=P.weapons[id]+':'+m;let o=C[id];if(!o||o._k!==k){o=Object.assign({},L);for(const f of ['dmg','dps','pool','zap'])if(typeof o[f]==='number')o[f]*=m;o._k=k;C[id]=o;}return o;};
/* v0.9.36 스킬당 동시 개체 상한: 시전으로 생긴 장판·낙하·회오리·덫·포탑에 스킬 id를 붙이고, 넘치면 같은 스킬의 가장 오래된 것부터 지움 */
const INST_K=['pools','strikes','torn','traps','turrets'],INST_MAX={pools:3,strikes:6,torn:2,traps:4,turrets:2},INST_TOT={pools:10,strikes:16};/* 착탄 후 생기는 장판은 전체 상한으로 */
function instCap(id,L0){INST_K.forEach((k,i)=>{const A=S[k];for(let j=L0[i];j<A.length;j++)A[j].sid=id;let n=0;for(let j=A.length-1;j>=0;j--)if(A[j].sid===id&&A[j].look!=='fissure'&&++n>INST_MAX[k])A.splice(j,1);});}/* v0.10.28 균열은 0.05초 간격으로 곧바로 터지므로 스킬당 낙하 상한(6)에서 제외 — 11~16칸 중 6칸만 남던 문제 */
function updateWeapons(dt){
 const st=P.stats;CUR_SRC=null;basicAttack(dt);
 if(P.combo){const C=P.combo;C.t-=dt;if(C.t<=0){C.t=.09;C.n--;const tg=nearest(P.x,P.y,C.len+30);if(tg){const a=Math.atan2(tg.y-P.y,tg.x-P.x),half=C.arc/2;P.atkT=S.t;P.atkA=a;query(P.x,P.y,C.len+40,e=>{const dx=e.x-P.x,dy=e.y-P.y,d=Math.hypot(dx,dy);if(d>C.len+e.r)return;const da=Math.abs(((Math.atan2(dy,dx)-a+Math.PI*3)%TAU)-Math.PI);if(da>half&&d>e.r+P.r)return;hit(e,C.dmg,{kb:C.kb,bleed:C.bleed?C.dmg*C.bleed:0});});S.fx.push({k:'slash',x:P.x,y:P.y,a:a+(C.n%2?.3:-.3),len:C.len,arc:C.arc,life:.16,max:.16,color:C.col});SFX('slash');}if(C.n<=0)P.combo=null;}}
 const A0=st.area;try{for(const id in P.weapons){CUR_SRC=id;st.area=A0*clsA(id);/* 스킬 모양별 직업 범위 */
  const w=WEAPONS[id],p=wp(id);
  if(w.type==='orbit'){orbit(id,p,dt,st);continue;}
  if(w.type==='aura'){P.ws[id]=(P.ws[id]||0)-dt;if(P.ws[id]<=0){P.ws[id]=p.tick;const R=p.rad*st.area;query(P.x,P.y,R+40,e=>{if((e.x-P.x)**2+(e.y-P.y)**2<(R+e.r)**2){hit(e,p.dmg,{slow:p.slow});if(p.vuln)e.vulnT=S.t+.8;}});}continue;}
  if(w.type==='summon'){summon(id,p,dt,st);continue;}
  if(w.type==='whirl'){let s2=P.ws[id];if(!s2||typeof s2!=='object')s2=P.ws[id]={t:1,on:0,tk:0};
   if(s2.on>0){s2.on-=dt;P.whirling=Math.max(P.whirling||0,s2.on);s2.tk-=dt;const R=p.rad*st.area;
    if(s2.tk<=0){s2.tk=p.tick;query(P.x,P.y,R+40,e=>{if((e.x-P.x)**2+(e.y-P.y)**2<(R+e.r)**2){hit(e,p.dmg,{kb:70});if(p.heal)leech(p.heal);}});}
    if(p.pull)query(P.x,P.y,R*1.8,e=>{if(e.boss||e.named)return;const dx=P.x-e.x,dy=P.y-e.y,d=Math.hypot(dx,dy)||1;if(d>R*.6){e.x+=dx/d*p.pull*dt;e.y+=dy/d*p.pull*dt;}});}
   else{s2.t-=dt;if(s2.t<=0&&nearest(P.x,P.y,p.rad*st.area+90)){s2.on=p.dur;s2.t=p.cd*st.cd;}}
   continue;}
  /* v0.10.40 광선 컨셉 정리(BALANCE.BEAM_STYLE): 대검 = 예고 뒤 크고 느린 참격선 · 활/석궁/쇠뇌 = 한 발씩 꿰뚫는 화살·볼트 · 마법사 = 끊기지 않고 천천히 돌아가는 줄기
     초당 피해는 기존과 비슷하게(한 번에 크게 = 기존 틱 피해 × 간격 / 틱 × eff) */
  if(w.type==='beam'){const sty=beamStyle(w),BS=BALANCE.BEAM_STYLE,C=BS[sty];
   const lineHit=(a,L,hw,dmg)=>{const cx=Math.cos(a),cy=Math.sin(a);query(P.x+cx*L/2,P.y+cy*L/2,L/2+hw+40,e=>{const dx=e.x-P.x,dy=e.y-P.y,al=dx*cx+dy*cy,pe=Math.abs(-dx*cy+dy*cx);if(al>0&&al<L+e.r&&pe<hw+e.r){hit(e,dmg,{slow:p.slow,freeze:p.freeze});if(p.heal)leech(p.heal);}});};
   let s=P.ws[id];if(!s||typeof s!=='object')s=P.ws[id]={t:0,a:null,lk:0,pend:null};
   if(sty==='flow'){const L=p.len*st.area,hw=p.w*st.area/2,tg=nearest(P.x,P.y,L);
    if(tg){const ta=Math.atan2(tg.y-P.y,tg.x-P.x);if(s.a===null)s.a=ta;else{const d=((ta-s.a)%TAU+TAU*1.5)%TAU-Math.PI,mx=C.turn*dt;s.a+=Math.max(-mx,Math.min(mx,d));}s.lk=C.linger;}else s.lk-=dt;
    if(s.a!==null&&s.lk>0){s.t-=dt;if(s.t<=0){s.t=p.tick;lineHit(s.a,L,hw,p.dmg);}
     let bm=S.beams.find(b=>b.id===id);if(!bm){bm={id,sty:'flow',x:P.x,y:P.y,a:s.a,len:L,w:hw*2,life:.2,max:.2,col:w.col};S.beams.push(bm);}bm.a=s.a;bm.len=L;bm.w=hw*2;bm.life=bm.max=.2;}
    continue;}
   const L=p.len*st.area*(C.len||1),hw=p.w*st.area/2*(C.w||1),per0=w.tier==='base'?C.cd:C.cdx,dmg=p.dmg/p.tick*per0*(w.tier==='base'?C.eff:(C.effx??C.eff));
   if(s.pend){s.pend.t-=dt;if(s.pend.t<=0){const a=s.pend.a;s.pend=null;lineHit(a,L,hw,dmg);S.beams.push({id:id+'#',sty:'slash',x:P.x,y:P.y,a,len:L,w:hw*2,life:C.life,max:C.life,col:w.col});S.shake=Math.max(S.shake||0,4);SFX('slash');}continue;}
   s.t-=dt;if(s.t>0)continue;const tg=nearest(P.x,P.y,L);if(!tg)continue;s.t=per0*st.cd;const a=Math.atan2(tg.y-P.y,tg.x-P.x);
   if(sty==='slash'){s.pend={t:C.delay,a};S.beams.push({id:id+'~',sty:'tele',x:P.x,y:P.y,a,len:L,w:hw*2,life:C.delay,max:C.delay,col:w.col});}
   else{lineHit(a,L,hw,dmg);S.beams.push({id:id+'>'+S.t,sty:'bolt',x:P.x,y:P.y,a,len:L,w:Math.max(8,hw*.9),life:C.life,max:C.life,col:w.col,look:w.wt});SFX('bolt');}
   continue;}
  if(P.wt[id]===undefined)P.wt[id]=rand(0,.4);
  P.wt[id]-=dt;if(P.wt[id]>0)continue;
  const L0=INST_K.map(k=>S[k].length),Lp=S.proj.length;const ok=fireW(w,p,st);instCap(id,L0);for(let j=Lp;j<S.proj.length;j++)S.proj[j].sid=id;P.wt[id]=ok?p.cd*st.cd:.15;if(ok)SFX(wSnd(w));
 }}finally{st.area=A0;}
 CUR_SRC=null;
}
/* 장착 무기 계열의 기본 공격 (항상 자동) */
function basicAttack(dt){
 const W=WTYPES[curWT()];if(!W||P.leap)return;const b=W.ba,st=P.stats;
 P.bt-=dt;if(P.bt>0)return;
 const it=P.gear.weapon,dm=b.dmg*(1+(it?it.il*.06:0));
 if(b.k==='melee'||b.k==='spin'){
  const len=b.len*st.area,tg=nearest(P.x,P.y,len+30);if(!tg){P.bt=.08;return;}
  P.bt=b.cd*st.cd;P.atkT=S.t;const a=P.atkA=Math.atan2(tg.y-P.y,tg.x-P.x);P.bc++;
  const heavy=b.heavy&&P.bc%b.heavy===0,mul=heavy?1.8:1,L=len*(heavy?1.25:1),arc=b.k==='spin'?TAU:b.arc*(heavy?1.3:1),half=arc/2;
  query(P.x,P.y,L+40,e=>{const dx=e.x-P.x,dy=e.y-P.y,d=Math.hypot(dx,dy);if(d>L+e.r)return;if(arc<TAU){const da=Math.abs(((Math.atan2(dy,dx)-a+Math.PI*3)%TAU)-Math.PI);if(da>half&&d>e.r+P.r)return;}hit(e,dm*mul,{kb:b.kb*(heavy?1.5:1),bleed:b.bleed?dm*b.bleed:0});});
  S.fx.push({k:'slash',x:P.x,y:P.y,a,len:L,arc:b.k==='spin'?TAU*.96:arc,life:b.k==='spin'?.3:.22,max:b.k==='spin'?.3:.22,color:heavy?'#ffd080':b.k==='spin'?'#ff8a6a':'#f0e0d0'});
  if(heavy)S.shake=Math.min(12,S.shake+3);SFX(heavy?'heavy':'slash');return;}
 const tg=nearest(P.x,P.y,520);if(!tg){P.bt=.08;return;}
 P.bt=b.cd*st.cd;P.atkT=S.t;const a0=P.atkA=Math.atan2(tg.y-P.y,tg.x-P.x),n=b.n+(b.n>1?st.proj:0);
 let col=CLASSES[P.cls].color,boom=b.boom||0,slow=0,zap=b.zap||0,snd=b.look==='arrow'?'arrow':b.look==='bolt'?'bolt':'magic';
 if(b.elem){P.el=(P.el+1)%3;if(P.el===0){col='#ff7a30';snd='fire';}else if(P.el===1){col='#9fe0ff';boom=0;slow=1.2;snd='ice';}else{col='#d0e0ff';boom=0;zap=10;snd='zap';}}
 for(let i=0;i<n;i++){const a=a0+(i-(n-1)/2)*b.spread;S.proj.push({k:'shot',look:b.look,col,x:P.x,y:P.y,vx:Math.cos(a)*b.spd,vy:Math.sin(a)*b.spd,r:b.look==='orb'?10:5,dmg:dm,pierce:b.pierce,hit:new Set(),life:b.life||1.1,slow,boom:boom*st.area,zap,zr:(b.zr||70)*st.area,zt:0,home:b.home,basic:1});}
 SFX(snd);
}
function orbit(id,p,dt,st){
 const n=p.n+st.proj,R=p.rad*st.area,hr=p.size*st.area;
 P.ws[id]=(P.ws[id]||0)+dt*p.spin;
 for(let i=0;i<n;i++){const a=P.ws[id]+i*TAU/n,ax=P.x+Math.cos(a)*R,ay=P.y+Math.sin(a)*R;
  query(ax,ay,hr+40,e=>{if((e.hc[id]||0)>S.t)return;if((e.x-ax)**2+(e.y-ay)**2<(hr+e.r)**2){e.hc[id]=S.t+p.hitcd;hit(e,p.dmg,{kb:p.kb,fx:P.x,fy:P.y,slow:p.slow});if(p.heal)leech(p.heal);}});}
}
/* v0.9.39 소환수: 피해 2배, 공격 간격 20% 단축, 때린 대상 주변 45 범위에 50% 피해(군중에도 쓸모), 보스·네임드에 +25% */
const SUMMON_K=BALANCE.SUMMON_K;
function summon(id,p,dt,st){
 const L=P.sum[id]||(P.sum[id]=[]),n=p.n+st.proj;
 while(L.length<n)L.push({x:P.x+rand(-30,30),y:P.y+rand(-30,30),cd:0,tg:null,rt:0,ph:rand(0,TAU),fa:0});
 L.forEach((s,i)=>{
  s.cd-=dt;s.rt-=dt;s.ph+=dt*10;
  if(!s.tg||s.tg.dead||s.rt<=0){s.rt=.4;let best=null,bd=1e12;for(const e of S.enemies){if(e.dead||(e.x-P.x)**2+(e.y-P.y)**2>420*420)continue;const ds=(e.x-s.x)**2+(e.y-s.y)**2;if(ds<bd){bd=ds;best=e;}}s.tg=best;}
  let tx,ty;if(s.tg){tx=s.tg.x;ty=s.tg.y;}else{const a=S.t*1.5+i*TAU/L.length;tx=P.x+Math.cos(a)*55;ty=P.y+Math.sin(a)*55;}
  const dx=tx-s.x,dy=ty-s.y,d=Math.hypot(dx,dy)||1,v=Math.min(d/Math.max(dt,1e-3),p.spd);s.x+=dx/d*v*dt;s.y+=dy/d*v*dt;s.fa=Math.atan2(dy,dx);
  const sz=p.size*st.area;
  if(s.tg&&s.cd<=0&&d<s.tg.r+sz+4){s.cd=p.hitcd*SUMMON_K.hitcd;const T0=s.tg,dm=p.dmg*SUMMON_K.dmg;hit(T0,dm*(T0.boss||T0.named?SUMMON_K.big:1),{kb:80,fx:s.x,fy:s.y});query(T0.x,T0.y,SUMMON_K.splash+30,o=>{if(o!==T0&&(o.x-T0.x)**2+(o.y-T0.y)**2<(SUMMON_K.splash+o.r)**2)hit(o,dm*SUMMON_K.spl,{kb:30,fx:T0.x,fy:T0.y});});}
  if((s.x-P.x)**2+(s.y-P.y)**2>620*620){s.x=P.x;s.y=P.y;}
 });
}
function fireW(w,p,st){
 const t=nearest(P.x,P.y,w.type==='chain'?340:w.type==='nova'?p.rad*st.area:480);
 switch(w.type){
  case 'shot':{
   let t2=t;if(p.mode==='strong'){const ns=inReach();if(!ns.length)return false;t2=ns.reduce((a,b)=>(b.boss?1e9:b.elite?1e6:0)+b.maxHp>(a.boss?1e9:a.elite?1e6:0)+a.maxHp?b:a);}
   if((p.mode==='aim'||p.mode==='strong')&&!t2)return false;
   if(p.mode==='radial'&&!nearest(P.x,P.y,420))return false;
   const n=p.mode==='radial'?p.n+st.proj*2:p.n+st.proj,dirs=p.dirs||1;
   if(p.mode==='multi'){const ns=S.enemies.filter(e=>!e.dead&&(e.x-P.x)**2+(e.y-P.y)**2<600*600).sort((a,b)=>((a.x-P.x)**2+(a.y-P.y)**2)-((b.x-P.x)**2+(b.y-P.y)**2)).slice(0,p.n+st.proj);if(!ns.length)return false;
    for(const e of ns){const a=Math.atan2(e.y-P.y,e.x-P.x);S.proj.push({k:'shot',look:p.look,col:w.col,x:P.x,y:P.y,vx:Math.cos(a)*p.spd,vy:Math.sin(a)*p.spd,r:p.size,dmg:p.dmg,pierce:p.pierce,hit:new Set(),life:p.life,slow:p.slow,boom:p.boom?p.boom*st.area:0,zap:0,zr:0,zt:0,frz:p.freeze});}return true;}
   const b=p.mode==='aim'||p.mode==='strong'?Math.atan2(t2.y-P.y,t2.x-P.x):Math.atan2(P.dy,P.dx);
   for(let k=0;k<dirs;k++){const bb=b+k*TAU/dirs;
    for(let i=0;i<n;i++){const a=p.mode==='radial'?b+i*TAU/n:bb+(i-(n-1)/2)*p.spread+(p.mode==='move'?rand(-.05,.05):0);
     S.proj.push({k:'shot',look:p.look,home:p.home,col:w.col,x:P.x,y:P.y,vx:Math.cos(a)*p.spd,vy:Math.sin(a)*p.spd,r:p.size*(p.look==='spear'||p.look==='wave'||p.look==='net'?st.area:1),dmg:p.dmg,pierce:p.pierce,hit:new Set(),life:p.life,slow:p.slow,boom:p.boom?p.boom*st.area:0,zap:p.zap||0,zr:(p.zr||0)*st.area,zt:0,frz:p.freeze,vuln:p.vuln,hook:p.hook,chainHit:p.chainHit,emit:p.emit,et:0});}
    if(p.mode==='radial')break;}
   return true;}
  case 'bomb':{
   if(!t)return false;
   const n=p.n+st.proj,near=p.lob?S.enemies.filter(e=>!e.dead&&(e.x-P.x)**2+(e.y-P.y)**2<450*450):null;
   for(let i=0;i<n;i++){const tg=p.lob&&near.length?pick(near):t,a=Math.atan2(tg.y-P.y,tg.x-P.x)+(i-(n-1)/2)*p.spread,dist=Math.hypot(tg.x-P.x,tg.y-P.y),life=p.lob?Math.max(.2,dist/p.spd):1.8;
    S.proj.push({k:'bomb',col:w.col,lob:p.lob,x:P.x,y:P.y,vx:Math.cos(a)*p.spd,vy:Math.sin(a)*p.spd,r:8,dmg:p.dmg,aoe:p.aoe*st.area,life,max:life,pool:p.pool||0,pdur:p.pdur||0});}
   return true;}
  case 'chain':{
   if(!t)return false;let cur=t;const hits=new Set(),pts=[[P.x,P.y]],ch=p.chain+st.proj,jr=(170*st.area)**2;
   for(let c=0;c<=ch&&cur;c++){hits.add(cur);pts.push([cur.x,cur.y]);const cx=cur.x,cy=cur.y;hit(cur,p.dmg,{kb:40});if(p.boom)explode(cx,cy,p.boom*st.area,p.dmg*.6,w.col);
    let best=null,bd=jr;for(const e of S.enemies){if(e.dead||hits.has(e))continue;const d=(e.x-cx)**2+(e.y-cy)**2;if(d<bd){bd=d;best=e;}}cur=best;}
   S.fx.push({k:'bolt',pts,life:.2,max:.2,color:w.col});return true;}
  case 'nova':{
   if(!t)return false;const R=p.rad*st.area;
   query(P.x,P.y,R+40,e=>{if((e.x-P.x)**2+(e.y-P.y)**2<(R+e.r)**2)hit(e,p.dmg,{kb:p.kb,slow:p.slow,freeze:p.freeze});});
   S.fx.push({k:'ring',x:P.x,y:P.y,R,life:.4,max:.4,color:w.col});if(p.kb>300)S.shake=Math.min(12,S.shake+4);if(p.buff){P.cryT=p.bdur;P.cryAmt=p.buff;recalc();S.fx.push({k:'ring',x:P.x,y:P.y,R:R*.5,life:.6,max:.6,color:'#ffcf40'});}return true;}
  case 'strike':{
   if(!t)return false;const n=p.n+st.proj*(p.spreadR?3:1),near=inReach(),ctr=near.length?pick(near):t;
   if(p.strong&&near.length){const so=near.slice().sort((a,b)=>((b.boss?1e9:b.elite?1e6:0)+b.maxHp)-((a.boss?1e9:a.elite?1e6:0)+a.maxHp));for(let i=0;i<n;i++){const e=so[i%so.length];explode(e.x,e.y,p.aoe*st.area,p.dmg,w.col,{kb:p.kb});S.fx.push({k:'slam',x:e.x,y:e.y,R:p.aoe*st.area,life:.45,max:.45,color:w.col});}S.shake=Math.min(14,S.shake+5);return true;}
   for(let i=0;i<n;i++){let x,y;const R=p.aoe*st.area;if(p.spreadR){const a=rand(0,TAU),d=Math.sqrt(Math.random())*p.spreadR*st.area;x=ctr.x+Math.cos(a)*d;y=ctr.y+Math.sin(a)*d;}else{const e=near.length?pick(near):t;x=e.x+rand(-14,14);y=e.y+rand(-14,14);}
    if(p.delay>0)S.strikes.push({x,y,t:p.delay*rand(.85,1.2)+(p.spreadR?rand(0,.7):0),max:p.delay,dmg:p.dmg,R,look:p.look,col:w.col,kb:p.kb});
    else{explode(x,y,R,p.dmg,w.col,{kb:p.kb});if(p.chainOut)chainFrom(x,y,p.chainOut,p.dmg*.5,'#d0e8ff');S.fx.push({k:p.look==='slam'?'slam':'smite',x,y,R,life:p.look==='slam'?.45:.25,max:p.look==='slam'?.45:.25,color:w.col});if(p.look==='slam')S.shake=Math.min(14,S.shake+5);}}
   return true;}
  case 'boomer':{
   if(!t)return false;const n=p.n+st.proj,b=Math.atan2(t.y-P.y,t.x-P.x);
   for(let i=0;i<n;i++){const a=b+(i-(n-1)/2)*.5;S.proj.push({k:'boomer',col:w.col,look:p.look,boom:p.boom||0,x:P.x,y:P.y,a,out:true,dist:0,range:p.range*st.area,spd:p.spd,dmg:p.dmg,r:p.size*st.area,hit:new Set(),life:4,spin:0});}
   return true;}
  case 'thrust':{
   const tg=nearest(P.x,P.y,p.len*st.area+60);if(!tg)return false;
   const fa=Math.atan2(tg.y-P.y,tg.x-P.x),len=p.len*st.area,wd=p.w||16,n=p.n||1;
   for(let k=0;k<n;k++){const a=fa+(k-(n-1)/2)*(p.spread||.25),c=Math.cos(a),sn=Math.sin(a);
    query(P.x+c*len/2,P.y+sn*len/2,len/2+60,e=>{const dx=e.x-P.x,dy=e.y-P.y,t=dx*c+dy*sn,pp=Math.abs(-dx*sn+dy*c);if(t<-e.r||t>len+e.r||pp>wd+e.r)return;
     hit(e,p.dmg,{kb:p.kb||200});if(p.slow)e.slowT=Math.max(e.slowT,p.slow*(e.boss||e.named?CC_RES.dur:1));});
    S.fx.push({k:'thrust',x:P.x,y:P.y,a,len,w:wd,life:.22,max:.22,color:w.col});}
   return true;}
  case 'whip':{
   const tg=nearest(P.x,P.y,p.len*st.area+60);if(!tg)return false;
   const fa=Math.atan2(tg.y-P.y,tg.x-P.x),len=p.len*st.area,half=p.arc/2;
   for(let s2=0;s2<p.sides;s2++){const a=fa+s2*Math.PI;
    query(P.x,P.y,len+40,e=>{const dx=e.x-P.x,dy=e.y-P.y,d=Math.hypot(dx,dy);if(d>len+e.r)return;let da=Math.abs(((Math.atan2(dy,dx)-a+Math.PI*3)%TAU)-Math.PI);if(da>half&&d>e.r+P.r)return;
     hit(e,p.dmg,{kb:170,bleed:p.dmg*p.bleed});if(p.heal)leech(p.heal);});
    S.fx.push({k:'slash',x:P.x,y:P.y,a,len,arc:p.arc,life:.28,max:.28,color:w.col});}
   S.shake=Math.min(12,S.shake+1.5);return true;}
  case 'fissure':{
   const tg=nearest(P.x,P.y,420);if(!tg)return false;const a=Math.atan2(tg.y-P.y,tg.x-P.x),cx=Math.cos(a),cy=Math.sin(a);
   const fan=p.fan||1;for(let f=0;f<fan;f++){const aa=a+(f-(fan-1)/2)*.42,ux=Math.cos(aa),uy=Math.sin(aa);for(let k=0;k<p.n+st.proj*2;k++)S.strikes.push({x:P.x+ux*(40+k*p.gap*st.area)+rand(-8,8),y:P.y+uy*(40+k*p.gap*st.area)+rand(-8,8),t:.05+k*.05,max:.05+k*.05,dmg:p.dmg,R:p.aoe*st.area,look:'fissure',col:w.col,kb:120,pool:p.pool});}
   return true;}
  case 'cross':{
   const tg=nearest(P.x,P.y,p.len*st.area+40);if(!tg)return false;const a=Math.atan2(tg.y-P.y,tg.x-P.x),L=p.len*st.area,cx=P.x+Math.cos(a)*L*.45,cy=P.y+Math.sin(a)*L*.45;
   for(const d of [a+Math.PI/4,a-Math.PI/4]){const ux=Math.cos(d),uy=Math.sin(d);query(cx,cy,L/2+40,e=>{const dx=e.x-cx,dy=e.y-cy,al=dx*ux+dy*uy,pe=Math.abs(-dx*uy+dy*ux);if(Math.abs(al)<L/2+e.r&&pe<p.w+e.r)hit(e,p.dmg,{kb:160,bleed:p.bleed?p.dmg*p.bleed:0});});
    S.fx.push({k:'xline',x:cx,y:cy,a:d,len:L,w:p.w,life:.25,max:.25,color:w.col});}
   S.shake=Math.min(12,S.shake+2);return true;}
  case 'combo':{
   const tg=nearest(P.x,P.y,p.len*st.area+40);if(!tg)return false;P.combo={n:p.hits,t:0,dmg:p.dmg,len:p.len*st.area,arc:p.arc,col:w.col,bleed:p.bleed||0,kb:p.kb||90};return true;}
  case 'rupture':{
   const R=p.rad*st.area,tg=[];query(P.x,P.y,R+40,e=>{if(e.bleedT>0&&(e.x-P.x)**2+(e.y-P.y)**2<R*R)tg.push(e);});if(!tg.length)return false;
   for(const e of tg.slice(0,p.max)){const d=(e.bleed||10)*p.mult+p.dmg;hit(e,d,{kb:60});burst(e.x,e.y,'#ff2030',8);if(p.boom)explode(e.x,e.y,p.boom*st.area,d*.4,w.col);}return true;}
  case 'corpse':{
   const cs=(S.corpses||[]).filter(c=>(c.x-P.x)**2+(c.y-P.y)**2<480*480);if(!cs.length)return false;const use=cs.slice(-(p.n+st.proj));
   for(const c of use){explode(c.x,c.y,p.aoe*st.area,p.dmg,w.col,{kb:200});S.corpses.splice(S.corpses.indexOf(c),1);burst(c.x,c.y,'#a0ff70',8);}return true;}
  case 'leap':{
   const ns=onScreen().filter(e=>(e.x-P.x)**2+(e.y-P.y)**2<380*380);if(!ns.length)return false;let tg=ns[0],best=-1;
   for(let i=0;i<Math.min(12,ns.length);i++){const c=pick(ns);let cnt=0;query(c.x,c.y,110,()=>cnt++);if(cnt>best){best=cnt;tg=c;}}
   if(p.path){/* 망령 돌진: 플레이어 위치에서 대상까지 일직선으로 영혼이 돌진하며 경로의 적을 날린다 */
    const dx=tg.x-P.x,dy=tg.y-P.y,L=Math.hypot(dx,dy)||1,ux=dx/L,uy=dy/L,len=Math.min(420,L+80),wd=46*st.area;
    query(P.x+ux*len/2,P.y+uy*len/2,len/2+wd,e=>{const rx=e.x-P.x,ry=e.y-P.y,t=rx*ux+ry*uy;if(t<0||t>len)return;if(Math.abs(rx*uy-ry*ux)<wd+e.r)hit(e,p.path,{kb:p.kb*.6,fx:P.x,fy:P.y});});
    S.fx.push({k:'xline',x:P.x+ux*len/2,y:P.y+uy*len/2,a:Math.atan2(uy,ux),len,w:wd*.6,life:.3,max:.3,color:w.col});
    S.strikes.push({x:P.x+ux*len,y:P.y+uy*len,t:.12,max:.12,dmg:p.dmg,R:p.aoe*st.area,col:w.col,kb:p.kb,look:'smite'});}
   else S.strikes.push({x:tg.x,y:tg.y,t:.45,max:.45,dmg:p.dmg,R:p.aoe*st.area,col:w.col,kb:p.kb,look:'meteor'});
   if(p.fis)for(let i=0;i<6;i++){const a=i*TAU/6;S.strikes.push({x:tg.x+Math.cos(a)*p.aoe*.9,y:tg.y+Math.sin(a)*p.aoe*.9,t:.7,max:.7,dmg:p.dmg*.4,R:p.aoe*.5*st.area,col:w.col,kb:80,look:'smite'});}
   SFX('heavy');return true;}
  case 'trap':{
   const mine=S.traps.filter(q=>q.id===w.id).length;if(mine>=p.max+st.proj)return true;
   const tg=nearest(P.x,P.y,300),a=tg?Math.atan2(tg.y-P.y,tg.x-P.x)+rand(-.8,.8):rand(0,TAU),d=rand(50,140);
   S.traps.push({id:w.id,x:P.x+Math.cos(a)*d,y:P.y+Math.sin(a)*d,dmg:p.dmg,aoe:p.aoe*st.area,life:p.dur,arm:.4,col:w.col,cl:p.cluster||0,ph:rand(0,TAU)});return true;}
  case 'turret':{
   const mine=S.turrets.filter(q=>q.id===w.id).length;if(mine>=p.max+Math.floor(st.proj/2))return true;
   S.turrets.push({id:w.id,x:P.x+rand(-70,70),y:P.y+rand(-70,70),life:p.dur,max:p.dur,rate:p.rate,t:0,dmg:p.dmg,aoe:p.aoe*st.area,heads:p.heads,col:w.col,fa:0,shot:p.shot});return true;}
  case 'field':{
   const ns=inReach();if(!ns.length)return false;const c=pick(ns);
   S.pools.push({x:c.x,y:c.y,r:p.r*st.area,dps:p.dps,life:p.dur,max:p.dur,tick:0,col:w.col,slow:p.slow,pull:p.pull,look:p.look,vuln:p.vuln});return true;}
  case 'tornado':{
   if(!t)return false;const n=p.n+st.proj;
   for(let i=0;i<n;i++)S.torn.push({x:P.x+rand(-20,20),y:P.y+rand(-20,20),a:rand(0,TAU),spd:p.spd,life:p.dur,max:p.dur,r:p.size*st.area,dmg:p.dmg,tick:0,pull:p.pull||0,col:w.col,ph:0});
   return true;}
 }
 return false;
}

/* ================= 궁극기 ================= */
/* v0.10.23 무기 9종별 궁극기. 쌍도끼·활·지팡이는 기존(발할라의 격노·신들의 화살비·라그나로크), 나머지 6종 새로. 모든 궁극기 피해는 '__ult' 출처(게이지 충전 없음). 수치 data/balance.json ULT_W */
const ULT_W=BALANCE.ULT_W,ULT_INFO={
 gsword:['거인의 일격','앞쪽 넓은 부채꼴을 세 번 내리베어 크게 밀어냄 · 끝나면 3초간 피해 +30%'],
 sns:['성채의 방벽','5초간 받는 피해 −70% · 1.1초마다 성스러운 충격파(둔화) · 끝나면 체력 25% 회복'],
 axe:['발할라의 격노','5초간 광폭화 · 피해 +40% · 회전 베기 · 흡혈'],
 bow:['신들의 화살비','3초간 화면 전체에 화살비'],
 xbow:['심판의 연사','4초간 가장 가까운 적(보스 우선)을 꿰뚫는 볼트를 초당 12발'],
 arb:['공성 포격','보스·정예·큰 적 순으로 예고 원 뒤 대형 폭발 6발'],
 tome:['금지된 주문서','6초간 모든 스킬 재사용 대기 ×0.45 · 피해 +20%'],
 sphere:['블랙홀','적이 가장 몰린 곳에 4초간 블랙홀 — 주변 적을 끌어당기며 피해, 끝에 폭발'],
 staff:['라그나로크','화면 전체를 두 번 불태우고 적을 얼린다 · 보스에겐 약하게']};
const ultInfo=wt=>{const u=ULT_INFO[wt||P.wtype]||ULT_INFO.axe;return{n:u[0],d:u[1]};};
function ultHit(f){const c0=CUR_SRC;CUR_SRC='__ult';try{f();}finally{CUR_SRC=c0;}}
function useUlt(){
 if(state!=='play'||P.ult<100)return;
 P.ult=0;const wt=P.wtype,U=ULT_W[wt];S.flash=.5;setBanner(ultInfo().n);SFX('ult');plog('ult',{wt});
 if(wt==='gsword'){S.ultG={n:U.n,t:0};P.iframe=Math.max(P.iframe,.6);}
 else if(wt==='sns'){P.fortT=U.dur;P.fortTick=0;recalc();}
 else if(wt==='xbow'){S.ultX={t:U.dur,g:0};}
 else if(wt==='arb'){const L=onScreen().filter(e=>!e.dead).sort((a,b)=>(b.boss?1e9:b.elite?1e6:0)+b.maxHp-((a.boss?1e9:a.elite?1e6:0)+a.maxHp));for(let i=0;i<U.n;i++){const e=L[i%Math.max(1,L.length)];const x=e?e.x:P.x+rand(-200,200),y=e?e.y:P.y+rand(-200,200);S.strikes.push({sid:'__ult',x,y,t:U.t0+i*U.step,max:U.t0+i*U.step,dmg:U.dmg,R:U.R,col:'#ff9040'});}}
 else if(wt==='tome'){P.tomeT=U.dur;recalc();}
 else if(wt==='sphere'){const L=onScreen().filter(e=>!e.dead);let best=null,bn=-1;for(let k=0;k<Math.min(24,L.length);k++){const c=L[Math.floor(Math.random()*L.length)];let n=0;for(const o of L)if((o.x-c.x)**2+(o.y-c.y)**2<180*180)n++;if(n>bn){bn=n;best=c;}}S.hole={x:best?best.x:P.x,y:best?best.y:P.y,t:U.dur,tk:0};}
 else if(P.cls==='warrior'){P.rage=5;P.rageT=0;P.iframe=Math.max(P.iframe,.6);recalc();}
 else if(P.cls==='ranger'){S.arrowRain=3;S.rainT=0;}
 else S.ragna={w:2,t:0};
}
function updateUlt(dt){
 {const W=ULT_W;
  if(S.ultG){const U=W.gsword,G=S.ultG;G.t-=dt;if(G.t<=0){G.t=U.gap;G.n--;const tg=nearest(P.x,P.y,U.R+60),a=tg?Math.atan2(tg.y-P.y,tg.x-P.x):(P.lookA??0),R=U.R*P.stats.area;P.atkT=S.t;P.atkA=a;
    ultHit(()=>query(P.x,P.y,R+40,e=>{const dx=e.x-P.x,dy=e.y-P.y,d=Math.hypot(dx,dy);if(d>R+e.r)return;let da=Math.abs(Math.atan2(dy,dx)-a);if(da>Math.PI)da=TAU-da;if(da<=U.arc/2)hit(e,U.dmg,{kb:U.kb});}));
    S.fx.push({k:'slash',x:P.x,y:P.y,a,len:R,arc:U.arc,life:.3,max:.3,color:'#ffd080'});S.shake=Math.min(14,S.shake+6);SFX('heavy');if(G.n<=0){S.ultG=null;P.gBuffT=U.buff;recalc();}}}
  if(P.gBuffT>0){P.gBuffT-=dt;if(P.gBuffT<=0)recalc();}
  if(P.fortT>0){const U=W.sns;P.fortT-=dt;P.fortTick-=dt;if(P.fortTick<=0){P.fortTick=U.gap;const R=U.R*P.stats.area;ultHit(()=>query(P.x,P.y,R+40,e=>{if((e.x-P.x)**2+(e.y-P.y)**2<(R+e.r)**2)hit(e,U.dmg,{slow:U.slow,kb:120});}));S.fx.push({k:'ring',x:P.x,y:P.y,R,life:.35,max:.35,color:'#fff0a0'});SFX('magic');}
   if(P.fortT<=0){heal(P.stats.maxHp*U.heal);recalc();}}
  if(S.ultX){const U=W.xbow,X=S.ultX;X.t-=dt;X.g-=dt;while(X.g<=0&&X.t>0){X.g+=U.gap;const L=onScreen().filter(e=>!e.dead&&(e.x-P.x)**2+(e.y-P.y)**2<U.len*U.len);let tg=L.find(e=>e.boss)||null;if(!tg){let bd=1e18;for(const e of L){const d=(e.x-P.x)**2+(e.y-P.y)**2;if(d<bd){bd=d;tg=e;}}}
    if(!tg)break;const a=Math.atan2(tg.y-P.y,tg.x-P.x)+rand(-.04,.04),cx=Math.cos(a),cy=Math.sin(a),hw=U.w/2;P.atkT=S.t;P.atkA=a;
    ultHit(()=>query(P.x+cx*U.len/2,P.y+cy*U.len/2,U.len/2+hw+40,e=>{const dx=e.x-P.x,dy=e.y-P.y,al=dx*cx+dy*cy,pe=Math.abs(-dx*cy+dy*cx);if(al>0&&al<U.len+e.r&&pe<hw+e.r)hit(e,U.dmg,{kb:40});}));
    S.beams.push({id:'__ultx'+Math.random(),x:P.x,y:P.y,a,len:U.len,w:6,life:.12,max:.12,col:'#ffe0a0'});SFX('bolt');}
   if(X.t<=0)S.ultX=null;}
  if(P.tomeT>0){P.tomeT-=dt;if(P.tomeT<=0)recalc();}
  if(S.hole){const U=W.sphere,H=S.hole;H.t-=dt;H.tk-=dt;query(H.x,H.y,U.R,e=>{if(e.boss||e.named)return;const dx=H.x-e.x,dy=H.y-e.y,d=Math.hypot(dx,dy)||1;if(d>14){e.x+=dx/d*U.pull*dt;e.y+=dy/d*U.pull*dt;}});
   if(H.tk<=0){H.tk=U.tick;ultHit(()=>query(H.x,H.y,U.tickR+40,e=>{if((e.x-H.x)**2+(e.y-H.y)**2<(U.tickR+e.r)**2)hit(e,U.dmg,{});}));S.fx.push({k:'ring',x:H.x,y:H.y,R:U.R*.6,life:.3,max:.3,color:'#6a3ab0'},{k:'ring',x:H.x,y:H.y,R:U.tickR*.5,life:.25,max:.25,color:'#1a0a2a'});}
   if(H.t<=0){ultHit(()=>explode(H.x,H.y,U.boomR,U.boom,'#a070ff',{kb:200}));S.shake=Math.min(16,S.shake+10);S.hole=null;}}}
 if(!(P.rage>0||S.arrowRain>0||S.ragna||S.ultG||P.fortT>0||S.ultX||P.tomeT>0||S.hole))S.ultBud=Math.min(ULT_CH.burst,(S.ultBud??ULT_CH.burst)+ULT_CH.perSec*dt);/* 궁극기 쓰는 동안은 충전 예산이 쌓이지 않음 */
 if(P.rage>0){P.rageT-=dt;if(P.rageT<=0){P.rageT=.2;const R=120*P.stats.area,c0=CUR_SRC;CUR_SRC='__ult';query(P.x,P.y,R+40,e=>{if((e.x-P.x)**2+(e.y-P.y)**2<(R+e.r)**2)hit(e,12,{kb:100});});CUR_SRC=c0;S.fx.push({k:'ring',x:P.x,y:P.y,R,life:.2,max:.2,color:'#ff5040'});}}
 if(S.arrowRain>0){S.arrowRain-=dt;S.rainT-=dt;const near=onScreen();while(S.rainT<=0){S.rainT+=.085;let x=P.x+rand(-VW/2,VW/2),y=P.y+rand(-VH/2,VH/2);if(near.length&&Math.random()<.6){const e=pick(near);x=e.x;y=e.y;}S.strikes.push({sid:'__ult',x,y,t:.18,max:.18,dmg:24,R:38,look:'arrowrain',col:'#c8ff9a'});}}
 if(S.ragna){S.ragna.t-=dt;if(S.ragna.t<=0){S.ragna.t=.6;S.ragna.w--;S.flash=.55;S.shake=14;{const c0=CUR_SRC;CUR_SRC='__ult';for(const e of onScreen())hit(e,e.boss?28:62,{freeze:1.2,kb:160});CUR_SRC=c0;}for(let i=0;i<14;i++)S.fx.push({k:'boom',x:P.x+rand(-VW/2,VW/2),y:P.y+rand(-VH/2,VH/2),R:rand(60,120),life:.5,max:.5,color:'#ff6a2a'});if(S.ragna.w<=0)S.ragna=null;}}
}

