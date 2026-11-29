// 봇 시뮬레이션(지침서 v1.2 16-2): 합친 게임을 브라우저 없이 돌려 생존·진행·레벨업 간격을 잰다. 결과는 플레이 기록(PLOG)에서 뽑는다.
// 사용: node tools/bot.js dist/index.html <mode:idle|dodge> <분> <판수> [직업:무기,...] [시드,...]
//   예) node tools/bot.js dist/index.html dodge 20 1 warrior:gsword,ranger:bow,mage:staff 11
const fs=require('fs');
const [file='dist/index.html',mode='dodge',mins='6',reps='1',combos='warrior:gsword,warrior:sns,warrior:axe,ranger:bow,ranger:xbow,ranger:arb,mage:tome,mage:sphere,mage:staff',seeds='11,22,33']=process.argv.slice(2);
let a=1;Math.random=()=>{a=(a+0x6D2B79F5)>>>0;let t=a;t=Math.imul(t^t>>>15,t|1);t^=t+Math.imul(t^t>>>7,t|61);return((t^t>>>14)>>>0)/4294967296;};
const html=fs.readFileSync(file,'utf8');const js=html.split('<script>')[1].split('</script>')[0];
const noop=()=>{};const ctxP=new Proxy({},{get:(t,k)=>k==='measureText'?()=>({width:50}):(k==='createLinearGradient'||k==='createRadialGradient'||k==='createPattern')?()=>({addColorStop:noop}):noop,set:()=>true});
const el=()=>({style:{},classList:{add:noop,remove:noop,toggle:noop,contains:()=>false},addEventListener:noop,innerHTML:'',textContent:'',children:[],appendChild:noop,querySelector:()=>null,querySelectorAll:()=>[],getContext:()=>ctxP,dataset:{},setAttribute:noop,getBoundingClientRect:()=>({left:0,top:0,width:100,height:100})});
const els={};global.document={getElementById:id=>els[id]||(els[id]=el()),createElement:()=>({remove:noop,getContext:()=>ctxP,style:{},width:0,height:0}),querySelectorAll:()=>[],querySelector:()=>null,addEventListener:noop,body:el()};
global.window=global;global.innerWidth=1280;global.innerHeight=720;global.devicePixelRatio=1;global.addEventListener=noop;global.setInterval=()=>0;global.navigator={userAgent:'node'};
global.localStorage={getItem:()=>null,setItem:noop};global.performance={now:()=>0};global.requestAnimationFrame=noop;global.Path2D=function(){};global.Image=function(){this.naturalWidth=8;this.naturalHeight=8;};global.setTimeout=()=>0;
eval(js);const G=window.__abyss;
const FPS=30,dt=1/FPS;
function step(P,S,f){
 const J=G.joy;J.on=true;
 if(mode==='idle'){const ang=f/FPS*0.6;J.dx=Math.cos(ang);J.dy=Math.sin(ang);return;}
 let vx=0,vy=0,near=1e9;
 for(const e of S.enemies){if(e.dead)continue;const dx=P.x-e.x,dy=P.y-e.y,d2=dx*dx+dy*dy,R=(e.boss?420:260);if(d2>R*R)continue;const d=Math.sqrt(d2)||1;near=Math.min(near,d-e.r);const w=(e.boss?3:1)/(d*d);vx+=dx/d*w;vy+=dy/d*w;}
 for(const p of S.eproj){const dx=P.x-p.x,dy=P.y-p.y,d2=dx*dx+dy*dy;if(d2>200*200)continue;const d=Math.sqrt(d2)||1;vx+=dx/d*2/(d*d);vy+=dy/d*2/(d*d);}
 const l=Math.hypot(vx,vy);if(l>0){J.dx=vx/l;J.dy=vy/l;}else{const ang=f/FPS*0.5;J.dx=Math.cos(ang);J.dy=Math.sin(ang);}
 if(near<40&&P.dashCd<=0)G.dash();
 if(P.hp<P.stats.maxHp*.4)G.potion();
 if(P.ult>=100)G.useUlt();
}
const out=[];
for(const seed of seeds.split(',').map(Number))for(const cw of combos.split(','))for(let r=0;r<+reps;r++){
 const [cls,wt]=cw.split(':');a=seed*7919+r;G.newRun(cls,wt);G.state='play';const P=G.P,S=G.S;const t0=Date.now();
 const maxF=+mins*60*FPS;let f=0;
 for(;f<maxF;f++){if(G.state==='levelup')G.choose(0);if(G.state==='over')break;if(G.state!=='play')G.state='play';try{step(P,S,f);G.update(dt);}catch(e){out.push({err:e.message});break;}}
 const R=G.PLOG.runs[G.PLOG.runs.length-1],ev=R.ev,lv=ev.filter(x=>x.ev==='levelup').map(x=>x.t);
 const gaps=lv.slice(1).map((t,i)=>t-lv[i]),late=lv.filter(t=>t>=120),lateGaps=late.slice(1).map((t,i)=>t-late[i]);
 const avg=x=>x.length?Math.round(x.reduce((p,c)=>p+c,0)/x.length*10)/10:null;
 const death=ev.find(x=>x.ev==='death');
 const res={mode,cls,wt,seed,survived:!death,sec:Math.round(S.t),act:S.act,stage:S.stage,lvl:P.lvl,kills:S.kills,lvGapEarly:avg(gaps.filter((g,i)=>lv[i+1]<120)),lvGapLate:avg(lateGaps),bosses:ev.filter(x=>x.ev==='boss').map(x=>x.kind+':'+x.sec),death:death?death.src:null,maxEnemies:S.enemies.length,errors:(window.__abyssErr||[]).length,wall:Math.round((Date.now()-t0)/1000),...(H=>{const t=H.slice(0,6).reduce((a,b)=>a+b,0);let c=0,m=null;for(let i=0;i<6&&m===null;i++){c+=H[i]||0;if(c*2>=t&&t)m=i;}return{ksn:m,oneShot:t?Math.round((H[6]||0)/t*100):null};})(S.ksnRun||[0]),ksnSt:ev.filter(x=>x.ev==='stage_clear').map(x=>x.ksn)};
 out.push(res);console.log(JSON.stringify(res));
 G.PLOG.cur=null;
}
fs.writeFileSync(process.env.BOT_OUT||'/tmp/bot_result.json',JSON.stringify(out,null,1));
