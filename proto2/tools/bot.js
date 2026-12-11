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
function botInput(G){const P=G.P,MAP=H.MAP,z=MAP.zones[G.zi],inp={mx:0,my:0,aimX:P.x+1,aimY:P.y,atk:false,ult:false,smash:false,cleave:false,whirl:false,rush:false,dash:false,potion:false};
 if(mode==='stand'){let n=null,nd=1e12;for(const e of G.enemies){const d=H.dist2(e.x,e.y,P.x,P.y);if(d<nd){nd=d;n=e;}}if(n){inp.aimX=n.x;inp.aimY=n.y;}if(z.cleared){const nz=MAP.zones[G.zi+1];if(nz){inp.mx=1;inp.my=0;}}return inp;}
 if(mode==='idle'){const t=G.t;inp.mx=Math.cos(t*.8);inp.my=Math.sin(t*.8);let n=null,nd=1e12;for(const e of G.enemies){const d=H.dist2(e.x,e.y,P.x,P.y);if(d<nd){nd=d;n=e;}}if(n){inp.aimX=n.x;inp.aimY=n.y;}return inp;}
 // 위험: 곧 터질 예고 안에 있으면 바깥으로
 let fx=0,fy=0,danger=false,soon=false;
 for(const h of G.hazards){if(!h.hits(P.x,P.y,P.r+14))continue;danger=true;if(h.tele<.3)soon=true;
  if(h.shape==='line'){const nx=-Math.sin(h.ang),ny=Math.cos(h.ang),s=(P.x-h.x)*nx+(P.y-h.y)*ny>=0?1:-1;fx+=nx*s*2;fy+=ny*s*2;}
  else{const dx=P.x-h.x,dy=P.y-h.y,l=Math.hypot(dx,dy)||1;fx+=dx/l*2;fy+=dy/l*2;}}
 let tgt=null,td=1e12,near=0;for(const e of G.enemies){const d=H.dist2(e.x,e.y,P.x,P.y);if(d<150*150)near++;const w=e.maxHp>1000?d*.5:d;if(w<td){td=w;tgt=e;}}
 if(tgt){inp.aimX=tgt.x;inp.aimY=tgt.y;}
 if(danger){inp.mx=fx;inp.my=fy;if(soon&&P.dashCd<=0&&G.t-(G._bd||0)>.3){inp.dash=true;G._bd=G.t;}}
 else if(z.cleared){const nz=MAP.zones[G.zi+1];if(nz){inp.mx=nz.x0+300-P.x;inp.my=(MAP.H/2-P.y)*.5;inp.aimX=P.x+100;inp.aimY=P.y;}}
 else if(tgt){const d=Math.sqrt(H.dist2(tgt.x,tgt.y,P.x,P.y)),want=tgt.maxHp>1000?tgt.r+90:70;
  if(near>=7){inp.mx=P.x-tgt.x;inp.my=P.y-tgt.y;} else if(d>want){inp.mx=tgt.x-P.x;inp.my=tgt.y-P.y;} else {inp.mx=-(tgt.y-P.y);inp.my=tgt.x-P.x;}
  inp.atk=d<tgt.r+120;inp.cleave=d<170;inp.whirl=near>=5;inp.rush=d>220&&d<330&&tgt.maxHp<1000;inp.ult=d<300&&(near>=6||tgt.maxHp>1000);inp.smash=d<280&&(near>=5||tgt.maxHp>1000);}
 else {inp.mx=z.x0+z.w/2-P.x;inp.my=MAP.H/2-P.y;}
 if(P.hp<P.maxHp*.4&&P.flask>=1&&G.t-(G._bp||0)>.2){inp.potion=true;G._bp=G.t;}
 return inp;}
const runs=+runsArg,maxT=+minArg*60;
for(let r=0;r<runs;r++){
 H.newGame();if(process.argv[7]==='auto2')H.G.autoMode=2;const G0=H.G;let G=G0,firstDeath=null,bossFights=[],bossStart=null,nan=0,err=null,lvAtBoss=null;
 try{for(let f=0;f<maxT/DT;f++){G=H.G;if(G.state==='dead'){if(firstDeath===null)firstDeath=G.stats.time;if(bossStart!==null){bossFights.push({t:Math.round(G.stats.time-bossStart),win:false});bossStart=null;}H.respawn();continue;}
   if(G.state==='clear')break;H.bot=botInput(G);H.update(DT);
   if(G.boss&&G.boss.isBoss&&bossStart===null){bossStart=G.stats.time;if(lvAtBoss===null)lvAtBoss=G.P.lv;}
   if(G.clearT>0&&bossStart!==null){bossFights.push({t:Math.round(G.stats.time-bossStart),win:true});bossStart=null;}
   if(!isFinite(G.P.x)||!isFinite(G.P.hp)||G.enemies.some(e=>!isFinite(e.x)||!isFinite(e.hp)))nan++;}}
 catch(e){err=e.stack.split('\n').slice(0,3).join(' | ');}
 const S=G.stats;out.push({run:r+1,mode,result:G.state==='clear'?'클리어':'시간 초과·진행 중',time:Math.round(S.time),zoneReached:G.zi+1,zoneTimes:S.zoneTimes,deaths:S.deaths,deathsBy:S.deathsBy.join(','),firstDeath:firstDeath===null?'-':Math.round(firstDeath),lv:G.P.lv,lvAtBoss,bossTries:S.bossTries,bossFights:bossFights.map(b=>b.t+'s'+(b.win?'✓':'✗')).join(' '),dodged:S.dodged+'/'+S.patterns,kills:S.kills,casts:JSON.stringify(S.casts),dmgTaken:Math.round(S.dmgTaken),groggy:S.groggy,flask:S.flaskUsed+'/'+S.orbs,autoPct:S.dealt?Math.round(S.autoDealt/S.dealt*100):0,named:S.zoneTimes[3]===undefined?'-':S.zoneTimes[3]+'s',nan,err});
}
for(const o of out)console.log(JSON.stringify(o));
if(out.some(o=>o.err||o.nan))process.exit(1);
