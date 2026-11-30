
/* ================= v0.10.52 화면: 로그인 → 로비 → 모닥불 클래스 선택 → 잿불 야영지 =================
   세계관 「꺼진 태양」(세계관-스토리-바이블 v0.3 3·4·7장), 아트 규칙(해·파란 하늘 금지, 붉은색은 적 공격 전용).
   화면마다 클래스 하나(Screen: enter·exit·update·draw·key·pointer), 화면 관리자 Screens가 바꾼다. */
const CAMP=BALANCE.CAMP;
const CLS_ORDER=['warrior','ranger','mage'];
const CLASS_LORE={
 warrior:{org:'잿빛 성채령 출신',q:'방패는 내가 든다.',d:'등불을 성벽으로 지켜 온 성채의 전사. 가장 단단하지만 스킬이 닿는 거리가 짧습니다.'},
 ranger:{org:'바람길 유랑민 출신',q:'느리면 먹힌다.',d:'등불 사이 어둠의 길을 오가는 추적자. 빠르고 보스에게 강하지만 주변을 두르는 공격이 좁습니다.'},
 mage:{org:'등불 학원 출신',q:'빛에도 값이 있지.',d:'룬을 읽는 학자. 가장 넓게 쓸어버리지만 몸이 약해 마력 보호막에 기댑니다.'}};
const LOGLINE='태양이 땅속으로 떨어진 지 수백 년. 지상의 나라들은 룬 등불에 기대 어둠을 버티지만, 지상의 룬은 바닥났다. 당신은 묻힌 고대 왕국의 룬을 찾아 심연으로 내려가는 빛 도둑이다.';
const SC_COL={ember:'#e8843a',gold:'#f2c66d',warm:'#ffcf7a',ash:'#0b0a0d',eye:'#d9c27a'};
const escH=t=>String(t).replace(/[&<>"']/g,c=>'&#'+c.charCodeAt(0)+';');
/* 저장: 고른 클래스·무기·성별(외형 그림은 준비 전이라 성별은 기록만) */
function selSave(){meta.set.cls=selCls;meta.set.wt=selWT;saveMeta();}
{const s=meta.set||{};if(s.cls&&CLASSES[s.cls])selCls=s.cls;if(s.wt&&CLS_WT[selCls].includes(s.wt))selWT=s.wt;else selWT=CLS_WT[selCls][0];if(!s.gen)s.gen={};}

/* ---------- 공용 그림 ---------- */
const scFx={embers:Array.from({length:70},()=>({x:Math.random(),y:Math.random(),v:rand(.03,.09),r:rand(.8,2.4),w:rand(0,TAU)}))};
function scSky(g,w,h,t){/* 잿빛 황혼: 해·노을·파란 하늘 없음 */
 const gr=g.createLinearGradient(0,0,0,h);gr.addColorStop(0,'#0e0d11');gr.addColorStop(.55,'#24211f');gr.addColorStop(1,'#141113');g.fillStyle=gr;g.fillRect(0,0,w,h);
 g.globalAlpha=.035;for(let i=0;i<5;i++){g.fillStyle='#9a948a';g.beginPath();g.ellipse(w*(.15+i*.2)+Math.sin(t*.05+i)*30,h*(.18+(i%2)*.08),w*.22,h*.035,0,0,TAU);g.fill();}g.globalAlpha=1;}
function scRuins(g,w,h,base,col,seed){/* 멀리 무너진 성채·등탑 실루엣 */
 g.fillStyle=col;g.beginPath();g.moveTo(0,h);let x=0,k=seed;const rn=()=>{k=(k*9301+49297)%233280;return k/233280;};
 while(x<w){const bw=30+rn()*90,bh=h*base*(0.3+rn()*.9);g.lineTo(x,h-bh);if(rn()<.3){g.lineTo(x+bw*.4,h-bh-h*.06);g.lineTo(x+bw*.5,h-bh-h*.02);}g.lineTo(x+bw,h-bh*(0.7+rn()*.3));x+=bw;}g.lineTo(w,h);g.closePath();g.fill();}
function scEmbers(g,w,h,dt,cx,cy,spread){for(const e of scFx.embers){e.y-=e.v*dt;e.w+=dt*1.3;if(e.y<0){e.y=1;e.x=Math.random();}
 const x=cx!=null?cx+(e.x-.5)*spread+Math.sin(e.w)*10:e.x*w,y=cy!=null?cy-(1-e.y)*spread*1.2:e.y*h;g.globalAlpha=(cy!=null?e.y:.3+e.y*.5)*.8;g.fillStyle=e.r>1.8?SC_COL.gold:SC_COL.ember;g.beginPath();g.arc(x,y,e.r,0,TAU);g.fill();}g.globalAlpha=1;}
function scFire(g,x,y,s,t){/* 장작 + 불꽃(주황~금, 적색 금지) */
 g.save();g.translate(x,y);g.fillStyle='#3a2a1e';for(const a of[-.35,.35,0]){g.save();g.rotate(a);g.fillRect(-26*s,-4*s,52*s,8*s);g.restore();}
 g.globalCompositeOperation='lighter';
 for(let i=0;i<4;i++){const fl=Math.sin(t*9+i*1.7)*.12+Math.sin(t*13+i)*.08,hh=(34-i*6)*s*(1+fl),ww=(18-i*3)*s;
  g.fillStyle=['rgba(232,132,58,.55)','rgba(240,150,60,.6)','rgba(242,198,109,.65)','rgba(255,236,190,.8)'][i];
  g.beginPath();g.moveTo(-ww,0);g.quadraticCurveTo(-ww*.6,-hh*.6,Math.sin(t*7+i)*4*s,-hh);g.quadraticCurveTo(ww*.6,-hh*.6,ww,0);g.closePath();g.fill();}
 g.restore();}
function scGlow(g,x,y,R,a,col){const gr=g.createRadialGradient(x,y,0,x,y,R);gr.addColorStop(0,col||`rgba(232,132,58,${a})`);gr.addColorStop(1,'rgba(232,132,58,0)');g.fillStyle=gr;g.beginPath();g.arc(x,y,R,0,TAU);g.fill();}
function scDark(g,w,h,cx,cy,R,a){/* 빛의 원 바깥 어둠(완전 검정 금지) */
 const gr=g.createRadialGradient(cx,cy,R*.55,cx,cy,R*1.35);gr.addColorStop(0,'rgba(11,10,13,0)');gr.addColorStop(.6,`rgba(11,10,13,${a*.6})`);gr.addColorStop(1,`rgba(11,10,13,${a})`);g.fillStyle=gr;g.fillRect(0,0,w,h);}
const scEyes=Array.from({length:9},(_,i)=>({a:i/9*TAU+rand(-.2,.2),d:rand(1.12,1.4),ph:rand(0,9),bl:rand(3,7)}));
function scDrawEyes(g,cx,cy,R,t,sx){for(const e of scEyes){const a=e.a+Math.sin(t*.07+e.ph)*.05,x=cx+Math.cos(a)*R*e.d*(sx||1),y=cy+Math.sin(a)*R*e.d*.62;const k=(t+e.ph)%e.bl;if(k<.18)continue;
 g.globalAlpha=.55+.25*Math.sin(t*2+e.ph);g.fillStyle=SC_COL.eye;g.beginPath();g.arc(x-5,y,1.8,0,TAU);g.arc(x+5,y,1.8,0,TAU);g.fill();}g.globalAlpha=1;}
/* 캐릭터 그림(대기·달리기). 그림이 아직 안 불렸으면 false */
function scChar(g,cls,anim,fr,ang,x,y,H,alpha){const n=cls+'_'+anim,M=ATL_M[n];if(!M)return false;return drawAtl(n,fr%M.f,ang,x,y,H,{alpha:alpha==null?1:alpha,full:1});}

/* ---------- 화면 틀 ---------- */
class Screen{
 constructor(name,elId){this.name=name;this.elId=elId;this.t=0;}
 enter(){this.t=0;if(this.elId)show(this.elId);}
 exit(){if(this.elId)hide(this.elId);}
 update(dt){this.t+=dt;}
 draw(g,w,h,dt){}
 key(e){return false;}
 pointer(x,y,e){return false;}
}
const Screens={map:{},cur:null,
 add(s){this.map[s.name]=s;return s;},
 go(n,o){if(this.cur)this.cur.exit();this.cur=this.map[n]||null;if(this.cur)this.cur.enter(o);},
 leave(){if(this.cur)this.cur.exit();this.cur=null;},
 get name(){return this.cur?this.cur.name:null;},
 frame(dt){if(!this.cur)return false;this.cur.update(dt);hudSpace(true);try{this.cur.draw(ctx,RVW,RVH,dt);}finally{hudSpace(false);}return true;},
 /* 계정 상태가 바뀌면(로그인·로그아웃) 알맞은 화면으로 */
 acctChanged(){if(state!=='menu')return;const need=acctOnline()&&!ACCT.a;if(need&&this.name!=='login')this.go('login');else if(!need&&this.name==='login')this.go('lobby');else if(this.cur&&this.cur.refresh)this.cur.refresh();}};

/* 타이틀 배경(로그인·로비 공용): 잿빛 하늘, 무너진 성채, 저 멀리 심연 가장자리의 야영지 불빛 */
function drawTitleBg(g,w,h,t,dt){
 scSky(g,w,h,t);scRuins(g,w,h*.78,.22,'#1a1719',7);
 const fx=w*.68,fy=h*.7;scGlow(g,fx,fy,Math.min(w,h)*.32,.32);
 g.fillStyle='#0d0b0d';g.beginPath();g.ellipse(fx,fy+h*.07,w*.34,h*.06,0,0,TAU);g.fill();/* 심연의 구멍 */
 scGlow(g,fx,fy+h*.08,w*.2,.12,'rgba(150,70,30,.25)');
 scRuins(g,w,h,.12,'#100e10',31);scFire(g,fx,fy,.9,t);scEmbers(g,w,h,dt);
 const v=g.createRadialGradient(w/2,h/2,Math.min(w,h)*.3,w/2,h/2,Math.max(w,h)*.75);v.addColorStop(0,'rgba(0,0,0,0)');v.addColorStop(1,'rgba(0,0,0,.6)');g.fillStyle=v;g.fillRect(0,0,w,h);}

/* ---------- 1. 로그인 ---------- */
class LoginScreen extends Screen{
 constructor(){super('login','scrLogin');}
 enter(){super.enter();$('acctOv').classList.add('gate');show('acctOv');$('acctLocal').style.display=acctOnline()?'none':'';
  try{acctPane(/[?&]join\b/.test(location.search)?'sign':'login');}catch(e){}}
 exit(){super.exit();$('acctOv').classList.remove('gate');hide('acctOv');}
 draw(g,w,h,dt){drawTitleBg(g,w,h,this.t,dt);}
}
/* ---------- 2. 로비 ---------- */
class LobbyScreen extends Screen{
 constructor(){super('lobby','scrLobby');}
 enter(){super.enter();this.refresh();}
 refresh(){acctUI();sndLabels();const c=CLASSES[meta.set.cls];$('lbCamp').style.display=c?'':'none';if(c)$('lbCamp').textContent=`야영지로 · ${c.name} · ${CLASS_LORE[meta.set.cls].org}`;}
 key(e){if(e.code==='Enter'){$('lbStart').click();return true;}return false;}
 draw(g,w,h,dt){drawTitleBg(g,w,h,this.t,dt);}
}
/* ---------- 3. 모닥불 클래스 선택 ---------- */
class SelectScreen extends Screen{
 constructor(){super('select','scrSelect');this.pos={};this.hit=[];}
 enter(){super.enter();this.render();}
 setCls(c){if(!CLASSES[c])return;if(selCls!==c){selCls=c;selWT=CLS_WT[c].includes(meta.set.wt)?meta.set.wt:CLS_WT[c][0];this.pick=this.t;}this.render();}
 render(){const c=CLASSES[selCls],L=CLASS_LORE[selCls],gen=meta.set.gen[selCls]||'m';
  $('selTabs').innerHTML=CLS_ORDER.map((k,i)=>`<button type="button" class="btn ghost${k===selCls?' on':''}" data-scls="${k}">${i+1} · ${CLASSES[k].name}</button>`).join('');
  $('selName').innerHTML=`${c.name} <small>· ${L.org}</small>`;$('selQuote').textContent=`“${L.q}”`;$('selDesc').textContent=L.d;
  $('selStat').innerHTML=`체력 ${c.hp} · 이동기 ${DASH[selCls].n} <span class="sub">(${DASH[selCls].d})</span>`;
  $('selGen').innerHTML=[['m','남'],['f','여']].map(([k,n])=>`<button type="button" class="btn ghost${k===gen?' on':''}" data-gen="${k}">${n}</button>`).join('')+'<small class="sub">외형 그림 준비 중 — 지금은 같은 모습</small>';
  $('selWT').innerHTML=CLS_WT[selCls].map(x=>{const W=WTYPES[x],u=ultInfo(x);return`<button type="button" class="card${x===selWT?' sel':''}" data-swt="${x}"><b>${W.n}</b><small>기본 공격 · ${W.ba.n}</small><small style="color:${SC_COL.gold}">궁극기 · ${u.n}</small></button>`;}).join('');}
 confirm(){selSave();SFX('ui');Screens.go('camp',{from:'select'});}
 key(e){const i=CLS_ORDER.indexOf(selCls);
  if(/^Digit[1-3]$/.test(e.code)){this.setCls(CLS_ORDER[+e.code.slice(5)-1]);return true;}
  if(e.code==='ArrowLeft'||e.code==='KeyA'){this.setCls(CLS_ORDER[(i+2)%3]);return true;}
  if(e.code==='ArrowRight'||e.code==='KeyD'){this.setCls(CLS_ORDER[(i+1)%3]);return true;}
  if(e.code==='Enter'){this.confirm();return true;}if(e.code==='Escape'){Screens.go('lobby');return true;}return false;}
 pointer(x,y){for(const b of this.hit)if(x>b.x-b.w/2&&x<b.x+b.w/2&&y>b.y-b.h&&y<b.y){this.setCls(b.cls);return true;}return false;}
 draw(g,w,h,dt){const t=this.t,wide=w>900,fx=wide?w*.36:w*.5,fy=wide?h*.6:h*.36,s=Math.max(.6,Math.min(1.5,h/850)),R=Math.min(wide?w*.36:w*.5,h*.45);
  g.fillStyle='#120f0f';g.fillRect(0,0,w,h);
  const gr=g.createRadialGradient(fx,fy,0,fx,fy,R*1.4);gr.addColorStop(0,'#3a2f26');gr.addColorStop(.5,'#211b17');gr.addColorStop(1,'#110e0e');g.fillStyle=gr;g.fillRect(0,0,w,h);
  /* 둘레의 폐허 돌·통나무 의자 */
  g.fillStyle='#2a221c';for(let i=0;i<10;i++){const a=i/10*TAU+.3,x=fx+Math.cos(a)*R*.95,y=fy+Math.sin(a)*R*.5;g.beginPath();g.ellipse(x,y,22*s,10*s,a,0,TAU);g.fill();}
  scGlow(g,fx,fy-10*s,R*1.05,.38);
  /* 세 빛 도둑: 불을 바라보고 둘러섬, 고른 인물은 한 걸음 앞으로 */
  const seats={warrior:[-.62,.06],ranger:[0,-.5],mage:[.62,.06]},list=[];
  for(const k of CLS_ORDER){const se=seats[k],sel=k===selCls,p=this.pos[k]||(this.pos[k]={k:0});p.k+=((sel?1:0)-p.k)*Math.min(1,dt*6);
   const x=fx+se[0]*R*(1-.18*p.k),y=fy+se[1]*R*.55*(1-.25*p.k)+12*s,ang=Math.atan2(fy-y,fx-x);list.push({k,x,y,ang,p,sel});}
  list.sort((a,b)=>a.y-b.y);this.hit=[];
  const back=list.filter(c=>c.y<fy),front=list.filter(c=>c.y>=fy);
  const drawC=c=>{const H=(c.k==='warrior'?190:c.k==='mage'?160:170)*s*(1+.1*c.p.k);g.fillStyle='rgba(0,0,0,.45)';g.beginPath();g.ellipse(c.x,c.y+3,30*s,10*s,0,0,TAU);g.fill();
   if(c.sel){g.globalAlpha=.5+.2*Math.sin(t*3);g.strokeStyle=SC_COL.gold;g.lineWidth=2;g.beginPath();g.ellipse(c.x,c.y+3,38*s,13*s,0,0,TAU);g.stroke();g.globalAlpha=1;}
   const ok=scChar(g,c.k,'idle',Math.floor(t*6),c.sel?Math.PI/2:c.ang,c.x,c.y,H,c.sel?1:.72);
   if(!ok){g.fillStyle='#4a4038';g.fillRect(c.x-14*s,c.y-H*.8,28*s,H*.8);}
   if(!c.sel){g.globalAlpha=.35;g.fillStyle='#0b0a0d';g.beginPath();g.ellipse(c.x,c.y-H*.45,26*s,H*.5,0,0,TAU);g.fill();g.globalAlpha=1;}
   /* 무기의 룬 그릇: 고른 인물만 빛남 */
   if(c.sel){const rx=c.x+(c.k==='mage'?16:12)*s,ry=c.y-H*(c.k==='mage'?.92:.5),pu=.6+.4*Math.sin(t*4);scGlow(g,rx,ry,18*s*pu+6,.9,`rgba(242,198,109,${.55*pu})`);g.fillStyle='#fff6dc';g.beginPath();g.arc(rx,ry,2.4*s,0,TAU);g.fill();}
   g.textAlign='center';g.font=`${c.sel?800:600} ${Math.round(14*s)}px "Noto Sans KR",sans-serif`;g.fillStyle=c.sel?SC_COL.warm:'rgba(232,220,196,.55)';g.fillText(CLASSES[c.k].name,c.x,c.y+28*s);
   this.hit.push({cls:c.k,x:c.x,y:c.y+30*s,w:90*s,h:H+30*s});};
  back.forEach(drawC);scFire(g,fx,fy,1.3*s,t);scEmbers(g,w,h,dt,fx,fy,180*s);front.forEach(drawC);
  scDark(g,w,h,fx,fy,R*1.05,.85);scDrawEyes(g,fx,fy,R,t,1.6);
  g.textAlign='left';g.font=`800 ${Math.round(18*s)}px "Nanum Myeongjo",serif`;g.fillStyle='rgba(232,220,196,.8)';g.fillText('모닥불 · 누가 내려갈 것인가',18,34);}
}
/* ---------- 4. 잿불 야영지 (걸어 다니는 메뉴) ---------- */
class CampScreen extends Screen{
 constructor(){super('camp','scrCamp');this.p={x:CAMP.fac[1].x+40,y:CAMP.fac[1].y+60,ang:Math.PI/2,mv:false,ph:0};this.goal=null;this.near=null;this.panel=null;}
 get stage(){return Math.max(1,Math.min(CAMP.stages.length,CAMP.stage|0));}
 get lightR(){return CAMP.lightR[this.stage-1];}
 enter(o){super.enter();if(o&&o.from==='run'){const f=this.fac('torch');this.p.x=f.x;this.p.y=f.y+110;}else if(o&&o.from==='select'){const f=this.fac('fire');this.p.x=f.x+50;this.p.y=f.y+70;}
  this.goal=null;this.closePanel();this.refresh();}
 exit(){super.exit();this.closePanel();}
 refresh(){$('campWho').textContent=`${CLASSES[selCls].name} · ${CLASS_LORE[selCls].org} · ${WTYPES[selWT].n}`;$('campEmber').innerHTML=`잿불 <b>${meta.souls}</b>`;
  $('campStage').textContent=`빛 ${this.stage}단계 · ${CAMP.stages[this.stage-1]}`;}
 fac(id){return CAMP.fac.find(f=>f.id===id);}
 open(id){const f=this.fac(id);if(!f)return;this.goal=null;
  if(f.st>this.stage){toast(`<b>${f.n}</b> — 아직 어둠 속에 있습니다 · 야영지 빛 ${f.st}단계에서 드러납니다`);return;}
  if(id==='fire'){Screens.go('select');return;}
  if(id==='torch')this.showPanel('룬 횃불 · 불의 맹세','심연에서 가져온 잿불을 바쳐 맹세를 맺습니다. 맹세는 다음 원정부터 계속 이어집니다.','torch');
  else if(id==='stairs')this.showPanel('심연의 계단','구멍 가장자리의 돌계단 아래로 묻힌 도시의 불빛이 희미하게 보입니다.','stairs');}
 showPanel(title,sub,kind){this.panel=kind;$('campPTitle').textContent=title;$('campPSub').textContent=sub;
  $('campPTorch').style.display=kind==='torch'?'':'none';$('campPStairs').style.display=kind==='stairs'?'':'none';
  if(kind==='stairs')$('campGoTxt').innerHTML=`<b>${CLASSES[selCls].name}</b> · ${CLASS_LORE[selCls].org} · <b>${WTYPES[selWT].n}</b><br><span class="sub">궁극기 ${ultInfo(selWT).n} · 시작 스킬은 내려가서 3개 중 하나를 고릅니다</span>`;
  if(kind==='torch')renderMenu();show('campPanel');}
 closePanel(){this.panel=null;hide('campPanel');}
 key(e){if(this.panel){if(e.code==='Escape'){this.closePanel();return true;}if(this.panel==='stairs'&&e.code==='Enter'){startExpedition();return true;}return false;}
  if((e.code==='KeyE'||e.code==='Enter'||e.code==='Space')&&this.near){this.open(this.near.id);return true;}
  if(e.code==='Escape'){Screens.go('lobby');return true;}return false;}
 toWorld(x,y){return{x:(x-this.vw/2)/this.sc+this.cx,y:(y-this.vh/2)/this.sc+this.cy};}
 pointer(x,y){if(this.panel)return false;const p=this.toWorld(x,y);
  const f=CAMP.fac.find(f=>Math.hypot(f.x-p.x,f.y-p.y)<f.r+26);
  if(f){if(f.st>this.stage){this.open(f.id);return true;}this.goal={x:f.x,y:f.y+f.r+30,fac:f.id};}else this.goal={x:p.x,y:p.y};return true;}
 solid(x,y){const T=CAMP.torch;if(Math.hypot(x-T[0],y-T[1])>CAMP.walkR)return true;for(const f of CAMP.fac){if(f.st>this.stage)continue;if(Math.hypot(x-f.x,(y-f.y)*1.4)<f.r*.8)return true;}return false;}
 update(dt){super.update(dt);const p=this.p;let mx=0,my=0;
  if(!this.panel){if(keys.has('KeyW')||keys.has('ArrowUp'))my--;if(keys.has('KeyS')||keys.has('ArrowDown'))my++;if(keys.has('KeyA')||keys.has('ArrowLeft'))mx--;if(keys.has('KeyD')||keys.has('ArrowRight'))mx++;}
  if(mx||my)this.goal=null;else if(this.goal){const dx=this.goal.x-p.x,dy=this.goal.y-p.y,l=Math.hypot(dx,dy);if(l<8){const g=this.goal;this.goal=null;if(g.fac)this.open(g.fac);}else{mx=dx/l;my=dy/l;}}
  const l=Math.hypot(mx,my);p.mv=l>0;if(l>0){mx/=l;my/=l;p.ang=Math.atan2(my,mx);const sp=CAMP.speed*dt;
   /* 막히면 옆으로 돌아감(±45°·±90°), 그래도 막히면 축별로 미끄러짐 */
   let moved=false;for(const da of[0,.79,-.79,1.57,-1.57]){const c=Math.cos(da),sn=Math.sin(da),dx=mx*c-my*sn,dy=mx*sn+my*c;if(!this.solid(p.x+dx*sp,p.y+dy*sp)){p.x+=dx*sp;p.y+=dy*sp;p.ang=Math.atan2(dy,dx);moved=true;break;}}
   if(!moved){if(!this.solid(p.x+mx*sp,p.y))p.x+=mx*sp;else if(!this.solid(p.x,p.y+my*sp))p.y+=my*sp;else if(this.goal)this.goal=null;}p.ph=(p.ph+dt*12)%8;}
  this.near=null;let bd=1e9;for(const f of CAMP.fac){const d=Math.hypot(f.x-p.x,f.y-p.y)-f.r;if(d<70&&d<bd){bd=d;this.near=f;}}}
 draw(g,w,h,dt){const t=this.t,p=this.p,T=CAMP.torch,sc=Math.max(.6,Math.min(1.5,Math.min(w/980,h/700)));this.sc=sc;this.vw=w;this.vh=h;
  this.cx=clamp(p.x,w/2/sc,CAMP.W-w/2/sc);this.cy=clamp(p.y-40,h/2/sc,CAMP.H-h/2/sc);if(w/sc>CAMP.W)this.cx=CAMP.W/2;if(h/sc>CAMP.H)this.cy=CAMP.H/2;
  g.fillStyle='#0f0d0e';g.fillRect(0,0,w,h);
  g.save();g.translate(w/2,h/2);g.scale(sc,sc);g.translate(-this.cx,-this.cy);
  /* 땅: 다진 흙 + 바퀴·발자국 길 */
  const gr=g.createRadialGradient(T[0],T[1],0,T[0],T[1],CAMP.walkR*1.5);gr.addColorStop(0,'#3a2f26');gr.addColorStop(.6,'#2a221c');gr.addColorStop(1,'#16120f');g.fillStyle=gr;g.fillRect(0,0,CAMP.W,CAMP.H);
  if(!this.dirt){this.dirt=[];let k=17;const rn=()=>{k=(k*9301+49297)%233280;return k/233280;};for(let i=0;i<420;i++)this.dirt.push([rn()*CAMP.W,rn()*CAMP.H,rn()*2.4+.6,rn()]);}
  for(const d of this.dirt){g.fillStyle=d[3]<.5?'rgba(0,0,0,.25)':'rgba(120,100,80,.12)';g.fillRect(d[0],d[1],d[2],d[2]);}
  g.strokeStyle='rgba(90,72,55,.22)';g.lineWidth=30;g.lineCap='round';for(const f of CAMP.fac){if(f.id==='torch')continue;g.beginPath();g.moveTo(T[0],T[1]);g.lineTo(f.x,f.y);g.stroke();}
  /* 바깥 폐허 담: 돌·목재로 지은 요새 벽(천막촌 아님) */
  for(let i=0;i<44;i++){const a=i/44*TAU,x=T[0]+Math.cos(a)*(CAMP.walkR+46),y=T[1]+Math.sin(a)*(CAMP.walkR+46)*.8;if(i%11===5)continue;
   if(i%3===0){g.fillStyle='#2e2621';g.beginPath();g.ellipse(x,y,30,14,a,0,TAU);g.fill();g.fillStyle='rgba(255,255,255,.05)';g.beginPath();g.ellipse(x-4,y-4,18,6,a,0,TAU);g.fill();}
   else{g.fillStyle='#2a1f18';g.fillRect(x-5,y-34,10,36);g.fillStyle='#3b2c21';g.beginPath();g.moveTo(x-5,y-34);g.lineTo(x,y-44);g.lineTo(x+5,y-34);g.fill();}}
  /* 상자·항아리·통나무 더미: 사람이 사는 흔적 */
  for(const [px,py,i,hh] of [[690,560,10,34],[925,575,8,30],[948,600,9,26],[975,860,8,28],[520,690,9,26],[1060,640,10,32]])drawProp('grave',i,px,py,hh);
  /* 시설: 그리는 순서는 y 기준 */
  const items=CAMP.fac.map(f=>({y:f.y,f}));items.push({y:p.y,me:1});items.sort((a,b)=>a.y-b.y);
  for(const it of items){if(it.me)this.drawMe(g,t);else this.drawFac(g,it.f,t);}
  scEmbers(g,w,h,dt,T[0],T[1]-40,260);
  /* 어둠: 빛 단계 반지름 밖 */
  g.restore();
  const sx=(T[0]-this.cx)*sc+w/2,sy=(T[1]-this.cy)*sc+h/2,R=this.lightR*sc;
  scDark(g,w,h,sx,sy,R,.8);scDrawEyes(g,sx,sy,R*1.05,t,1.25);
  /* 잠긴 시설 이름은 어둠 위에 흐리게 */
  g.textAlign='center';for(const f of CAMP.fac){const x=(f.x-this.cx)*sc+w/2,y=(f.y-this.cy)*sc+h/2,lock=f.st>this.stage,nr=this.near===f;
   g.font=`${nr?800:700} ${Math.round(15*Math.max(.9,sc))}px "Noto Sans KR",sans-serif`;g.lineWidth=4;g.strokeStyle='rgba(0,0,0,.85)';
   const y0=y-({torch:178,fire:86,stairs:f.r*.75,gate:165}[f.id]||150)*sc;const t1=lock?`${f.n} · 어둠 속`:f.n,t2=lock?`빛 ${f.st}단계에서 드러남`:nr?`E · ${f.sub}`:f.sub;
   g.globalAlpha=lock?.45:1;g.strokeText(t1,x,y0);g.fillStyle=lock?'#a39a8c':nr?SC_COL.warm:'#e8dcc4';g.fillText(t1,x,y0);
   g.font=`600 ${Math.round(12*Math.max(.9,sc))}px "Noto Sans KR",sans-serif`;g.strokeText(t2,x,y0+17);g.fillStyle=nr?SC_COL.gold:'#a39a8c';g.fillText(t2,x,y0+17);g.globalAlpha=1;}
  if(this.goal){const gx=(this.goal.x-this.cx)*sc+w/2,gy=(this.goal.y-this.cy)*sc+h/2;g.globalAlpha=.6;g.strokeStyle=SC_COL.gold;g.lineWidth=2;g.beginPath();g.ellipse(gx,gy,14,6,0,0,TAU);g.stroke();g.globalAlpha=1;}}
 drawMe(g,t){const p=this.p,H=selCls==='warrior'?84:selCls==='mage'?68:72;g.fillStyle='rgba(0,0,0,.45)';g.beginPath();g.ellipse(p.x,p.y+2,18,7,0,0,TAU);g.fill();
  g.shadowColor='rgba(255,226,190,.55)';g.shadowBlur=7;const ok=scChar(g,selCls,p.mv?'run':'idle',p.mv?Math.floor(p.ph):Math.floor(t*6),p.ang,p.x,p.y,H);g.shadowBlur=0;g.shadowColor='transparent';
  if(!ok){g.fillStyle='#8a7a66';g.fillRect(p.x-9,p.y-H*.8,18,H*.8);}}
 drawFac(g,f,t){const x=f.x,y=f.y,lock=f.st>this.stage;g.save();if(lock)g.globalAlpha=.75;
  if(f.id==='torch'){scGlow(g,x,y-70,170,.45);g.fillStyle='#3d3530';g.beginPath();g.ellipse(x,y,f.r,f.r*.45,0,0,TAU);g.fill();g.fillStyle='#4d433b';g.fillRect(x-20,y-80,40,80);g.fillStyle='#2e2723';g.fillRect(x-30,y-92,60,14);
   scFire(g,x,y-92,1.7,t);/* 룬 문자(태양핵 + 줄기 + 빛살) */const pu=.7+.3*Math.sin(t*2.2);g.strokeStyle=`rgba(242,198,109,${pu})`;g.lineWidth=2.5;g.beginPath();g.moveTo(x,y-70);g.lineTo(x,y-18);g.moveTo(x,y-50);g.lineTo(x-9,y-40);g.moveTo(x,y-38);g.lineTo(x+9,y-28);g.stroke();g.fillStyle=`rgba(255,246,220,${pu})`;g.beginPath();g.arc(x,y-60,4,0,TAU);g.fill();}
  else if(f.id==='fire'){g.fillStyle='#2c241e';for(let i=0;i<3;i++){const a=i/3*TAU-.6;g.save();g.translate(x+Math.cos(a)*62,y+Math.sin(a)*30);g.rotate(a+Math.PI/2);g.fillRect(-28,-7,56,14);g.restore();}
   g.fillStyle='#3a312a';g.beginPath();g.ellipse(x,y,32,13,0,0,TAU);g.fill();scGlow(g,x,y-14,110,.35);scFire(g,x,y-4,1.1,t);}
  else if(f.id==='stairs'){g.fillStyle='#3a3029';g.beginPath();g.ellipse(x,y,f.r*1.35,f.r*.62,0,0,TAU);g.fill();
   const gr=g.createRadialGradient(x,y+10,4,x,y+10,f.r*1.2);gr.addColorStop(0,'#3a1c12');gr.addColorStop(.45,'#140c0b');gr.addColorStop(1,'#0b0a0d');g.fillStyle=gr;g.beginPath();g.ellipse(x,y,f.r*1.18,f.r*.5,0,0,TAU);g.fill();
   g.strokeStyle='rgba(120,100,85,.5)';g.lineWidth=3;for(let i=0;i<5;i++){g.beginPath();g.ellipse(x+f.r*.45,y-6+i*7,26-i*3,6-i*.6,0,Math.PI*.1,Math.PI*.9);g.stroke();}
   g.globalAlpha=(lock?.75:1)*(.35+.15*Math.sin(t*1.3));g.fillStyle='#a8532a';for(let i=0;i<6;i++){g.beginPath();g.arc(x-30+i*13,y+4+Math.sin(i*2)*5,1.6,0,TAU);g.fill();}g.globalAlpha=lock?.75:1;}
  else{/* 대장간·기록실·행상인·순례자의 문: 폐허 자재로 지은 건물 실루엣 */const bw=f.id==='gate'?110:120,bh=f.id==='gate'?110:80;
   g.fillStyle='#2b241f';g.fillRect(x-bw/2,y-bh,bw,bh);g.fillStyle='#3a3029';g.beginPath();g.moveTo(x-bw/2-12,y-bh);g.lineTo(x,y-bh-40);g.lineTo(x+bw/2+12,y-bh);g.closePath();g.fill();
   g.fillStyle='#120f0f';g.fillRect(x-14,y-38,28,38);if(f.id==='forge'){g.fillStyle='#463c34';g.fillRect(x+bw/2-6,y-26,34,14);}
   if(f.id==='gate'){g.strokeStyle='#4a3f37';g.lineWidth=8;g.beginPath();g.arc(x,y-bh+10,40,Math.PI,0);g.stroke();}}
  g.restore();}
}
function startExpedition(){selSave();Screens.leave();newRun(selCls,selWT);hide('menu');$('touch').classList.add('show');state='play';openStartPick();}

Screens.add(new LoginScreen());Screens.add(new LobbyScreen());Screens.add(new SelectScreen());const CAMP_SCR=Screens.add(new CampScreen());
/* 화면 버튼 연결 */
$('lbStart').addEventListener('click',()=>Screens.go('select'));
$('lbCamp').addEventListener('click',()=>{if(CLASSES[meta.set.cls]){selCls=meta.set.cls;selWT=CLS_WT[selCls].includes(meta.set.wt)?meta.set.wt:CLS_WT[selCls][0];Screens.go('camp');}});
$('acctLocal').addEventListener('click',()=>Screens.go('lobby'));
$('scrSelect').addEventListener('click',e=>{const sc=Screens.map.select,c=e.target.closest('[data-scls]'),gb=e.target.closest('[data-gen]'),wb=e.target.closest('[data-swt]');
 if(c)sc.setCls(c.dataset.scls);else if(gb){meta.set.gen[selCls]=gb.dataset.gen;saveMeta();sc.render();}else if(wb){selWT=wb.dataset.swt;sc.render();}
 else if(e.target.closest('#selGo'))sc.confirm();else if(e.target.closest('#selBack'))Screens.go('lobby');});
$('campLobby').addEventListener('click',()=>Screens.go('lobby'));
$('campClose').addEventListener('click',()=>CAMP_SCR.closePanel());
$('campGo').addEventListener('click',()=>startExpedition());
addEventListener('keydown',e=>{if(state!=='menu'||!Screens.cur)return;if(e.target&&e.target.closest&&e.target.closest('input,textarea'))return;if(Screens.cur.key(e))e.preventDefault();});
cv.addEventListener('pointerdown',e=>{if(state!=='menu'||!Screens.cur)return;if(Screens.cur.pointer(e.clientX,e.clientY,e))e.preventDefault();});
/* 계정 화면 안의 '로그인 후' 알림, 원정 뒤 야영지로 */
setTimeout(()=>{try{$('menu').classList.remove('on');$('loginLog').textContent=LOGLINE;$('lobbyLog').textContent=LOGLINE;$('lbVer').textContent=$('verTag').textContent;$('lbAcct').appendChild($('acctRow'));$('campPTorch').appendChild($('soulTxt'));$('campPTorch').appendChild($('shop'));
 if(matchMedia('(pointer:coarse)').matches)$('campHint').textContent='시설이나 땅을 누르면 그곳으로 걸어갑니다 · 시설에 닿으면 열립니다';
 Screens.go(acctOnline()&&!ACCT.a?'login':'lobby');}catch(e){logErr('screens',e);}},0);
window.__abyss.Screens=Screens;window.__abyss.startExpedition=startExpedition;window.__abyss.CAMP_SCR=CAMP_SCR;
}
