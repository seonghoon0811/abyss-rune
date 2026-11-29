/* ================= 상태 ================= */
let state='menu',S=null,P=null,selCls='warrior',selWT='gsword',tab='gear',sel=null,synSel=[];
const keys=new Set(),joy={on:false,id:null,ox:0,oy:0,dx:0,dy:0};
const LVMAX=BALANCE.LVMAX;
/* v0.9.30 레벨업 간격: 10레벨부터 요구 경험치를 단계적으로 늘려 2분 이후 간격 30초 전후로 */
const XPK=BALANCE.XPK;
/* v0.9.47 초반(1~9)은 15% 덜, 20레벨부터 추가 요구량(융합 진입 시점을 고려해 후반을 늘림) */
/* v0.9.92 초반 레벨업 가속: 1~9레벨 요구량 ×0.85→×0.65, 10~19레벨은 ×0.75에서 ×1로 서서히, 20레벨부터 그대로 */
const XP_EARLY=l=>l<10?1:l<20?.75+.025*(l-10):1;
const xpNeed=l=>{const A=6+l*5+l*l*.6;return Math.floor(l<10?A*.65:XP_EARLY(l)*(A*(1+Math.min(XPK.growMax,(l-9)*XPK.grow))+Math.pow(l-9,2.15)*XPK.tail+(l>XPK.late?Math.pow(l-XPK.late,XPK.lateP)*XPK.lateK:0)));};
/* 보너스 경험치: 현재 레벨 필요량의 비율 — 스테이지 클리어 25%, 네임드 35%, 중간 보스·수호자 60%, 최종 보스(막 클리어) 100% */
const XP_BONUS={stage:.25,named:.35,boss:.6,final:1};
function bonusXp(k){if(!P||P.lvl>=LVMAX)return;const v=P.need*XP_BONUS[k]/P.stats.xp;gainXp(v);S.fx.push({k:'ring',x:P.x,y:P.y,R:60,life:.6,max:.6,color:'#ffd24a'});}
const actInfo=()=>ACTS[(S.act-1)%ACT_N];

function newRun(cls,wt){try{PERF.hinted=false;PERF.slowT=0;}catch(e){}
 wt=wt&&WTYPES[wt]&&WTYPES[wt].cls===cls?wt:CLS_WT[cls][0];
 S={seed:ri(1,1e6),t:0,actT:0,act:1,stage:1,stT:0,gather:null,epools:[],ewaves:[],ebeams:[],kills:0,souls:0,bossSpawned:false,boss:null,portal:null,won:false,enemies:[],proj:[],eproj:[],pick:[],fx:[],nums:[],strikes:[],estrikes:[],pools:[],torn:[],traps:[],turrets:[],beams:[],spawnAcc:0,eliteT:22,events:[],shake:0,hurt:0,flash:0,pendingLv:0,rerolls:1+meta.up.reroll,banner:null,choices:[],revived:false,arrowRain:0,rainT:0,ragna:null,amb:[],lpx:0,lpy:0,ox0:0,oy0:0,newItems:0,itemId:0};
 P={cls,x:0,y:0,r:14,hp:1,lvl:1,xp:0,need:xpNeed(1),weapons:{},passives:{},gear:{},bag:[],stats:null,iframe:0,dashT:0,dashCd:0,dx:0,dy:1,ddx:0,ddy:1,slowT:0,face:1,moving:false,hasteT:0,dashK:'',dashHit:null,potions:2+meta.up.potion,potMax:5+meta.up.potion,wt:{},ws:{},sum:{},ult:0,rage:0,rageT:0,buffs:{},wtype:wt,bt:.3,bc:0,el:0,atkT:-9,atkA:0,leap:null,hop:0};
 for(const k in SLOTS)P.gear[k]=null;
 P.weapons[WTYPES[wt].start]=1;
 {const it=genItem(0,'weapon',1,wt);P.gear.weapon=it;}
 resetWorld();setArena();recalc();P.hp=P.stats.maxHp;setBanner(actInfo().name);sel=null;synSel=[];prewarm();plogStart();
}
const WEAP_IL=BALANCE.WEAP_IL;/* 무기 아이템 레벨 1당 모든 피해 +2.5%, 최대 +50% */
function recalc(){
 const c=CLASSES[P.cls],u=meta.up,old=P.stats?P.stats.maxHp:null;
 const s={maxHp:c.hp+u.hp*12,speed:c.speed*(1+u.speed*.03),armor:c.armor+u.armor,dmg:1+u.dmg*.06,cd:1-u.cd*.025,area:1+u.area*.04,magnet:130*(1+u.magnet*.12),crit:.05+u.crit*.015,critMul:2,lifesteal:0,regen:u.regen*.2,proj:0,xp:1+u.xp*.08,ultg:1+u.ult*.1,taken:1,boom:0,tag:{},chain:null};
 c.mod(s);s.taken*=(BALANCE.CLS_K[P.cls]||{}).taken||1;/* v0.10.9 직업 특색: 광전사 받는 피해 추가 −10% */
 const WT=WTYPES[curWT()];if(WT)WT.ap(s);
 for(const id of ['sh_aura','sh_aura_x'])if(P.weapons[id])s.taken*=1-wp(id).guard;
 /* v0.10.46 같은 종류 % 보너스는 더하기: 패시브·장비가 공격력·범위·이동·경험치·궁극기·획득 반경을 곱하던 것을 (1 + 보너스 합)으로. 목록은 balance.json STAT_ADD(빈 목록이면 이전 곱하기) */
 const ADDK=BALANCE.STAT_ADD||[],acc={},sp=new Proxy(s,{set(o,k,v){if(ADDK.includes(k)&&o[k]){acc[k]=(acc[k]||0)+v/o[k]-1;return true;}o[k]=v;return true;}});
 for(const id in P.passives)PASSIVES[id].ap(sp,P.passives[id]);
 const GC=BALANCE.GEAR_CAP||{},gsum={};s.gearCap={};/* v0.10.48 장비(특수 옵션 제외)에서 오는 치명타 확률·피해 합계는 막에 따라 오르는 상한까지만 */
 for(const k in P.gear){const it=P.gear[k];if(it)for(const a of it.affixes){if(GC[a.id]&&!a.uniq){gsum[a.id]=(gsum[a.id]||0)+a.v;continue;}AFFIX[a.id].ap(sp,a.v);}}
 for(const k in gsum){const c=GC[k],cap=Math.min(c.max,c.base+c.perAct*(((typeof S!=='undefined'&&S&&S.act)||1)-1));s.gearCap[k]={v:gsum[k],cap};AFFIX[k].ap(sp,Math.min(gsum[k],cap));}
 for(const k in acc)s[k]*=Math.max(.1,1+acc[k]);
 const b=P.buffs;if(b.war>0)s.dmg*=1.5;if(b.swift>0){s.speed*=1.3;s.cd*=.8;}if(b.guard>0)s.taken*=.5;if(b.wis>0)s.xp*=1.6;
 if(P.cryT>0)s.dmg*=1+P.cryAmt;
 if(P.rage>0){s.dmg*=1.4;s.speed*=1.15;s.lifesteal+=.003;}
 {const wi=P.gear&&P.gear.weapon;s.wil=wi?Math.min(WEAP_IL.cap,wi.il*WEAP_IL.k):0;s.dmg*=1+s.wil;}/* v0.9.94 무기 아이템 레벨이 모든 피해에도 반영 */
 s.spawnK=1;s.healK=1;for(const a of (P.altar||[])){const k=a&&a.k||a;const m=k==='pilgrim'?{dmg:BALANCE.NPC.pilgrimDmg}:BALANCE.ALTAR.opts[k].m||{};if(m.dmg)s.dmg*=m.dmg;if(m.maxHp)s.maxHp*=m.maxHp;if(m.taken)s.taken*=m.taken;if(m.speed)s.speed*=m.speed;if(m.xp)s.xp*=m.xp;if(m.cd)s.cd*=m.cd;if(m.crit)s.crit+=m.crit;if(m.critMul)s.critMul+=m.critMul;if(m.spawn)s.spawnK*=m.spawn;if(m.healK)s.healK*=m.healK;}/* v0.10.24 선택형 제단 효과(이번 막) */
 s.cd=Math.max(.55,s.cd);s.area=Math.min(1.4,s.area);if(P.tomeT>0){s.cd*=BALANCE.ULT_W.tome.cd;s.dmg*=BALANCE.ULT_W.tome.dmg;}if(P.fortT>0)s.taken*=BALANCE.ULT_W.sns.taken;if(P.gBuffT>0)s.dmg*=BALANCE.ULT_W.gsword.buffK;/* v0.10.23 무기별 궁극기 효과 *//* v0.9.35에서 1.6→1.4 · v0.9.29 합산 상한: 재사용 대기 최대 45% 감소, 범위 최대 1.6배 */s.crit=Math.min(.8,s.crit);s.maxHp=Math.round(s.maxHp);
 P.stats=s;if(old!==null&&s.maxHp>old)P.hp+=s.maxHp-old;P.hp=Math.min(P.hp,s.maxHp);
 const sm=P.cls==='mage'?Math.round(s.maxHp*SHIELD.k):0;if(P.shMax===undefined)P.sh=sm;else if(sm>P.shMax&&P.shBrk==null)P.sh=(P.sh||0)+sm-P.shMax;P.shMax=sm;P.sh=Math.min(P.sh||0,sm);
}
/* 마법사 '마력 보호막'(v0.10.44): 최대치는 체력의 50%, 피해를 1:1로 흡수(방어력 미적용). 덜 깨졌으면 4.5초간 안 맞을 때 초당 15%씩 참, 다 깨지면 10초 뒤 한 번에 재생성 */
const SHIELD=BALANCE.SHIELD;

/* ================= 월드: 청크·장애물·오브젝트 ================= */
const CH=512,OC=128,chunks=new Map(),ogrid=new Map(),canList=[];
const ck=(x,y)=>(x+50000)*100000+(y+50000);
function resetWorld(){chunks.clear();ogrid.clear();canList.length=0;S.ox0=P.x;S.oy0=P.y;S.amb=[];S.lpx=P.x;S.lpy=P.y;}
function insertOb(o){const b=o.t==='wall'?[o.x,o.y,o.x+o.w,o.y+o.h]:[o.x-o.r,o.y-o.r,o.x+o.r,o.y+o.r];
 for(let gx=Math.floor(b[0]/OC);gx<=Math.floor(b[2]/OC);gx++)for(let gy=Math.floor(b[1]/OC);gy<=Math.floor(b[3]/OC);gy++){const k=ck(gx,gy);let a=ogrid.get(k);if(!a)ogrid.set(k,a=[]);a.push(o);}}
function getChunk(cx,cy){const k=ck(cx,cy);let c=chunks.get(k);if(!c){c=genChunk(cx,cy);chunks.set(k,c);}return c;}
function visChunks(m){const a=[];for(let cx=Math.floor((P.x-VW/2-m)/CH);cx<=Math.floor((P.x+VW/2+m)/CH);cx++)for(let cy=Math.floor((P.y-VH/2-m)/CH);cy<=Math.floor((P.y+VH/2+m)/CH);cy++)a.push(getChunk(cx,cy));return a;}
function nearChunks(){const a=[];for(let cx=Math.floor((P.x-80)/CH);cx<=Math.floor((P.x+80)/CH);cx++)for(let cy=Math.floor((P.y-80)/CH);cy<=Math.floor((P.y+80)/CH);cy++)a.push(getChunk(cx,cy));return a;}
const TERR=BALANCE.TERR;/* v0.9.50 제단 14%→34% (경계 안에만 생성) */
function genChunk(cx,cy){
 const r=rng32(hash3(cx,cy,S.seed+S.act*7919)),X0=cx*CH,Y0=cy*CH;
 const c={cx,cy,obs:[],objs:[],haz:[],cv:null,seed:hash3(cx,cy,S.seed*3+S.act)};
 const safe=(x,y,rad)=>(x-S.ox0)**2+(y-S.oy0)**2>(rad+250)**2;
 const G2=TERR.gap,free=(x,y,rad)=>safe(x,y,rad)&&!c.obs.some(o=>o.t==='wall'?(x>o.x-rad-G2&&x<o.x+o.w+rad+G2&&y>o.y-rad-G2&&y<o.y+o.h+rad+G2):(x-o.x)**2+(y-o.y)**2<(rad+o.r+G2)**2)&&!c.objs.some(o=>(x-o.x)**2+(y-o.y)**2<(rad+o.r+10)**2);
 const rectSafe=s=>{const qx=clamp(S.ox0,s.x,s.x+s.w),qy=clamp(S.oy0,s.y,s.y+s.h);return(qx-S.ox0)**2+(qy-S.oy0)**2>280*280;};
 const at=(m)=>[X0+m+r()*(CH-2*m),Y0+m+r()*(CH-2*m)];
 /* v0.9.34 지형: 벽은 청크당 최대 1개·일자형만(ㄱ·ㄴ자 제거), 바위·나무·울타리 수 감소, 장애물 사이 최소 통로 TERR.gap */
 const nw=r()<TERR.wall?1:0;
 for(let i=0;i<nw;i++){const hor=r()<.5,len=TERR.wlen[0]+r()*(TERR.wlen[1]-TERR.wlen[0]),th=26+r()*8,[x,y]=at(60);
  const segs=[hor?{t:'wall',x,y,w:len,h:th}:{t:'wall',x,y,w:th,h:len}];
  for(const s of segs)if(rectSafe(s))c.obs.push(s);}
 const nr=TERR.rock[0]+Math.floor(r()*(TERR.rock[1]-TERR.rock[0]+1));
 for(let i=0;i<nr;i++)for(let k=0;k<5;k++){const rad=16+r()*26,[x,y]=at(rad);if(free(x,y,rad)){const pts=Array.from({length:8},(_,j)=>.78+r()*.3);c.obs.push({t:'rock',x,y,r:rad,v:r(),pts});break;}}
 const nt=TERR.tree[0]+Math.floor(r()*(TERR.tree[1]-TERR.tree[0]+1));
 for(let i=0;i<nt;i++)for(let k=0;k<5;k++){const rad=12+r()*7,[x,y]=at(30);if(free(x,y,rad)){c.obs.push({t:'tall',x,y,r:rad,v:r()});break;}}
 if(r()<TERR.fence){const [x,y]=at(60),n=2+Math.floor(r()*2),hor=r()<.5;for(let k=0;k<n;k++){const px=x+(hor?k*80:0),py=y+(hor?0:k*80);if(px<X0+CH-12&&py<Y0+CH-12&&free(px,py,11))c.obs.push({t:'post',x:px,y:py,r:11,v:r()});}}
 if(r()<.4){for(let k=0;k<4;k++){const [x,y]=at(20);if(free(x,y,10)){c.obs.push({t:'brazier',x,y,r:10,v:r()});break;}}}
 if(r()<.34){const rad=55+r()*60,[x,y]=at(rad+4);if(safe(x,y,rad))c.haz.push({x,y,r:rad,ph:r()*6});}
 const nu=1+Math.floor(r()*4);
 for(let i=0;i<nu;i++)for(let k=0;k<5;k++){const [x,y]=at(20);if(free(x,y,12)){c.objs.push({t:'urn',x,y,r:11,v:r()});break;}}
 if(r()<TERR.shrine)for(let k=0;k<6;k++){const [x,y]=at(40);if(free(x,y,20)){c.objs.push({t:'shrine',x,y,r:18,kind:SH_KEYS[Math.floor(r()*SH_KEYS.length)]});break;}}
 if(r()<.08)for(let k=0;k<6;k++){const [x,y]=at(30);if(free(x,y,15)){c.objs.push({t:'chest',x,y,r:14});break;}}
 /* 장식 소품(충돌 없음): 뼈 더미·해골 말뚝·부서진 기둥·철창·촛불·가시덤불·찢어진 깃발·석관 */
 c.deco=[];const DSET={grave:[13,13,14,17,18,20,19,16],desert:[13,13,15,15,14,19,18],ice:[13,18,15,16,14,13],abyss:[13,14,16,17,15,19,14]}[S&&actInfo().th]||[13];
 const nd=3+Math.floor(r()*5);for(let i=0;i<nd;i++){const k=DSET[Math.floor(r()*DSET.length)],[x,y]=at(30);if(free(x,y,8))c.deco.push({t:'deco',k,x,y,r:8,v:r()});}
 for(const o of c.obs)insertOb(o);
 /* v0.9.49 경계 밖에는 지형·사물을 만들지 않음 */
 if(S.arena){const A=S.arena,inA=(x,y,m)=>(x-A.x)**2+(y-A.y)**2<(A.R-m)**2;c.obs=c.obs.filter(o=>o.t==='wall'?inA(o.x,o.y,40)&&inA(o.x+o.w,o.y+o.h,40):inA(o.x,o.y,o.r+20));c.objs=c.objs.filter(o=>inA(o.x,o.y,40));c.haz=c.haz.filter(h=>inA(h.x,h.y,h.r));c.deco=(c.deco||[]).filter(o=>inA(o.x,o.y,20));}
 return c;
}
function resolve(o,r){arenaClamp(o,r);
 let hitAny=false;
 for(let gx=Math.floor((o.x-r)/OC);gx<=Math.floor((o.x+r)/OC);gx++)for(let gy=Math.floor((o.y-r)/OC);gy<=Math.floor((o.y+r)/OC);gy++){
  const arr=ogrid.get(ck(gx,gy));if(!arr)continue;
  for(const ob of arr){
   if(ob.t==='wall'){const qx=clamp(o.x,ob.x,ob.x+ob.w),qy=clamp(o.y,ob.y,ob.y+ob.h),dx=o.x-qx,dy=o.y-qy,d2=dx*dx+dy*dy;
    if(d2<r*r){if(d2<1e-6){const l=o.x-ob.x,rr=ob.x+ob.w-o.x,t=o.y-ob.y,b=ob.y+ob.h-o.y,m=Math.min(l,rr,t,b);if(m===l)o.x=ob.x-r;else if(m===rr)o.x=ob.x+ob.w+r;else if(m===t)o.y=ob.y-r;else o.y=ob.y+ob.h+r;}
     else{const d=Math.sqrt(d2);o.x=qx+dx/d*r;o.y=qy+dy/d*r;}hitAny=true;}}
   else{const dx=o.x-ob.x,dy=o.y-ob.y,rr=r+ob.r,d2=dx*dx+dy*dy;if(d2<rr*rr){const d=Math.sqrt(d2)||1;o.x=ob.x+dx/d*rr;o.y=ob.y+dy/d*rr;hitAny=true;}}
  }}
 return hitAny;
}
function blockedPt(x,y){const arr=ogrid.get(ck(Math.floor(x/OC),Math.floor(y/OC)));if(!arr)return false;
 for(const ob of arr){if(ob.t==='wall'){if(x>ob.x&&x<ob.x+ob.w&&y>ob.y&&y<ob.y+ob.h)return true;}else if((x-ob.x)**2+(y-ob.y)**2<ob.r*ob.r)return true;}return false;}

/* ================= 공간 분할(적) ================= */
const CELL=64,grid=new Map();
const gk=(x,y)=>(x+20000)*40000+(y+20000);
function buildGrid(){grid.clear();for(const e of S.enemies){if(e.dead)continue;const k=gk(Math.floor(e.x/CELL),Math.floor(e.y/CELL));let b=grid.get(k);if(!b)grid.set(k,b=[]);b.push(e);}}
function query(x,y,r,cb){const x0=Math.floor((x-r)/CELL),x1=Math.floor((x+r)/CELL),y0=Math.floor((y-r)/CELL),y1=Math.floor((y+r)/CELL);
 for(let gx=x0;gx<=x1;gx++)for(let gy=y0;gy<=y1;gy++){const b=grid.get(gk(gx,gy));if(b)for(const e of b)if(!e.dead)cb(e);}}
/* v0.9.34 흐름장: 플레이어 주변 61×61칸(48px) BFS. 장애물 때문에 돌아가야 하는 적만 이 방향을 따름 */
const FF={c:48,h:30,n:61,dist:new Int16Array(61*61),ox:0,oy:0,t:0};
function flowBuild(){const {c,h,n}=FF,D=FF.dist;FF.ox=Math.floor(P.x/c)-h;FF.oy=Math.floor(P.y/c)-h;D.fill(-1);const A=S.arena,blk=new Uint8Array(n*n);
 for(let j=0;j<n;j++)for(let i=0;i<n;i++){const x=(FF.ox+i+.5)*c,y=(FF.oy+j+.5)*c;if((A&&(x-A.x)**2+(y-A.y)**2>A.R*A.R)||blockedPt(x,y)||blockedPt(x-16,y)||blockedPt(x+16,y)||blockedPt(x,y-16)||blockedPt(x,y+16))blk[j*n+i]=1;}
 const q=new Int32Array(n*n);let qh=0,qt=0;const s0=h*n+h;D[s0]=0;q[qt++]=s0;
 while(qh<qt){const k=q[qh++],i=k%n,j=(k/n)|0,dv=D[k]+1;for(let dj=-1;dj<=1;dj++)for(let di=-1;di<=1;di++){if(!di&&!dj)continue;const a=i+di,b=j+dj;if(a<0||b<0||a>=n||b>=n)continue;const m=b*n+a;if(D[m]>=0||blk[m])continue;if(di&&dj&&(blk[j*n+a]||blk[b*n+i]))continue;D[m]=dv;q[qt++]=m;}}}
function flowDir(x,y){const {c,n}=FF,D=FF.dist,i=Math.floor(x/c)-FF.ox,j=Math.floor(y/c)-FF.oy;if(i<1||j<1||i>=n-1||j>=n-1)return null;const k=j*n+i,dk=D[k];if(dk<3)return null;
 const ex=Math.hypot(i-FF.h,j-FF.h);if(dk<=ex*1.08+1)return null;let best=dk,bi=0,bj=0;for(let dj=-1;dj<=1;dj++)for(let di=-1;di<=1;di++){const v=D[(j+dj)*n+i+di];if(v>=0&&v<best){best=v;bi=di;bj=dj;}}
 if(!bi&&!bj)return null;const l=Math.hypot(bi,bj);return [bi/l,bj/l];}
function nearest(x,y,range){let best=null,bd=range*range;for(const e of S.enemies){if(e.dead)continue;const d=(e.x-x)**2+(e.y-y)**2;if(d<bd){bd=d;best=e;}}return best;}
const onScreen=()=>S.enemies.filter(e=>!e.dead&&Math.abs(e.x-P.x)<VW/2&&Math.abs(e.y-P.y)<VH/2);
const inReach=(R=SKR)=>S.enemies.filter(e=>!e.dead&&(e.x-P.x)**2+(e.y-P.y)**2<R*R);

