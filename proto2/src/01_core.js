/* ===== 01 공통: 캔버스·수학·저장·입력·소리 ===== */
const $=id=>document.getElementById(id);
const cv=$('cv'),ctx=cv.getContext('2d');
let VW=1280,VH=720,DPR=1,ZOOM=1;
function resize(){DPR=Math.min(window.devicePixelRatio||1,2);VW=innerWidth;VH=innerHeight;ZOOM=Math.max(.55,Math.min(1.25,VH/1000));cv.width=Math.round(VW*DPR);cv.height=Math.round(VH*DPR);if(cv.style){cv.style.width=VW+'px';cv.style.height=VH+'px';}}
addEventListener('resize',resize);resize();
const TAU=Math.PI*2,clamp=(v,a,b)=>v<a?a:v>b?b:v,lerp=(a,b,t)=>a+(b-a)*t;
let seed=12345;const rnd=()=>{seed|=0;seed=seed+0x6D2B79F5|0;let t=Math.imul(seed^seed>>>15,1|seed);t=t+Math.imul(t^t>>>7,61|t)^t;return((t^t>>>14)>>>0)/4294967296;};
const rand=(a,b)=>a+rnd()*(b-a),pickW=list=>{let s=0;for(const x of list)s+=x.w||1;let r=rnd()*s;for(const x of list){r-=x.w||1;if(r<=0)return x;}return list[list.length-1];};
const dist2=(ax,ay,bx,by)=>{const dx=ax-bx,dy=ay-by;return dx*dx+dy*dy;};
const angDiff=(a,b)=>{let d=(a-b)%TAU;if(d>Math.PI)d-=TAU;if(d<-Math.PI)d+=TAU;return Math.abs(d);};
/* 점이 선분(폭 w) 안인지 */
function inLine(px,py,x,y,ang,len,w,pr){const c=Math.cos(ang),s=Math.sin(ang),dx=px-x,dy=py-y,along=dx*c+dy*s,side=Math.abs(-dx*s+dy*c);return along>=-pr&&along<=len+pr&&side<=w/2+pr;}
function inCone(px,py,x,y,ang,range,arcDeg,pr){const d2=dist2(px,py,x,y);if(d2>(range+pr)*(range+pr))return false;if(d2<(pr+8)*(pr+8))return true;return angDiff(Math.atan2(py-y,px-x),ang)<=arcDeg*Math.PI/360+pr/Math.max(1,Math.sqrt(d2));}
const store={get(k,d){try{const v=localStorage.getItem(k);return v?JSON.parse(v):d}catch(e){return d}},set(k,v){try{localStorage.setItem(k,JSON.stringify(v))}catch(e){}}};
const SET=Object.assign({shake:2,hitstop:true,vol:.7,ctrl:'mouse'},store.get('q2_set',{}));
const saveSet=()=>store.set('q2_set',SET);

/* 입력: 액션 이름으로 읽는다. 봇은 BOT 객체로 덮어쓴다.
   키는 e.code(자판 위치)로 읽는다 → 한글 입력 상태에서도 Q·W·E·R이 씹히지 않음 */
const KEYS={},MOUSE={x:VW/2,y:VH/2,r:false,l:false};
let BOT=null;const TAP={};/* 아주 짧게 누른 키도 다음 프레임에 한 번은 읽히게 */
function keyOf(e){const c=e.code||'';if(c.startsWith('Key'))return c.slice(3).toLowerCase();if(c.startsWith('Digit'))return c.slice(5);if(c==='Space')return ' ';if(c.startsWith('Shift'))return 'shift';if(c==='Escape')return 'escape';if(c==='Enter'||c==='NumpadEnter')return 'enter';if(c==='Tab')return 'tab';if(c.startsWith('Arrow'))return c.toLowerCase();return (e.key||'').toLowerCase();}
addEventListener('keydown',e=>{const k=keyOf(e);if([' ','tab'].includes(k))e.preventDefault();if(!KEYS[k]){onPress(k);TAP[k]=true;}KEYS[k]=true;});
addEventListener('keyup',e=>{KEYS[keyOf(e)]=false;});
addEventListener('blur',()=>{for(const k in KEYS)KEYS[k]=false;MOUSE.l=MOUSE.r=false;});
cv.addEventListener('mousemove',e=>{MOUSE.x=e.clientX;MOUSE.y=e.clientY;});
cv.addEventListener('mousedown',e=>{MOUSE.x=e.clientX;MOUSE.y=e.clientY;if(e.button===2){MOUSE.r=true;TAP.rmb=true;onPress('rmb');}else{MOUSE.l=true;onLeftDown();}auInit();});
addEventListener('mouseup',e=>{if(e.button===2)MOUSE.r=false;else MOUSE.l=false;});
cv.addEventListener('contextmenu',e=>e.preventDefault());
/* 조작 방식 2가지(설정에서 전환). 기준: 디아블로4·POE2·로아·라스트 에포크 기본값(좌클릭 이동)
   mouse(기본): 좌클릭 땅 = 이동(누르고 있으면 계속 따라감, 벽은 길을 따라 돌아감), 적 = 다가가 내려베기, Shift+좌클릭 = 제자리 공격
                우클릭 가르기 · Q 회오리(누르고 있기) · W 돌진 · E 대지 분쇄 · R 룬 해방 · Space 대시 · 1 플라스크
   wasd       : WASD 이동 · 좌클릭 내려베기 · 우클릭 가르기 · Q 회오리 · E 돌진 · F 대지 분쇄 · R 룬 해방 */
let MOVE_T=null,ATK_T=null;
function enemyAt(x,y){let n=null,nd=1e12;if(!G)return null;for(const e of G.enemies){if(e.dead||e.state==='return')continue;const d=dist2(e.x,e.y,x,y),m=(e.r+18)**2;if(d<m&&d<nd){nd=d;n=e;}}return n;}
function onLeftDown(){if(!G||G.state!=='play'||SET.ctrl!=='mouse'||KEYS.shift)return;const w=screenToWorld(MOUSE.x,MOUSE.y),e=enemyAt(w.x,w.y);MOUSE.lMode=e?'attack':'move';ATK_T=e;MOVE_T=e?null:walkPoint(w.x,w.y);/* 짧게 눌러도 그 자리까지 걸어감 */}
function readInput(){
 if(BOT)return BOT;
 const w=screenToWorld(MOUSE.x,MOUSE.y),P=G&&G.P;let mx=0,my=0;const T=Object.assign({},TAP);for(const k in TAP)delete TAP[k];const K=k=>!!(KEYS[k]||T[k]);
 if(SET.ctrl==='mouse'){
  let atk=false,ax=w.x,ay=w.y,tx=null,ty=null;
  if(MOUSE.l&&KEYS.shift){atk=true;MOVE_T=null;ATK_T=null;}
  else if(ATK_T&&P){if(ATK_T.dead||ATK_T.state==='return'){ATK_T=MOUSE.l?enemyAt(w.x,w.y):null;if(!ATK_T&&MOUSE.l)MOUSE.lMode='move';/* 대상이 죽고 계속 누르고 있으면 커서 쪽으로 걸음 */}
   if(ATK_T){const t=ATK_T,R=D.skills.basic.range*.8+t.r;ax=t.x;ay=t.y;if(dist2(t.x,t.y,P.x,P.y)>R*R){tx=t.x;ty=t.y;}else{atk=true;if(!MOUSE.l&&P.skills.basic.cdT>0)ATK_T=null;}}}
  if(!ATK_T&&MOUSE.l&&MOUSE.lMode==='move'&&!KEYS.shift)MOVE_T=walkPoint(w.x,w.y);
  if(!ATK_T&&MOVE_T&&P&&!atk){if(dist2(MOVE_T.x,MOVE_T.y,P.x,P.y)<10*10)MOVE_T=null;else{tx=MOVE_T.x;ty=MOVE_T.y;}}
  if(tx!==null&&P){const wp=pathDir(P.x,P.y,tx,ty,P.r);mx=wp.x-P.x;my=wp.y-P.y;}
  return{mx,my,aimX:ax,aimY:ay,atk,cleave:K('rmb')||MOUSE.r,whirl:K('q'),rush:K('w'),smash:K('e'),ult:K('r'),dash:K(' '),dashAim:true,potion:K('1')};
 }
 if(K('w')||K('arrowup'))my--;if(K('s')||K('arrowdown'))my++;if(K('a')||K('arrowleft'))mx--;if(K('d')||K('arrowright'))mx++;
 return{mx,my,aimX:w.x,aimY:w.y,atk:MOUSE.l,cleave:K('rmb')||MOUSE.r,whirl:K('q'),rush:K('e'),smash:K('f'),ult:K('r'),dash:K(' '),potion:K('1')};
}
/* 지금 조작 방식의 키 이름(HUD·타이틀 표시용) */
const KEYNAME=()=>SET.ctrl==='mouse'?{basic:'좌클릭',cleave:'우클릭',whirl:'Q',rush:'W',smash:'E',ult:'R',flask:'1'}:{basic:'좌클릭',cleave:'우클릭',whirl:'Q',rush:'E',smash:'F',ult:'R',flask:'1'};

/* 소리: 파일 없이 합성(임시). 같은 소리 동시 재생 수 제한 */
const AU={c:null,cnt:{}};
function auInit(){if(AU.c){if(AU.c.state==='suspended')AU.c.resume();return;}const C=window.AudioContext||window.webkitAudioContext;if(!C)return;try{AU.c=new C();AU.g=AU.c.createGain();AU.g.connect(AU.c.destination);AU.g.gain.value=SET.vol;}catch(e){AU.c=null;}}
addEventListener('keydown',auInit);
const SFX={
 swing:{f:[420,180],t:.08,type:'triangle',v:.12,noise:.25,max:3},
 hit:{f:[220,90],t:.07,type:'square',v:.10,noise:.5,max:4},
 heavy:{f:[140,45],t:.22,type:'sawtooth',v:.22,noise:.7,max:2},
 dash:{f:[600,1200],t:.09,type:'sine',v:.08,noise:.3,max:2},
 hurt:{f:[300,120],t:.16,type:'sawtooth',v:.18,noise:.2,max:2},
 die:{f:[180,60],t:.12,type:'triangle',v:.08,noise:.6,max:4},
 tele:{f:[700,700],t:.12,type:'sine',v:.06,noise:0,max:2},
 boom:{f:[90,35],t:.35,type:'sawtooth',v:.26,noise:.9,max:2},
 level:{f:[520,1040],t:.35,type:'triangle',v:.14,noise:0,max:1},
 gate:{f:[260,520],t:.4,type:'sine',v:.12,noise:0,max:1},
 potion:{f:[400,800],t:.25,type:'sine',v:.12,noise:0,max:1},
 orb:{f:[880,1320],t:.12,type:'sine',v:.07,noise:0,max:2},
 zap:{f:[1400,500],t:.06,type:'square',v:.05,noise:.4,max:2},
 ember:{f:[300,140],t:.08,type:'triangle',v:.06,noise:.5,max:3}
};
function sfx(id){const c=AU.c;if(!c||c.state!=='running')return;const s=SFX[id];if(!s)return;AU.cnt[id]=AU.cnt[id]||0;if(AU.cnt[id]>=s.max)return;AU.cnt[id]++;setTimeout(()=>AU.cnt[id]--,s.t*1000+20);
 const t=c.currentTime,p=1+(Math.random()-.5)*.1,o=c.createOscillator(),g=c.createGain();o.type=s.type;o.frequency.setValueAtTime(s.f[0]*p,t);o.frequency.exponentialRampToValueAtTime(Math.max(20,s.f[1]*p),t+s.t);g.gain.setValueAtTime(s.v,t);g.gain.exponentialRampToValueAtTime(.001,t+s.t);o.connect(g);g.connect(AU.g);o.start(t);o.stop(t+s.t+.02);
 if(s.noise){const n=c.createBufferSource(),len=Math.floor(c.sampleRate*s.t),b=c.createBuffer(1,len,c.sampleRate),d=b.getChannelData(0);for(let i=0;i<len;i++)d[i]=(Math.random()*2-1)*(1-i/len);n.buffer=b;const ng=c.createGain();ng.gain.value=s.v*s.noise;n.connect(ng);ng.connect(AU.g);n.start(t);}}
