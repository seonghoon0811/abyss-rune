// 자동 검사(브라우저 없이): 합친 게임 스크립트를 가짜 화면 위에서 실행해 9개 무기 계열로 각 40초씩 진행하고, 오류·NaN이 없는지 본다
const fs=require('fs');const file=process.argv[2]||'dist/index.html';
let a=7;Math.random=()=>{a=(a+0x6D2B79F5)>>>0;let t=a;t=Math.imul(t^t>>>15,t|1);t^=t+Math.imul(t^t>>>7,t|61);return((t^t>>>14)>>>0)/4294967296;};
const html=fs.readFileSync(file,'utf8');const js=html.split('<script>')[1].split('</script>')[0];
const noop=()=>{};const ctxP=new Proxy({},{get:(t,k)=>k==='measureText'?()=>({width:50}):(k==='createLinearGradient'||k==='createRadialGradient'||k==='createPattern')?()=>({addColorStop:noop}):noop,set:()=>true});
const el=()=>({style:{},classList:{add:noop,remove:noop,toggle:noop,contains:()=>false},addEventListener:noop,innerHTML:'',textContent:'',children:[],appendChild:noop,querySelector:()=>null,querySelectorAll:()=>[],getContext:()=>ctxP,dataset:{},setAttribute:noop,getBoundingClientRect:()=>({left:0,top:0,width:100,height:100})});
const els={};global.document={getElementById:id=>els[id]||(els[id]=el()),createElement:()=>({remove:noop,getContext:()=>ctxP,style:{},width:0,height:0}),querySelectorAll:()=>[],querySelector:()=>null,addEventListener:noop,body:el()};
global.window=global;global.innerWidth=1280;global.innerHeight=720;global.devicePixelRatio=1;global.addEventListener=noop;global.setInterval=()=>0;global.navigator={userAgent:'node'};
global.localStorage={getItem:()=>null,setItem:noop};global.performance={now:()=>0};global.requestAnimationFrame=noop;global.Path2D=function(){};global.Image=function(){this.naturalWidth=8;this.naturalHeight=8;};global.setTimeout=()=>0;
let fail=0;const log=m=>{console.log(m);};
try{eval(js);}catch(e){log('LOAD FAIL '+e.message);process.exit(1);}
const G=window.__abyss;if(!G){log('hook missing');process.exit(1);}
const CW={warrior:['gsword','sns','axe'],ranger:['bow','xbow','arb'],mage:['tome','sphere','staff']};
for(const cls in CW)for(const wt of CW[cls]){
 try{G.newRun(cls,wt);G.state='play';const P=G.P,S=G.S;
  for(let f=0;f<40*30;f++){P.hp=P.stats.maxHp;if(G.state==='levelup')G.choose(0);G.update(1/30);}
  const bad=S.enemies.filter(e=>!isFinite(e.x)||!isFinite(e.y)||Number.isNaN(e.hp)).length;
  const L=G.PLOG&&G.PLOG.cur,ev=L?L.ev.map(x=>x.ev):[];if(!L||ev[0]!=='run_start'||(P.lvl>1&&!ev.includes('levelup'))||L.ev.some(x=>!isFinite(x.t))){fail++;log(`PLOG ${cls}/${wt} events:${ev.length}`);}
  if(bad||!isFinite(P.x)){fail++;log(`NaN ${cls}/${wt} enemies:${bad}`);}else log(`ok ${cls}/${wt} lv${P.lvl} kills${S.kills} enemies${S.enemies.length} log${G.PLOG.cur.ev.length}`);
 }catch(e){fail++;log(`FAIL ${cls}/${wt} ${e.message}`);}}
if(fail){log('SMOKE FAILED '+fail);process.exit(1);}log('SMOKE OK');
