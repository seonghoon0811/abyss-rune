// 쿼터뷰 시험판 봇(브라우저 없이, 3D 그리기는 건너뜀): node proto2/tools/bot.js proto2/dist/index.html [idle|dodge] [판수] [최대 분] [시드]
// dodge = 예고를 피하고 좌클릭·스킬을 쓰는 보통 플레이어 / idle = 원을 그리며 걷기만 / stand = 제자리, 손 공격 없이 자동 칸만("제자리 자동 칸만으론 못 버팀" 확인)
// 마지막 인자로 auto2 를 붙이면 자동 2칸으로 시작(기본 4칸)
const fs=require('fs');const [,,file='proto2/dist/index.html',mode='dodge',runsArg='3',minArg='20',seedArg='7']=process.argv;
let a=+seedArg;Math.random=()=>{a=(a+0x6D2B79F5)>>>0;let t=a;t=Math.imul(t^t>>>15,t|1);t^=t+Math.imul(t^t>>>7,t|61);return((t^t>>>14)>>>0)/4294967296;};
const html=fs.readFileSync(file,'utf8');const js=html.split('<script>').slice(1).map(x=>x.split('</script>')[0]).join(';\n');
const noop=()=>{};const ctxP=new Proxy({},{get:(t,k)=>k==='measureText'?()=>({width:50}):noop,set:()=>true});
const el=()=>({style:{},classList:{add:noop,remove:noop,toggle:noop},addEventListener:noop,innerHTML:'',textContent:'',getContext:()=>ctxP,dataset:{}});
const els={};global.document={getElementById:id=>els[id]||(els[id]=el()),addEventListener:noop,hidden:false};
global.window=global;global.innerWidth=1600;global.innerHeight=900;global.devicePixelRatio=1;global.addEventListener=noop;global.localStorage={getItem:()=>null,setItem:noop};global.requestAnimationFrame=noop;
eval(js);const H=window.__p1;
const DT=1/60,out=[];
/* 봇: 길 점을 차례로 따라 앞으로 가고(되돌아가지 않음), 600 안에 적이 있으면 싸운다. 이동은 게임과 같은 pathDir(벽을 따라 돌아감) */
function nextNode(G,P){const N=H.MAP.nodes;let i=G._ni||1;while(i<N.length-1&&H.dist2(N[i].x,N[i].y,P.x,P.y)<(Math.max(110,N[i].r*.6))**2)i++;G._ni=i;return N[i];}
function go(inp,P,tx,ty){const w=H.pathDir(P.x,P.y,tx,ty,P.r);inp.mx=w.x-P.x;inp.my=w.y-P.y;}
function botInput(G){const P=G.P,inp={mx:0,my:0,aimX:P.x+1,aimY:P.y,atk:false,ult:false,smash:false,cleave:false,whirl:false,rush:false,dash:false,potion:false,dashAim:true};
 const nd=nextNode(G,P);
 let tgt=null,td=1e12,near=0;for(const e of G.enemies){if(e.state==='return')continue;const d=H.dist2(e.x,e.y,P.x,P.y);if(d<170*170)near++;if(d>600*600)continue;if(e.awake===false)continue;if(!H.lineClear(P.x,P.y,e.x,e.y,4)&&d>200*200)continue;const w=e.maxHp>1000?d*.5:d;if(w<td){td=w;tgt=e;}}
 if(mode==='stand'){/* 손 공격 없이 길만 따라감 = 자동 칸만으로 버티나 */ if(tgt){inp.aimX=tgt.x;inp.aimY=tgt.y;}go(inp,P,nd.x,nd.y);return inp;}
 if(mode==='idle'){const t=G.t;inp.mx=Math.cos(t*.8);inp.my=Math.sin(t*.8);return inp;}
 // 위험: 곧 터질 예고 안에 있으면 바깥으로
 let fx=0,fy=0,danger=false,soon=false;
 for(const h of G.hazards){if(!h.hits(P.x,P.y,P.r+14))continue;danger=true;if(h.tele<.3)soon=true;
  if(h.shape==='line'){const nx=-Math.sin(h.ang),ny=Math.cos(h.ang),s=(P.x-h.x)*nx+(P.y-h.y)*ny>=0?1:-1;fx+=nx*s*2;fy+=ny*s*2;}
  else{const dx=P.x-h.x,dy=P.y-h.y,l=Math.hypot(dx,dy)||1;fx+=dx/l*2;fy+=dy/l*2;}}
 if(tgt){inp.aimX=tgt.x;inp.aimY=tgt.y;}
 if(danger){inp.mx=fx;inp.my=fy;if(soon&&P.dashCd<=0&&G.t-(G._bd||0)>.3){inp.dash=true;G._bd=G.t;inp.dashAim=false;}}
 else if(tgt){const d=Math.sqrt(H.dist2(tgt.x,tgt.y,P.x,P.y)),boss=tgt.maxHp>1000,want=boss?tgt.r+90:tgt.r+70;
  if(near>=9&&P.hp<P.maxHp*.5){inp.mx=P.x-tgt.x;inp.my=P.y-tgt.y;} else if(d>want)go(inp,P,tgt.x,tgt.y); else if(boss){inp.mx=-(tgt.y-P.y);inp.my=tgt.x-P.x;}
  inp.atk=d<tgt.r+120;inp.cleave=d<tgt.r+170&&P.rb>=25&&(near>=2||boss);inp.whirl=(near>=5&&P.rb>15)||(P.skills.whirl.active&&near>=3);inp.rush=d>200&&d<360&&!boss;inp.ult=d<300&&(near>=6||boss);inp.smash=d<300&&(near>=4||boss);}
 else go(inp,P,nd.x,nd.y);
 if(P.hp<P.maxHp*.4&&P.flask>=1&&G.t-(G._bp||0)>.2){inp.potion=true;G._bp=G.t;}
 return inp;}
const runs=+runsArg,maxT=+minArg*60;
for(let r=0;r<runs;r++){
 H.newGame();H.G._ni=1;if(process.argv[7]==='auto2')H.G.autoMode=2;const G0=H.G;const mobs0=G0.enemies.length;let G=G0,firstDeath=null,bossFights=[],bossStart=null,nan=0,err=null,lvAtBoss=null;
 try{for(let f=0;f<maxT/DT;f++){G=H.G;if(G.state==='dead'){if(firstDeath===null)firstDeath=G.stats.time;if(bossStart!==null){bossFights.push({t:Math.round(G.stats.time-bossStart),win:false});bossStart=null;}H.respawn();const N=H.MAP.nodes;let bi=1,bd=1e18;N.forEach((n,i)=>{const d=H.dist2(n.x,n.y,G.P.x,G.P.y);if(d<bd){bd=d;bi=Math.max(1,i);}});G._ni=bi;continue;}
   if(G.state==='clear')break;H.bot=botInput(G);H.update(DT);
   if(G.boss&&G.boss.isBoss&&bossStart===null){bossStart=G.stats.time;if(lvAtBoss===null)lvAtBoss=G.P.lv;}
   if(G.clearT>0&&bossStart!==null){bossFights.push({t:Math.round(G.stats.time-bossStart),win:true});bossStart=null;}
   if(!isFinite(G.P.x)||!isFinite(G.P.hp)||G.enemies.some(e=>!isFinite(e.x)||!isFinite(e.hp)))nan++;}}
 catch(e){err=e.stack.split('\n').slice(0,3).join(' | ');}
 const S=G.stats;S.walkMax=Math.max(S.walkMax,G.walkT||0);out.push({walkMax:+S.walkMax.toFixed(1),walkAvg:S.walkN?+(S.walkSum/S.walkN).toFixed(1):0,mobs:mobs0,runeGain:Math.round(S.runeGain),noRune:S.noRune,whirlT:Math.round(S.whirlT),run:r+1,mode,result:G.state==='clear'?'클리어':'시간 초과·진행 중',time:Math.round(S.time),zoneReached:G.zi+1,zoneTimes:S.zoneTimes,deaths:S.deaths,deathsBy:S.deathsBy.join(','),firstDeath:firstDeath===null?'-':Math.round(firstDeath),lv:G.P.lv,lvAtBoss,bossTries:S.bossTries,bossFights:bossFights.map(b=>b.t+'s'+(b.win?'✓':'✗')).join(' '),dodged:S.dodged+'/'+S.patterns,kills:S.kills,casts:JSON.stringify(S.casts),dmgTaken:Math.round(S.dmgTaken),groggy:S.groggy,flask:S.flaskUsed+'/'+S.orbs,autoPct:S.dealt?Math.round(S.autoDealt/S.dealt*100):0,named:S.zoneTimes[3]===undefined?'-':S.zoneTimes[3]+'s',nan,err});
}
for(const o of out)console.log(JSON.stringify(o));
if(out.some(o=>o.err||o.nan))process.exit(1);
