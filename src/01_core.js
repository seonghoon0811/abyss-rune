{
const $=id=>document.getElementById(id);
const cv=$('cv'),ctx=cv.getContext('2d');
let VW=0,VH=0;
function gfxDpr(){const r=window.devicePixelRatio||1;let q=2;try{q=meta.set.q;}catch(e){}if(![0,1,2].includes(q))q=2;return q===0?1:q===1?Math.min(r,1.5):Math.min(r,2);}
(()=>{if(typeof CanvasRenderingContext2D==="undefined")return;const C=CanvasRenderingContext2D.prototype,A=C.arc,E=C.ellipse,RG=C.createRadialGradient,LG=C.createLinearGradient;
 const bad=w=>{if(window.__abyssDbg&&window.__abyssErr&&window.__abyssErr.length<200)window.__abyssErr.push('canvas '+w+' '+(new Error().stack||'').split('\n')[3]);};
 C.arc=function(x,y,r,a0,a1,cc){if(!(r>=0)||!Number.isFinite(x+y+a0+a1)){bad('arc r='+r);return;}return A.call(this,x,y,r,a0,a1,cc);};
 C.ellipse=function(x,y,rx,ry,rot,a0,a1,cc){if(!(rx>=0&&ry>=0)||!Number.isFinite(x+y+rot+a0+a1)){bad('ellipse');return;}return E.call(this,x,y,rx,ry,rot,a0,a1,cc);};
 C.createRadialGradient=function(x0,y0,r0,x1,y1,r1){if(!Number.isFinite(x0+y0+r0+x1+y1+r1)||r0<0||r1<0){bad('radial');return RG.call(this,0,0,0,0,0,1);}return RG.call(this,x0,y0,r0,x1,y1,r1);};
 C.createLinearGradient=function(x0,y0,x1,y1){if(!Number.isFinite(x0+y0+x1+y1)){bad('linear');return LG.call(this,0,0,0,1);}return LG.call(this,x0,y0,x1,y1);};})();
let ZOOM=1,RVW=0,RVH=0;
const RSC=()=>{let q=2;try{q=meta.set.q;}catch(e){}return q===0?.7:1;};
function resize(){const d=gfxDpr();RVW=innerWidth;RVH=innerHeight;ZOOM=(innerHeight>innerWidth&&innerWidth<760)?(innerWidth<430?.62:.72):1;VW=RVW/ZOOM;VH=RVH/ZOOM;const k=d*RSC();cv.width=Math.round(RVW*k);cv.height=Math.round(RVH*k);cv.style.width=RVW+'px';cv.style.height=RVH+'px';ctx.setTransform(k*ZOOM,0,0,k*ZOOM,0,0);}
/* HUD는 실제 화면 크기로 그린다(월드만 줌아웃) */
function hudSpace(on){const d=gfxDpr()*RSC();if(on){VW=RVW;VH=RVH;ctx.setTransform(d,0,0,d,0,0);}else{VW=RVW/ZOOM;VH=RVH/ZOOM;ctx.setTransform(d*ZOOM,0,0,d*ZOOM,0,0);}}
addEventListener('resize',resize);resize();
const TAU=Math.PI*2,rand=(a,b)=>a+Math.random()*(b-a),ri=(a,b)=>Math.floor(rand(a,b+1)),pick=a=>a[Math.floor(Math.random()*a.length)],clamp=(v,a,b)=>v<a?a:v>b?b:v;
const esc=s=>String(s).replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const rgba=(c,a=1)=>`rgba(${c[0]},${c[1]},${c[2]},${a})`;
const store={get(k,d){try{const v=localStorage.getItem(k);return v?JSON.parse(v):d}catch(e){return d}},set(k,v){try{localStorage.setItem(k,JSON.stringify(v))}catch(e){}}};
function rng32(a){return()=>{a|=0;a=a+0x6D2B79F5|0;let t=Math.imul(a^a>>>15,1|a);t=t+Math.imul(t^t>>>7,61|t)^t;return((t^t>>>14)>>>0)/4294967296;};}
const hash3=(x,y,s)=>{let h=Math.imul(x,374761393)+Math.imul(y,668265263)+Math.imul(s,2246822519);h=Math.imul(h^(h>>>13),1274126177);return(h^(h>>>16))>>>0;};

/* ================= 룬 제단 ================= */
const META=[
 {id:'dmg',name:'전투의 룬',desc:'공격력 +6%',max:10,cost:l=>10+l*8},
 {id:'hp',name:'생명의 룬',desc:'최대 체력 +12',max:10,cost:l=>10+l*8},
 {id:'armor',name:'수호의 룬',desc:'방어력 +1',max:8,cost:l=>12+l*9},
 {id:'regen',name:'재생의 룬',desc:'초당 체력 재생 +0.2',max:8,cost:l=>12+l*9},
 {id:'speed',name:'질풍의 룬',desc:'이동 속도 +3%',max:6,cost:l=>14+l*10},
 {id:'cd',name:'시간의 룬',desc:'재사용 대기 -2.5%',max:8,cost:l=>16+l*12},
 {id:'area',name:'확장의 룬',desc:'공격 범위 +4%',max:8,cost:l=>14+l*10},
 {id:'crit',name:'예리함의 룬',desc:'치명타 확률 +1.5%',max:8,cost:l=>14+l*10},
 {id:'xp',name:'지혜의 룬',desc:'경험치 획득 +8%',max:8,cost:l=>12+l*10},
 {id:'magnet',name:'자력의 룬',desc:'획득 반경 +12%',max:6,cost:l=>10+l*8},
 {id:'ult',name:'영웅의 룬',desc:'궁극기 충전 속도 +10%',max:6,cost:l=>18+l*12},
 {id:'potion',name:'연금술의 룬',desc:'시작 물약 +1 · 벨트 +1칸',max:3,cost:l=>20+l*20},
 {id:'luck',name:'행운의 룬',desc:'아이템 등급 상승 확률 증가',max:5,cost:l=>15+l*12},
 {id:'reroll',name:'운명의 룬',desc:'레벨업 새로고침 +1회',max:5,cost:l=>20+l*15},
 {id:'greed',name:'탐욕의 룬',desc:'영혼석 획득 +10%',max:5,cost:l=>25+l*15},
 {id:'revive',name:'불사의 룬',desc:'원정마다 1회 부활 (체력 50%)',max:1,cost:()=>150}
];
const meta=store.get('abyss_meta_v2',null)||store.get('abyss_meta_v1',null)||{souls:0,up:{}};
meta.up=meta.up||{};for(const m of META)meta.up[m.id]=meta.up[m.id]||0;
const saveMeta=()=>{store.set('abyss_meta_v2',meta);if(typeof acctDirty==='function')acctDirty();}; // v0.10.30 테스터 로그인 중이면 진행을 서버에도 저장(06_playlog.js)
const GRP_ALL=()=>({'무기':true,'방어구':true,'장신구':true});
meta.set=meta.set||{};
meta.set.syn=Object.assign({on:true,rar:[true,true,false,false,false,false,false],same:false,protect:true,grp:GRP_ALL()},meta.set.syn||{});
meta.set.salv=Object.assign({on:true,rar:[true,false,false,false,false,false,false,false],protect:true,grp:GRP_ALL()},meta.set.salv||{});
/* v0.10.19 자동 합성·분해 기본 켜짐: 등급을 골라 두고 맨 위 스위치가 꺼져 있어 1스테이지부터 작동하지 않던 문제. 한 번만 켜 줌(이후 직접 끄면 유지) */
if(!meta.set.autoV){meta.set.syn.on=true;meta.set.salv.on=true;meta.set.autoV=1;}
while(meta.set.syn.rar.length<7)meta.set.syn.rar.push(false);while(meta.set.salv.rar.length<8)meta.set.salv.rar.push(false);meta.codex=meta.codex||{};

/* ================= 사운드 (Web Audio 합성 · 파일 없음) ================= */
meta.set.shk=typeof meta.set.shk==='number'?meta.set.shk:0;meta.set.hst=meta.set.hst!==false;meta.set.efa=meta.set.efa||100;/* v0.10.55 흔들림 0 끄기·1 약하게·2 보통(예전 켜기/끄기 값은 화면에 쓰이지 않았으므로 끄기로 시작), 멈춤 켜기, 효과 투명도 % */
meta.set.fps=!!meta.set.fps;
const IS_MOBILE=(window.matchMedia&&matchMedia('(pointer:coarse)').matches)||Math.min(innerWidth,innerHeight)<700;
if(![0,1,2].includes(meta.set.q))meta.set.q=IS_MOBILE?0:2;
const QN=['낮음','보통','높음'];const Q=()=>meta.set.q;window.__abyssQ=meta.set.q;resize();
meta.set.fls=meta.set.fls!==false;
meta.set.num=[0,1,2].includes(meta.set.num)?meta.set.num:0;
meta.set.bri=[0,1,2].includes(meta.set.bri)?meta.set.bri:1;
meta.set.snd=Object.assign({music:true,sfx:true,mv:.55,sv:.75},meta.set.snd||{});
const AU={c:null,last:{},voices:0,combo:0,comboT:0};
function auInit(){
 if(AU.c){if(AU.c.state==='suspended')AU.c.resume();return;}
 const C=window.AudioContext||window.webkitAudioContext;if(!C)return;
 try{const c=AU.c=new C();
  const comp=c.createDynamicsCompressor();comp.threshold.value=-16;comp.knee.value=12;comp.ratio.value=5;comp.connect(c.destination);
  AU.sfx=c.createGain();AU.sfx.connect(comp);AU.mus=c.createGain();AU.mus.connect(comp);
  const L=Math.floor(c.sampleRate*2.4),ir=c.createBuffer(2,L,c.sampleRate);for(let ch=0;ch<2;ch++){const d=ir.getChannelData(ch);for(let i=0;i<L;i++)d[i]=(Math.random()*2-1)*Math.pow(1-i/L,2.6);}
  AU.rev=c.createConvolver();AU.rev.buffer=ir;const rg=c.createGain();rg.gain.value=.5;AU.rev.connect(rg);rg.connect(comp);
  const nb=c.createBuffer(1,c.sampleRate,c.sampleRate),nd=nb.getChannelData(0);for(let i=0;i<nd.length;i++)nd[i]=Math.random()*2-1;AU.nb=nb;
  auVol();BGM.next=c.currentTime+.1;
 }catch(e){AU.c=null;}
}
function auVol(){if(!AU.c)return;const v=meta.set.snd;AU.sfx.gain.value=v.sfx?v.sv:0;AU.mus.gain.value=v.music?v.mv*.7:0;}
['pointerdown','keydown'].forEach(ev=>addEventListener(ev,auInit,{passive:true}));
/* 기본 소리 조각 */
function tn(type,f0,f1,dur,vol,o={}){const c=AU.c,t=(o.at||c.currentTime)+(o.dl||0),os=c.createOscillator(),g=c.createGain();os.type=type;os.frequency.setValueAtTime(f0,t);if(f1&&f1!==f0)os.frequency.exponentialRampToValueAtTime(Math.max(20,f1),t+dur);if(o.det)os.detune.value=o.det;
 const a=o.a||.005;g.gain.setValueAtTime(0,t);g.gain.linearRampToValueAtTime(vol,t+a);g.gain.exponentialRampToValueAtTime(.0008,t+dur);let n=os;if(o.lp){const f=c.createBiquadFilter();f.type='lowpass';f.frequency.value=o.lp;os.connect(f);n=f;}n.connect(g);g.connect(o.dest||AU.sfx);if(o.rev){const r=c.createGain();r.gain.value=o.rev;g.connect(r);r.connect(AU.rev);}
 os.start(t);os.stop(t+dur+.05);AU.voices++;os.onended=()=>AU.voices--;}
function nz(dur,vol,ft,f0,f1,o={}){const c=AU.c,t=(o.at||c.currentTime)+(o.dl||0),src=c.createBufferSource(),f=c.createBiquadFilter(),g=c.createGain();src.buffer=AU.nb;src.loop=true;f.type=ft;f.Q.value=o.q||1;f.frequency.setValueAtTime(f0,t);if(f1&&f1!==f0)f.frequency.exponentialRampToValueAtTime(f1,t+dur);
 g.gain.setValueAtTime(0,t);g.gain.linearRampToValueAtTime(vol,t+(o.a||.004));g.gain.exponentialRampToValueAtTime(.0008,t+dur);src.connect(f);f.connect(g);g.connect(o.dest||AU.sfx);if(o.rev){const r=c.createGain();r.gain.value=o.rev;g.connect(r);r.connect(AU.rev);}
 src.start(t,Math.random()*.5);src.stop(t+dur+.05);AU.voices++;src.onended=()=>AU.voices--;}
const SND_GAP={kill:.05,thunder:1,heart:.5,whisper:2,hit:.045,slash:.06,heavy:.12,arrow:.05,bolt:.07,magic:.06,fire:.08,ice:.08,zap:.07,boom:.09,wind:.3,summon:.4,gem:.03,eshot:.12,ui:.03,hurt:.12};
const SND={
 ui:()=>{tn('triangle',900,620,.07,.12);nz(.02,.05,'highpass',4000);},
 open:()=>{tn('sine',520,780,.12,.1);tn('sine',780,1040,.14,.07,{dl:.06,rev:.3});},
 hit:()=>nz(.035,.07,'bandpass',1500+Math.random()*900,600,{q:2}),
 slash:()=>{nz(.13,.2,'bandpass',3200,700,{q:1.6});tn('sawtooth',240,110,.07,.03);},
 heavy:()=>{nz(.2,.26,'bandpass',2200,400,{q:1.2});tn('sine',110,38,.3,.4);},
 arrow:()=>{nz(.07,.12,'highpass',2600,6000);tn('triangle',1500,700,.05,.035);},
 bolt:()=>{nz(.05,.14,'bandpass',1100,500,{q:3});tn('square',260,110,.05,.05);},
 magic:()=>{tn('sine',620,1240,.16,.07,{rev:.4});tn('triangle',930,1860,.12,.04,{dl:.03});},
 fire:()=>{nz(.32,.2,'lowpass',1600,260);tn('sawtooth',130,60,.22,.04,{lp:600});},
 ice:()=>{tn('sine',1900,2500,.22,.05,{rev:.5});tn('sine',2700,2600,.16,.035,{dl:.04});nz(.12,.05,'highpass',5000);},
 zap:()=>{for(let i=0;i<3;i++)tn('sawtooth',400+Math.random()*900,200+Math.random()*300,.035,.05,{dl:i*.03});nz(.09,.06,'highpass',3000);},
 boom:v=>{v=v||1;tn('sine',130,34,.45,.42*v);nz(.38,.3*v,'lowpass',900,90);},
 wind:()=>nz(.55,.1,'bandpass',500,1500,{q:.8,a:.15}),
 summon:()=>{tn('triangle',300,620,.3,.07,{rev:.5});tn('sine',450,900,.3,.05,{dl:.08,rev:.4});},
 dash:()=>nz(.2,.16,'bandpass',400,2200,{q:1.2}),
 gem:()=>{AU.combo=Math.min(24,AU.combo+1);AU.comboT=.6;tn('sine',880*Math.pow(2,AU.combo/24),0,.06,.035);},
 item:r=>{const sc=[0,4,7,12,16];for(let i=0;i<=(r||0)+1;i++)tn('sine',660*Math.pow(2,sc[i]/12),0,.35,.07,{dl:i*.07,rev:.5});},
 level:()=>{[0,4,7,12].forEach((k,i)=>tn('triangle',523*Math.pow(2,k/12),0,.5,.09,{dl:i*.08,rev:.6}));},
 stage:()=>{[0,7,12].forEach((k,i)=>tn('triangle',392*Math.pow(2,k/12),0,.6,.08,{dl:i*.12,rev:.6}));},
 hurt:()=>{tn('sine',170,60,.18,.22);nz(.08,.1,'lowpass',700);},
 ult:()=>{[0,3,7].forEach(k=>tn('sawtooth',110*Math.pow(2,k/12),220*Math.pow(2,k/12),.9,.05,{a:.3,lp:1800,rev:.5}));SND.boom(1.2);},
 boss:()=>{[70,73.5,105].forEach(f=>tn('sawtooth',f,f*.7,1.1,.09,{a:.15,lp:500,rev:.4}));nz(.9,.12,'lowpass',500,120,{a:.1});},
 bosscast:()=>{tn('sawtooth',90,180,.4,.05,{lp:900});},
 bossdie:()=>{SND.boom(1.4);[0,4,7,11].forEach((k,i)=>tn('triangle',262*Math.pow(2,k/12),0,1.2,.07,{dl:.3+i*.12,rev:.7}));},
 eshot:()=>tn('square',520,300,.06,.025),
 portal:()=>{tn('sine',200,900,.9,.08,{a:.2,rev:.7});tn('sine',300,1350,.9,.05,{a:.2,dl:.1,rev:.7});},
 gather:()=>{for(let i=0;i<8;i++)tn('sine',700*Math.pow(2,i/8),0,.12,.05,{dl:i*.05,rev:.4});},
 shrine:()=>{[0,5,9].forEach(k=>tn('sine',440*Math.pow(2,k/12),0,1,.06,{a:.05,rev:.7}));},
 potion:()=>{tn('sine',400,900,.25,.08);tn('sine',600,1200,.2,.05,{dl:.08});},
 thunder:()=>{nz(2.6,.34,'lowpass',900,60,{a:.02,rev:.6});nz(.25,.2,'lowpass',2600,400);tn('sine',55,30,2,.22,{a:.05});},
 heart:()=>{tn('sine',62,40,.16,.34);tn('sine',58,38,.18,.26,{dl:.2});},
 whisper:()=>{const b=300+Math.random()*500;for(let i=0;i<5;i++)nz(.35+Math.random()*.4,.05,'bandpass',b+Math.random()*900,b*1.6+Math.random()*600,{q:6,a:.08,dl:i*(.18+Math.random()*.2),rev:.8});},
 kill:()=>{nz(.08,.08,'lowpass',500,120);}
};
function SFX(k,v){if(!AU.c||!meta.set.snd.sfx||!k)return;const now=AU.c.currentTime,g=SND_GAP[k]||.05;if(now-(AU.last[k]||-9)<g)return;if(AU.voices>48&&k!=='ui'&&k!=='level')return;AU.last[k]=now;try{SND[k]&&SND[k](v);}catch(e){}}
/* 스킬 종류별 효과음 */
function wSnd(w){if(w.snd)return w.snd;const t=w.type,l=w.lv&&w.lv[0]&&w.lv[0].look;
 if(t==='shot')return l==='bolt'?'bolt':l==='missile'||l==='orb'?'magic':l==='shard'?'ice':l==='spear'||l==='wave'?'slash':'arrow';
 if(t==='bomb')return w.lv[0].lob?'dash':'fire';if(t==='chain')return'zap';if(t==='nova')return /서리|빙|영도|냉/.test(w.name)?'ice':'heavy';
 if(t==='strike')return l==='smite'?'zap':l==='slam'?'heavy':l==='arrowrain'?'arrow':l==='star'?'magic':'fire';
 if(t==='boomer'||t==='whip'||t==='thrust')return'slash';if(t==='tornado')return'wind';if(t==='summon'||t==='turret')return'summon';if(t==='beam'||t==='field')return'ice';if(t==='fissure')return'heavy';if(t==='trap')return'ui';return null;}
/* 배경음악: 막 지형별 음계·박자로 실시간 생성 */
const BGM={next:0,step:0,mode:'',th:'grave'};
const SCALE={grave:[0,2,3,5,7,8,10],desert:[0,1,4,5,7,8,10],ice:[0,2,3,5,7,9,10],abyss:[0,1,3,5,6,8,10]},ROOT={grave:45,desert:47,ice:50,abyss:43},PROG=[0,5,3,4];
const mf=m=>440*Math.pow(2,(m-69)/12);
function bgmTick(){
 const c=AU.c;if(!c||c.state!=='running')return;
 const mode=state==='menu'?'menu':S&&S.boss?'boss':'act',th=state==='menu'||!S?'grave':actInfo().th;
 if(mode!==BGM.mode||th!==BGM.th){BGM.mode=mode;BGM.th=th;BGM.step=0;BGM.next=Math.max(BGM.next,c.currentTime+.05);}
 if(!meta.set.snd.music){BGM.next=c.currentTime+.1;return;}
 const bpm=mode==='menu'?50:mode==='boss'?96:62,st=60/bpm/2,sc=SCALE[th],root=ROOT[th]-5,D=AU.mus;
 if(BGM.next<c.currentTime-.5)BGM.next=c.currentTime+.05;
 while(BGM.next<c.currentTime+.3){const i=BGM.step,t=BGM.next,bar=Math.floor(i/8),deg=[0,1,5,6][Math.floor(bar/2)%4];
  if(i%16===0){const r0=root+sc[deg%7];
   for(const m of [r0,r0+1,r0+6])tn('sawtooth',mf(m),mf(m)*.985,st*18,.014,{at:t,a:st*6,det:Math.random()*14-7,lp:mode==='boss'?900:420,dest:D,rev:.7});
   tn('sine',mf(r0-12),mf(r0-12.4),st*17,.09,{at:t,a:st*4,dest:D});tn('triangle',mf(r0-24),0,st*17,.05,{at:t,a:st*5,dest:D});}
  if(mode!=='menu'){if(i%16===0||(mode==='boss'&&i%4===0)){tn('sine',90,32,.6,.24,{at:t,dest:D,rev:.3});nz(.1,.05,'lowpass',300,0,{at:t,dest:D});}
   if(mode==='boss'&&i%8===4)nz(.22,.08,'bandpass',180,0,{at:t,q:3,dest:D});
   if(mode==='boss'&&i%2===1)nz(.03,.018,'highpass',7000,0,{at:t,dest:D});}
  if(i%32===24&&Math.random()<.6)tn('sine',mf(root+36+sc[Math.floor(Math.random()*7)]),0,2.4,.025,{at:t,dest:D,rev:.95});
  if(Math.random()<(mode==='menu'?.12:.16)&&i%4===0){const m=root+24+sc[Math.floor(Math.random()*7)]+(Math.random()<.25?1:0);tn('sine',mf(m),0,st*6,.03,{at:t,dest:D,rev:.9});tn('sine',mf(m+12),0,st*3,.008,{at:t,dest:D,rev:.9});}
  if(i%64===40&&Math.random()<.5)nz(2.5,.03,'bandpass',300,1200,{at:t,q:8,a:.8,dest:D,rev:.9});
  BGM.next+=st;BGM.step++;}
}
setInterval(()=>{bgmTick();if(AU.comboT>0){AU.comboT-=.1;if(AU.comboT<=0)AU.combo=0;}},100);

/* ================= 아이콘 ================= */
const ICON={
 gsword:'M12 2l2 3v11h-4V5zM7 16h10M12 16v5M10 21h4',sns:'M5 3h8v8c0 4-4 7-4 7s-4-3-4-7zM15 3l6 6M18 6l-7 7',daxe:'M12 3v18M12 6c-5 0-8 3-8 6 3 0 6-2 8-4M12 6c5 0 8 3 8 6-3 0-6-2-8-4',
 bow:'M6 3c8 3 8 15 0 18M6 3v18M9 12h12M18 9l3 3-3 3',xbow:'M3 12h18M7 6l5 6-5 6M17 8l4 4-4 4M12 9v6',arb:'M3 9h16M3 15h16M17 6l4 3-4 3M17 12l4 3-4 3M7 5v14',
 tome:'M5 4h11a3 3 0 0 1 3 3v13H8a3 3 0 0 1-3-3zM5 17a3 3 0 0 1 3-3h11M10 7h6',sphere:'M12 3a7 7 0 1 0 .01 0zM9 8a4 4 0 0 1 4-2M8 19l-2 2h12l-2-2',staff:'M7 21L17 7M15 3a3 3 0 1 0 4 4M14 10l-4-1',
 cleave:'M3 17c5-9 13-11 18-9M5 21c4-5 9-7 14-6M14 4l2 2',wave:'M4 18c6-2 10-7 11-14 2 6 0 12-6 15zM16 14l4 1',leap:'M4 20c2-8 6-12 12-14M14 4l3 2-1 3M3 21h18',
 shieldi:'M12 2l8 3v6c0 6-4 9-8 11-4-2-8-5-8-11V5zM12 7v9',holy:'M12 2v20M5 8h14M8 4l4 4 4-4',bash:'M4 12h6M14 12h6M12 4v6M12 14v6M7 7l3 3M14 14l3 3M17 7l-3 3M10 14l-3 3',
 rend:'M5 4l4 16M10 4l4 16M15 4l4 16',frenzy:'M12 2l3 6 7 1-5 5 1 7-6-3-6 3 1-7-5-5 7-1z',reap:'M4 20L14 10M14 10c0-5 3-8 7-8-1 4-3 7-7 8z',
 missile:'M4 20l6-6M12 12l8-8M14 4h6v6M9 9l6 6',curse:'M12 3a9 9 0 1 0 .01 0zM8 9l8 6M16 9l-8 6',skull:'M12 3a7 7 0 0 0-5 12v4h10v-4a7 7 0 0 0-5-12zM9 11h.01M15 11h.01M10 19v-3M14 19v-3',
 plague:'M7 15a4 4 0 0 1 1-8 5 5 0 0 1 9 1 4 4 0 0 1 0 8H7zM9 19l1 2M13 19l1 2',prism:'M12 3l8 15H4zM2 12h6M16 10l6-3M16 13l6 1M16 16l6 4',storm:'M6 14a4 4 0 0 1 2-8 6 6 0 0 1 11 2 3 3 0 0 1-1 6zM12 14l-2 4h3l-2 4',
 net:'M3 3l18 18M21 3L3 21M3 12h18M12 3v18',turret:'M5 20h14M8 20l2-8h4l2 8M12 12V6M8 6h8',mortar:'M5 20h14M7 20l4-10 4 2-3 8M14 6a2 2 0 1 0 .01 0',
 twin:'M6 4l12 16M18 4L6 20M4 8l4-4M16 4l4 4',blood:'M12 3c3 5 6 8 6 11a6 6 0 0 1-12 0c0-3 3-6 6-11zM12 12v4',nova2:'M12 2v4M12 18v4M2 12h4M18 12h4M5 5l3 3M16 16l3 3M19 5l-3 3M8 16l-3 3',
 axe:'M6 20L16 6M13 3q7 1 8 8l-5-1-3-3z',runes:'M12 2l8 5v10l-8 5-8-5V7zM12 7v10M8 10l8 4',arrow:'M4 20L20 4M20 4h-6M20 4v6M4 20l1-5M4 20l5-1',
 dagger:'M20 4L9 15M9 15l-3 3M6 12l6 6M4 20l2-2',spear:'M3 21L18 6M18 6l3-3-1 5zM7 13l4 4',
 fire:'M12 21c-4 0-6-3-6-6 0-4 4-6 4-10 3 2 4 4 4 6 1-1 2-2 2-3 2 2 2 5 2 7 0 3-2 6-6 6z',
 flask:'M9 2h6M10 2v6l-5 10a2 2 0 0 0 2 3h10a2 2 0 0 0 2-3l-5-10V2M7 15h10',
 bolt:'M13 2L5 13h6l-2 9 9-12h-6z',smite:'M12 2v4M8 4l4 3 4-3M11 8l-3 6h4l-2 8 6-10h-4l2-4',
 nova:'M12 2v20M2 12h20M5 5l14 14M19 5L5 19',quake:'M2 18h20M4 18l3-6 3 3 3-8 3 6 2-2 2 7',
 meteor:'M15 5a4 4 0 1 0 .01 0zM11 13L3 21M9 10L4 15M14 15l-5 5',
 aura:'M12 4a8 8 0 1 0 .01 0zM12 8a4 4 0 1 0 .01 0zM12 1v2M12 21v2M1 12h2M21 12h2',
 chakram:'M12 3a9 9 0 1 0 .01 0zM12 8a4 4 0 1 0 .01 0zM12 3l2 3M21 12l-3 2M12 21l-2-3M3 12l3-2',
 whip:'M4 20c2-8 6-12 16-16M20 4c-2 4-6 6-10 6',wolves:'M4 18l3-12 4 5h2l4-5 3 12-8 3z',
 tornado:'M4 4h16M6 8h12M8 12h8M10 16h5M11 20h2',shards:'M12 2l2 7 7 3-7 3-2 7-2-7-7-3 7-3z',
 vigor:'M12 21l-8-8a5 5 0 0 1 8-6 5 5 0 0 1 8 6z',swift:'M3 7h10l4 5-4 5H3M9 12h12',
 might:'M12 2l3 7h7l-6 4 2 8-6-5-6 5 2-8-6-4h7z',haste:'M6 2h12M6 22h12M7 2c0 6 10 6 10 10S7 16 7 22M17 2c0 6-10 6-10 10s10 4 10 10',
 reach:'M3 12a9 9 0 1 0 18 0a9 9 0 1 0-18 0M8 12a4 4 0 1 0 8 0a4 4 0 1 0-8 0',greed:'M6 3v9a6 6 0 0 0 12 0V3h-4v9a2 2 0 0 1-4 0V3z',
 fury:'M12 3v4M12 17v4M3 12h4M17 12h4M7 12a5 5 0 1 0 10 0a5 5 0 1 0-10 0',leech:'M12 2c4 6 7 9 7 13a7 7 0 0 1-14 0c0-4 3-7 7-13z',
 armor:'M12 2l8 3v6c0 5-3 9-8 11-5-2-8-6-8-11V5z',critd:'M4 20L20 4M14 4h6v6M4 14l6 6',
 regen:'M4 12a8 8 0 0 1 14-5M20 12a8 8 0 0 1-14 5M18 3v4h-4M6 21v-4h4',wisdom:'M4 5h7a2 2 0 0 1 2 2v13a2 2 0 0 0-2-2H4zM20 5h-7v15M20 5v13h-7',
 split:'M12 22V12M12 12L5 4M12 12l7-8M5 4v4M5 4h4M19 4v4M19 4h-4',ultc:'M12 2c3 4 6 6 6 11a6 6 0 0 1-12 0c0-5 3-7 6-11zM12 12v6',
 heal:'M12 5v14M5 12h14',
 whirl:'M9 12a3 3 0 1 0 6 0a3 3 0 1 0-6 0M12 3a9 9 0 0 1 9 9M21 12l-3-2M12 21a9 9 0 0 1-9-9M3 12l3 2',slam:'M8 3h8v6H8zM12 9v6M4 21l4-6h8l4 6M2 21h20',warcry:'M4 9v6h4l5 4V5L8 9zM16 8a5 5 0 0 1 0 8M19 5a9 9 0 0 1 0 14',fissure:'M2 20h20M12 20l-2-5 3-3-2-4 2-5',
 rain:'M5 3l-2 5M10 3l-2 5M15 3l-2 5M20 3l-2 5M7 12l-2 5M12 12l-2 5M17 12l-2 5M4 21h16',multishot:'M3 21L21 3M3 21l14-4M3 21l4-14M21 3h-5M17 17h-4M7 7v4',trap:'M3 17h18M5 17l2-6 2 6 2-6 2 6 2-6 2 6 2-6 2 6M12 5v3',falcon:'M2 12l8-2 2-6 2 6 8 2-8 2-2 6-2-6z',snipe:'M12 2v6M12 16v6M2 12h6M16 12h6M10 12a2 2 0 1 0 4 0a2 2 0 1 0-4 0',
 blizzard:'M4 14a4 4 0 0 1 2-7.5A6 6 0 0 1 18 8a4 4 0 0 1 0 8H6M8 19l1-1M12 21l1-1M16 19l1-1',orb:'M6 12a6 6 0 1 0 12 0a6 6 0 1 0-12 0M12 2v3M12 19v3M2 12h3M19 12h3',hydra:'M12 22V12M12 12c-4 0-6-3-6-7M12 12c4 0 6-3 6-7M12 12V3M6 5L4 3M18 5l2-2',beam:'M3 21L21 3M6 21l15-15M3 18L18 3',singularity:'M10 12a2 2 0 1 0 4 0a2 2 0 1 0-4 0M12 3c5 0 9 4 9 9M12 21c-5 0-9-4-9-9M5 5c3-3 9-3 12 0M19 19c-3 3-9 3-12 0',soul:'M12 3l7 9-7 9-7-9z',
 sword:'M14 3h7v7L9 22l-3-3zM5 15l4 4M3 21l3-3',helm:'M4 14a8 8 0 0 1 16 0v4H4zM12 6v8M8 18v3M16 18v3',
 armorI:'M12 2l8 3v6c0 5-3 9-8 11-5-2-8-6-8-11V5zM12 6v12',gloves:'M7 21V10L5 7l2-1 2 3V4h2v6V3h2v7V4h2v7l2-3 2 1-3 6v6z',
 boots:'M7 3h6v10l7 3v5H5V3z',ring:'M12 8a6 6 0 1 0 .01 0zM9 3h6l-3 4z',amulet:'M5 3c0 6 3 9 7 9s7-3 7-9M12 12l3 4-3 5-3-5z',bracelet:'M3 12c0-3 4-5 9-5s9 2 9 5-4 5-9 5-9-2-9-5zM6 12c0-1.5 2.7-2.5 6-2.5s6 1 6 2.5-2.7 2.5-6 2.5-6-1-6-2.5z',belt:'M2 9h20v6H2zM10 8h4v8h-4zM11.5 10.5h1v3h-1z'
};
const P2D={};const path=id=>P2D[id]||(P2D[id]=new Path2D(ICON[id]||ICON.soul));
const svgp=id=>`<svg viewBox="0 0 24 24"><path d="${ICON[id]||ICON.soul}"/></svg>`;
const svg=(id,col,bg)=>`<span class="ic" style="color:${col};background:${bg}">${svgp(id)}</span>`;

