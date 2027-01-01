// The one arena of each event in the look of the nine places (approved by Wesley, 2026-12-28). Needs ambientes.js, drummer.js, hunt_bosses.png.
// o.units: with units, for a picture to look at. o.area [x, y, w, h]: the part of the field in S for the game, wider than any
// screen, without what the game draws itself (units, gates, banners, darkness, fire, sparks). o.floor: only the floor of the Hunt.
// Same measures as the game: roads, spots and circles come from balance.json "events" (window.EVB).
(()=>{
const{ground,sprite,fbm,vn,vor,V,hx,mix,ss,h2,rng,INK,INKR,limb,poly,rect,circ,ell,line,sh,cast,puff,rot,skullTop,lw}=AMB.lib,TAU=6.2832;
const segD=(x,y,a,b,c,e)=>{const dx=c-a,dy=e-b,l=dx*dx+dy*dy,u=l?Math.max(0,Math.min(1,((x-a)*dx+(y-b)*dy)/l)):0;return Math.hypot(x-a-u*dx,y-b-u*dy)};
const base=(k,over,seed)=>({k,a:{...AMB.A[k],...over,seed},ponds:[],clear:[],fields:[],land:[],L:{extra:[],routes:[]}});
function kit(M,g,Z){const at=(x,y,s,f,r=0)=>{g.save();g.translate((x-M.ox)*Z,(y-M.oy)*Z);g.rotate(r);g.scale(s*Z,s*Z);f(g);g.restore()};
 const put=(n,x,y,s,v=0,k=M.k)=>{const z=sprite(n,v,k,s,Z,'clear');g.drawImage(z.c,(x-M.ox)*Z-z.S/2,(y-M.oy)*Z-z.S/2)};
 const im=(n,i,x,y,s)=>{const m=ATL[n],c=m.size,z=c*s*Z/m.k,col=Math.round(IMG[n].width/c);g.drawImage(IMG[n],(i%col)*c,(i/col|0)*c,c,c,(x-M.ox)*Z-z/2,(y-M.oy)*Z-z/2,z,z)};
 const glow=(x,y,r,c,al)=>{const X=(x-M.ox)*Z,Y=(y-M.oy)*Z,q=g.createRadialGradient(X,Y,0,X,Y,r*Z);q.addColorStop(0,`rgba(${c},${al})`);q.addColorStop(1,`rgba(${c},0)`);g.fillStyle=q;g.fillRect(X-r*Z,Y-r*Z,2*r*Z,2*r*Z)};
 const u=(id,x,y,r,rot=0,pose='')=>unitAt(g,id,(x-M.ox)*Z,(y-M.oy)*Z,r*Z,rot,pose);
 return{at,put,im,glow,u}}
const unitAt=(g,id,x,y,r,rot,pose)=>unit(g,'ember',id,x,y,r,rot,{pose});
// a foot of field stones under every tower spot; empty spots show only the stones
const foot=(K,x,y,r,c1,c2)=>K.at(x,y,r,g=>{lw(.07);const R=rng((x*31+y*17)|0);g.fillStyle='rgba(10,12,16,.3)';g.beginPath();g.ellipse(.1,.12,1.16,1.12,0,0,TAU);g.fill();for(let i=0;i<9;i++){const a=i/9*TAU+R()*.2;ell(g,Math.cos(a)*.86,Math.sin(a)*.86,.34,.26,i%2?c1:c2,1,a+1.571)}ell(g,0,0,.68,.68,c1);line(g,[[-.3,-.1],[.05,.05],[.1,.35]],'rgba(13,15,18,.35)',.06)});
const arrowG=(K,x,y,a)=>K.at(x,y,1,g=>{lw(.05);g.fillStyle='rgba(10,12,16,.3)';g.beginPath();g.ellipse(.22,.13,.34,.05,.53,0,TAU);g.fill();rot(g,a,()=>{line(g,[[0,0],[.62,0]],INK,.13);line(g,[[0,0],[.6,0]],'#a9835a',.06);for(const s of[-1,1])poly(g,[[.42,0],[.52,s*.13],[.74,s*.13],[.64,0]],'#d8d2c2',.7)});circ(g,0,0,.07,'#2e2620',.5)});
// sharpened stakes on a log, from above
const stakes=(K,x,y,a,n=5)=>K.at(x,y,1,g=>{lw(.08);cast(g,[[-.2,-.9,.35,.9,.35]]);rot(g,a,()=>{const w=n*.2;for(let i=0;i<n;i++){const u=-w+.2+i*.4,s=i%2?1:-1;poly(g,[[u-.11,-.62*s],[u+.11,-.62*s],[u+.1,.5*s],[u,.86*s],[u-.1,.5*s]],i%2?'#a5815b':'#8a6a4b')}limb(g,[[-w,0],[w,0]],'#7b5d41',.2);for(const u of[-w*.6,w*.6])line(g,[[u,-.13],[u,.13]],'#d8c9a0',.1)})});
const tent=(K,x,y,s,a,c)=>K.at(x,y,s,g=>{lw(.07);g.save();g.translate(.22,.2);rot(g,a,()=>{g.fillStyle='rgba(10,12,16,.35)';g.fillRect(-1.3,-.95,2.6,1.9)});g.restore();rot(g,a,()=>{for(const[p,q]of[[-1.3,-.95],[1.3,-.95],[1.3,.95],[-1.3,.95]]){line(g,[[p*.95,q*.95],[p*1.2,q*1.22]],INK,.09);circ(g,p*1.2,q*1.22,.07,'#7b5d41',.6)}
 const e=(s)=>[[-1.3,0],[-1.3,s*.95],[-.45,s*.88],[.45,s*.95],[1.3,s*.95],[1.3,0]];poly(g,e(-1),c[0]);poly(g,e(1),c[1]);for(const u of[-.65,0,.65])line(g,[[u,-.86],[u,.86]],'rgba(13,15,18,.22)',.05);poly(g,[[.25,.2],[.75,.25],[.7,.62],[.3,.56]],c[2],.6);limb(g,[[-1.42,0],[1.42,0]],'#8a6a4b',.1)})});

// ---------- Castle Siege: the green fields in front of the castle, torn up by the war ----------
function siege(cv,Z,o){const c=EVB.castle,L=c.layout,M=base('campos',{drop:.45,edge:.4},31);[M.ox,M.oy]=o.area||[-4.75,-.2];const X=9;
 const segs=[];for(const r of L.routes)for(let i=1;i<r.pts.length;i++)segs.push([r.pts[i-1][0],i==1?-14:r.pts[i-1][1],...r.pts[i],r.w/2]);for(const e of L.extra)segs.push([...e.pts[0],...e.pts[1],e.w/2]);
 const raw=(x,y)=>{let d=99;for(const s of segs)d=Math.min(d,segD(x,y,s[0],s[1],s[2],s[3])-s[4]);return d};
 M.sd=raw;const PIT=[[-2.2,13.4,1.25],[20.6,9.2,1.35],[19.4,17.6,1.0],[-3.2,24.6,1.05]],BURN=[[10.3,15.2,1.3],[7.3,21.4,1.0],[14.6,9.4,.9]];M.clear=c.pads.filter(p=>p[1]<30);
 M.post=(x,y,d,q,e)=>{if(q===INKR)return null;const n=fbm(x*.7,y*.7,77),m=fbm(x*1.7,y*1.7,78);let r=q;
  if(d<0){// slabs of the castle's road: whole before the gate, broken farther up
   const ro=Math.floor(y/1.15),u=x/1.75+(ro%2?.5:0)+h2(ro,3,5)*.3,id=h2(Math.floor(u),ro,9),v=y/1.15-ro,g2=Math.min(Math.min(v,1-v)*1.15,Math.min(u-Math.floor(u),Math.ceil(u)-u)*1.75)+(m-.5)*.1;
   if(id<ss(8,25,y)*1.05-.12&&d<-.3&&g2>.04)r=g2<.1?mix(r,INKR,.55):hx(id>.55?'#a7a59b':id>.25?'#b4b2a6':'#9b998f');else if(n>.6&&d<-.25)r=mix(r,hx('#8b714f'),.8)}
  else if(n+ss(6,.3,d)*.12>.63&&d>.25)r=mix(r,hx('#9a8055'),.75);
  for(const p of BURN){const D=Math.hypot(x-p[0],y-p[1])/p[2]+(m-.5)*.9;if(D<1&&d<-.25)r=mix(r,hx('#4a4038'),.55*ss(1,.6,D))}// on the road only soot, no holes: the armies walk there
  for(const p of PIT){const D=Math.hypot(x-p[0],y-p[1])/p[2]+(m-.5)*.5;if(D<1.9){if(D<1){r=D>.93?INKR:D<.55?hx('#3b2f27'):hx('#57442f');if(D<.55&&m>.55)r=hx('#4a3a2d');const D2=Math.hypot(x-p[0],y-.3-p[1])/p[2]+(m-.5)*.5;if(D2>1&&D<.93)r=hx('#7a5f3f')}else if(D<1.22)r=mix(hx('#8a6d47'),r,.1);else r=mix(r,hx('#4c4433'),.5*ss(1.9,1.25,D))}}
  return[r,0]};
 const g=cv.getContext('2d'),em=document.createElement('canvas');em.width=cv.width;em.height=cv.height;ground(cv,em,Z,'campos','clear',M);const K=kit(M,g,Z);
 // the side of the orcs: cut down trees and stakes; the side of the castle keeps its trees
 for(const[n,x,y,s,v]of[['stump',-1.2,6.2,.75,1],['stump',19.9,4.6,.8,2],['stump',-3.2,9.2,.65,3],['stump',21.2,12.6,.7,4],['log',-2.9,6.9,1.2,1],['log',19.6,13.9,1.15,5],['stump',18.6,6.4,.6,6],['stone',21.6,6.6,.7,3],['stone',-.7,10.2,.6,5],['tuft',.2,14.9,.6,1],['tuft',18,14.9,.6,2],['tuft',5.35,4.6,.5,1],['tuft',12.7,5.2,.5,2],['flowers',-3.6,17.4,.8,1],['flowers',21,21.6,.8,2],['flowers',.2,29.1,.75,0],['flowers',18.6,24.7,.7,1],['stone',5.4,11.6,.55,1],['stone',12.6,11.3,.6,2]])K.put(n,x,y,s,v,n=='stump'||n=='log'?'floresta':'campos');
 for(const[n,x,y,s,v]of[['tree',-3.6,.8,1.5,1],['birch',21.4,1.6,1.3,2],['tree',22.3,15.4,1.5,3],['tree',-3.9,15.6,1.45,2],['tree',-2.9,19.9,1.6,4],['birch',-.6,18.3,1.2,1],['bush',.6,16.9,.8,3],['tree',20.8,19.6,1.55,0],['birch',18.9,20.9,1.15,4],['apple',21.9,24.5,1.4,1],['tree',20.2,27.6,1.6,5],['bush',18.4,28.9,.85,3],['tree',-3.7,28.1,1.55,6],['apple',-1,26.4,1.3,2],['bush',-.9,22.6,.8,2],['bush',5.35,2.6,.8,1],['bush',12.65,2.4,.8,4]])K.put(n,x,y,s,v,'campos');
 if(o.area){// the sides that only wide screens show, and the wood behind the gate that only tall ones show
  const R=rng(23),far=[],near=[...PIT.map(p=>[p[0],p[1],p[2]+1])];for(let i=0;i<4000&&far.length<46;i++){const x=M.ox+R()*o.area[2],y=M.oy+R()*(29-M.oy),s=1.15+R()*.55;if((x>-5.6&&x<23.6&&y>-1.4)||raw(x,y)<s+.4||far.concat(near).some(p=>Math.hypot(p[0]-x,p[1]-y)<(p[2]+s)*1.15))continue;far.push([x,y,s,['tree','tree','birch','bush','apple'][R()*5|0],R()*7|0])}far.sort((a,b)=>a[1]-b[1]);for(const[x,y,s,n,v]of far)K.put(n,x,y,n=='bush'?s*.6:s,v,'campos')}
 for(const p of[[1.4,17.6,.75],[16.6,17.6,-.75],[-1.3,16.2,.2],[19.4,16.0,-.25]])stakes(K,...p);
 {const R=rng(9);for(let i=0;i<26;i++){const x=-4+R()*26,y=15+R()*14,d=raw(x,y);if(d<-.2||d<.8||c.pads.some(p=>Math.hypot(p[0]-x,p[1]-y)<2.2))continue;arrowG(K,x,y,-1.2+R()*.7)}}
 // castle wall: walk of slabs, merlons on the outer edge, gate in the middle, yard behind
 const by=30.4;const px=x=>(x-M.ox)*Z,py=y=>(y-M.oy)*Z,F=(x,y,w,h,c)=>{g.fillStyle=c;g.fillRect(px(x),py(y),w*Z,h*Z)};
 F(-11,by-.55,46,.6,'rgba(10,12,16,.28)');F(-11,by-.12,46,6,INK);F(-11,by,46,3.1,'#b4b8b6');for(let j=0;j<3;j++)for(let i=-7;i<19;i++){const x=i*1.6+(j%2)*.8-1,v=h2(i,j,4);F(x+.05,by+.06+j*1.03,1.5,.93,v>.66?'#c3c6c2':v>.33?'#b9bdba':'#a9adab');if(v>.8)F(x+.3,by+.4+j*1.03,.7,.07,'rgba(13,15,18,.25)')}
 for(let i=-5;i<26;i++){const x=-4.6+i*1.35;if(x>5.9&&x<11.4)continue;F(x-.1,by-.5,1.02,1.12,INK);F(x,by-.4,.82,.92,'#c6cac6');F(x,by-.4,.82,.22,'#dfe2dd')}
 F(-11,by+3.02,46,.12,INK);F(-11,by+3.14,46,5,'#8d918d');for(let j=0;j<4;j++)for(let i=-8;i<40;i++){const v=h2(i,j,8);F(-4.9+i*.85+(j%2)*.4,by+3.2+j*.6,.76,.52,v>.5?'#989c97':'#838782')}
 F(6.55,by-.75,4.9,4.3,INK);for(let i=0;i<8;i++)F(6.68+i*.59,by-.62,.51,4.04,['#8a6a4b','#7b5d41','#977655'][i%3]);for(const y of[by-.05,by+2.5]){F(6.62,y-.08,4.76,.42,INK);F(6.62,y,4.76,.26,'#5f656c');for(let i=0;i<7;i++)K.at(6.98+i*.68,y+.13,.09,g=>{lw(.4);circ(g,0,0,1,'#aeb4ba')})}
 if(!o.area)for(const x of[2.1,15.9])K.im('banners',28,x,by+.35,1.25);
 for(const p of c.pads){const wall=p[1]>30,y=p[1]+(wall?.45:0);foot(K,p[0],y,1.45,wall?'#a3a7a5':'#a9a493',wall?'#8f9391':'#928d7d')}
 if(o.area)return;
 // the fight
 for(const q of L.gates){g.save();g.scale(Z,Z);g.translate(q[0]-M.ox,.2);bones(g,q[1],0);g.restore()}
 for(const x of[.1,5.7,12.3,17.9])K.im('banners',(x*7|0)%24,x,3.75,1.0);
 if(o.units){const R=rng(5),us=[];const add=(id,x,y,r,rt,p)=>{if(raw(x,y)>-r-.15||us.some(u=>Math.hypot(u[1]-x,u[2]-y)<(u[3]+r)*1.05))return;us.push([id,x,y,r,rt,p])};add('champion',8.6,22.6,.78,.2,'hit');add('ranger',10.6,25.6,.78,-.1);add('stormcaller',7.4,26.6,.78,.1);add('brute',9.6,19.9,.68,Math.PI,'hit');
  for(let i=0;i<900&&us.length<46;i++){const x=1+R()*16,y=2.6+R()*17;add(['grunt','grunt','grunt','orc_archer','brute'][R()*5|0],x,y,.5,Math.PI+(R()-.5)*.4)}us.sort((a,b)=>a[2]-b[2]);for(const u of us)K.u(...u);
  for(const[i,id,r]of[[0,'ballista',1.2],[1,'cannon',1.3],[2,'arrow',1.05],[4,'spike',1.1]]){const p=c.pads[i];K.u(id,p[0],p[1]+(p[1]>30?.45:0),r)}}
 for(const p of EVB.siege.drummers)novo(g,'D',p==EVB.siege.drummers[0]?'hit':'wind',px(p[0]),py(p[1]),.66*Z);
 {const q=g.createLinearGradient(0,0,cv.width*.7,cv.height*.6);q.addColorStop(0,'rgba(255,238,190,.2)');q.addColorStop(1,'rgba(255,238,190,0)');g.fillStyle=q;g.fillRect(0,0,cv.width,cv.height)}
 for(const p of[PIT[1],PIT[0],PIT[2]])for(let i=0;i<4;i++)puff(g,px(p[0]+.3+i*.55),py(p[1]-.4-i*.75),(.6+i*.28)*Z,'70,66,64',.34-.07*i)}

// ---------- Warlord Hunt: inside a volcano of the lava lands ----------
function hunt(cv,Z,o){const h=EVB.hunt,[cx,cy]=h.hunt.center,FR=h.hunt.floor_r,LR=8.35,M=base('lava',{drop:.01,edge:.3},44);[M.ox,M.oy]=o.area||[0,-.15];M.clear=[];
 const ro=(x,y,s,k)=>(fbm(x*.45,y*.45,s)-.5)*k+(vn(x*1.8,y*1.8,s+1)-.5)*.16;const floor=(x,y)=>Math.hypot(x-cx,y-cy)-FR+ro(x,y,61,.7);M.sd=o.area&&!o.floor?()=>9:floor;
 const isle=(x,y)=>{let d=99;for(const p of h.pads)d=Math.min(d,Math.hypot(x-p[0],y-p[1])-1.62+(vn(x*1.3,y*1.3,66)-.5)*.55);return d},rim=(x,y)=>Math.hypot(x-cx,y-cy)-LR+ro(x,y,71,1.5);
 M.lava=(x,y)=>Math.max(rim(x,y),.05-M.sd(x,y),-isle(x,y));
 M.post=(x,y,d,q,e)=>{const I=isle(x,y),r=rim(x,y);if(d<0){// plates of the floor, the middle worn smooth, a ring the bosses scratched
   const D=Math.hypot(x-cx,y-cy);if(q===INKR)return null;let z=mix(q,hx('#a39593'),.35*ss(4.4,1.5,D+(fbm(x*.8,y*.8,5)-.5)*2));if(Math.abs(D-4.3-(vn(x,y,8)-.5)*.35)<.06&&vn(x*1.4,y*1.4,9)>.42)z=mix(z,INKR,.45);return[z,e*.8]}
  if(I<0){vor(x*1.0+5,y*1.1,33);let z=V[2]>.5?hx('#6b5f5f'):hx('#5f5455');if(V[1]<.05)z=mix(z,INKR,.5);if(I>-.13)z=INKR;else if(I>-.3)z=hx('#85787a');return[z,0]}
  const cl=(f,t)=>{const u=f(x,y-t);return u};
  if(r<0&&d>0){// faces of the rock where the lava lies lower than the ground above it
   const a=M.sd(x,y-.5),b=isle(x,y-.5),c=rim(x,y-.62);const m=Math.min(a,b,-c);if(m<0){let z=mix(hx('#38292a'),hx('#221a1c'),vn(x*2.4,y*.6,3)>.5?1:0);if(m>-.1)z=hx('#d9481a');return[z,m>-.1?.6:0]}return null}
  if(r>=0&&r<3.6){// the inner wall of the volcano in steps, like the volcanoes of the maps
   const T=[.42,1.25,2.2,3.2],w=(fbm(x*.55,y*.55,81)-.5)*1.1*ss(0,1,r),n=T.findIndex(t=>r+w<t);if(n<0)return null;const u=[...T].map(t=>Math.abs(r+w-t));if(r<.12)return[INKR,0];let z=hx(['#7b6c6b','#695b5b','#574b4c','#483d3f'][n]);if(Math.min(...u)<.055)z=INKR;else if(n&&r+w-T[n-1]<.3&&y>cy)z=mix(z,INKR,.3);else if(n<3&&T[n]-r-w<.3&&y<cy)z=mix(z,INKR,.3);if(e>.6&&r>.6)return[q,e];if(vn(x*2.6,y*2.6,82)>.78)z=mix(z,INKR,.18);return[z,0]}
  return null};
 const g=cv.getContext('2d'),em=document.createElement('canvas');em.width=cv.width;em.height=cv.height;ground(cv,em,Z,'lava','clear',M);const K=kit(M,g,Z);const px=x=>(x-M.ox)*Z,py=y=>(y-M.oy)*Z;
 if(o.area&&!o.floor)for(const[n,x,y,s,v]of[['burnt',-2.6,1.4,1.5,3],['burnt',20.8,3.0,1.5,1],['obsid',-3.4,8,1.3,3],['obsid',21.3,9.6,1.2,2],['stone',-1.6,12.6,.7,2],['burnt',21,16.4,1.5,4],['obsid',-2.9,17.9,1.3,1],['stone',20,20.2,.8,5],['obsid',5.2,-2.2,1.2,2],['burnt',12.6,-2.3,1.4,0],['stone',9.2,-1.6,.7,1],['burnt',-2.4,22.8,1.4,2],['obsid',20.9,23,1.2,4],['stone',7.4,24,.7,3]])K.put(n,x,y,s,v);
 for(const[n,x,y,s,v]of[['obsid',1.1,2.2,1.2,1],['obsid',16.9,1.7,1.3,4],['burnt',3.1,1.1,1.3,2],['stone',14.4,1.0,.8,3],['obsid',.9,21.4,1.1,2],['burnt',17,21.5,1.4,5],['stone',2.5,20.4,.6,1],['stone',16.2,3.8,.55,6]])K.put(n,x,y,s,v);
 for(const[x,y,s,a]of[[4.0,3.0,.62,-.35],[15.0,3.2,.62,.35]])K.at(x,y,s,g=>{lw(.1);skullTop(g,0,0,1,a,1)});
 // warm light of the lava on the rock
 const b=document.createElement('canvas');b.width=cv.width>>3;b.height=cv.height>>3;const bq=b.getContext('2d');bq.filter=`blur(${Z*.12}px)`;bq.drawImage(em,0,0,b.width,b.height);
 for(const[i,id,r]of o.units?[[0,'ballista',1.25],[1,'frost',1.25],[2,'cannon',1.35],[3,'lightning',1.35],[4,'arrow',1.1]]:[])K.u(id,h.pads[i][0],h.pads[i][1],r);
 if(o.units){// red ground of the coming blow, the boss, the heroes
  K.at(8.2,15.2,1,g=>{g.fillStyle='rgba(222,58,44,.34)';g.strokeStyle='#e04a3a';g.lineWidth=.1;g.beginPath();g.arc(0,0,2.3,0,TAU);g.fill();g.stroke()});
  const r=1.85*Z,m=HB,lay=(id,X=0,Y=0,fl=1)=>{const a=m.ids[id],k=r/m.k;g.save();g.translate(px(cx),py(11));g.rotate(Math.PI);g.translate(X*r,Y*r);g.drawImage(IMG.bosses,a[0],a[1],a[2],a[3],a[4]*k,a[5]*k,a[2]*k,a[3]*k);g.restore()};
  g.fillStyle='rgba(0,0,0,.4)';g.beginPath();g.ellipse(px(cx),py(11.35),r*1.7,r*1.45,0,0,TAU);g.fill();lay('foot',-.52,-.42);lay('foot',.52,-.42);lay('cape0');lay('body0');lay('arms0_0_1');lay('pads1');lay('head0');
  K.u('champion',12.4,15.6,.95,-.7,'hit');K.u('ranger',10.6,17.3,.95,-.2);K.u('stormcaller',4.9,14.6,.95,.9)}
 g.save();g.globalCompositeOperation='lighter';g.globalAlpha=.24;g.drawImage(b,0,0,cv.width,cv.height);g.restore();
 {const q=g.createRadialGradient(px(cx),py(cy),8.5*Z,px(cx),py(cy),15*Z);q.addColorStop(0,'rgba(14,6,10,0)');q.addColorStop(1,'rgba(14,6,10,.72)');g.fillStyle=q;g.fillRect(0,0,cv.width,cv.height)}
 if(o.floor){const d=g.getImageData(0,0,cv.width,cv.height),a=d.data;for(let y=0,i=3;y<cv.height;y++)for(let x=0;x<cv.width;x++,i+=4){const X=M.ox+x/Z,Y=M.oy+y/Z,f=floor(X,Y),q=Math.min(f,Math.max(floor(X,Y-.5),.03-isle(X,Y)));a[i]=255*Math.max(0,Math.min(1,.5-q*Z))}g.putImageData(d,0,0)}
 if(o.area)return;
 const R=rng(8);for(let i=0;i<46;i++){const x=R()*18,y=R()*22.4;g.fillStyle=i%2?'rgba(255,150,50,.9)':'rgba(255,215,110,.9)';g.beginPath();g.arc(px(x),py(y),(.04+R()*.06)*Z,0,TAU);g.fill()}
 for(const[x,y]of[[1.2,5.2],[16.9,6],[9,21.6]])for(let i=0;i<4;i++)puff(g,px(x+i*.45),py(y-i*.7),(.6+i*.3)*Z,'72,62,64',.4-.09*i)}

// ---------- Horde Night: a camp in a clearing of the dense forest ----------
function horde(cv,Z,o){const h=EVB.horde,c=h.camp,cx=c.x,cy=c.y,M=base('floresta',{drop:.01,edge:.9},52);[M.ox,M.oy]=o.area||[0,-.45];
 const ways=[-1.571,-.62,.35,1.571,2.55,3.75];
 M.sd=(x,y)=>{const D=Math.hypot(x-cx,y-cy);let d=D-9.6+(fbm(x*.3,y*.3,91)-.5)*4.4;for(const a of ways){const dx=x-cx,dy=y-cy,u=dx*Math.cos(a)+dy*Math.sin(a);if(u>0)d=Math.min(d,Math.abs(-dx*Math.sin(a)+dy*Math.cos(a)+Math.sin(u*.45+a)*.7)-1.35)}return d};
 M.post=(x,y,d,q,e)=>{const D=Math.hypot(x-cx,y-cy)+(vn(x*1.4,y*1.4,95)-.5)*.6;if(d>=0||q===INKR)return null;let z=q;const w=fbm(x*.9,y*.9,96);if(D<6.4)z=mix(z,hx('#98805a'),.55*ss(6.4,5.6,D));if(w>.62&&D>3)z=mix(z,hx('#6b5a3f'),.7);if(D<2.75)z=mix(z,hx('#4a4039'),.75*ss(2.75,2.2,D));if(D<2.3&&vn(x*4,y*4,97)>.66)z=hx('#8b837b');
  vor(x*1.5,y*1.6,98);if(V[2]>.9&&V[0]<.24&&D>3)z=V[0]>.18?mix(z,INKR,.45):hx('#a39a87');return[z,0]};
 const g=cv.getContext('2d'),em=document.createElement('canvas');em.width=cv.width;em.height=cv.height;ground(cv,em,Z,'floresta','clear',M);const K=kit(M,g,Z),px=x=>(x-M.ox)*Z,py=y=>(y-M.oy)*Z;
 // the camp cut the wood around it: stumps near, the forest only at the corners, so no tree hides an orc
 const R=rng(17),put=[],T=[[6.1,14.6,1.5,.45,['#a5583f','#864331','#c9a26c']],[26,14.8,1.5,-.45,['#6f8296','#566779','#b9b098']],[5.9,27.2,1.5,-.5,['#8b8a55','#6d6c42','#c9a26c']],[26.2,27,1.5,.5,['#b08a55','#8d6c42','#7f94a6']]];
 const free=(x,y,s)=>put.every(p=>Math.hypot(p[1]-x,p[2]-y)>(p[3]+s)*.72)&&h.pads.every(p=>Math.hypot(p[0]-x,p[1]-y)>2.4+s)&&T.every(p=>Math.hypot(p[0]-x,p[1]-y)>2.3+s*.6);
 for(let i=0;i<6000&&put.length<120;i++){const x=-1+R()*34,y=-1+R()*41,d=M.sd(x,y),q=Math.hypot((x-cx)/16,(y-cy)/18.6);if(q<1.02)continue;const s=1.5+R()*.8;if(d<s*.5||!free(x,y,s))continue;put.push([R()<.7?'oak':'pine',x,y,s,R()*12|0])}
 if(o.area){const E=rng(29);for(let i=0;i<9000&&put.length<230;i++){const x=M.ox+E()*o.area[2],y=M.oy+E()*o.area[3],s=1.5+E()*.8;if((x>-1&&x<33&&y>-1&&y<40)||M.sd(x,y)<s*.5||!free(x,y,s))continue;put.push([E()<.7?'oak':'pine',x,y,s,E()*12|0])}}
 for(let i=0,n=0;i<4000&&n<46;i++){const k=['stump','stump','fern','bush','log','fern','mush','tuft','stone'][R()*9|0],s={log:1.15,stump:.8,mush:.55,fern:.75,bush:.85,tuft:.5,stone:.6}[k],x=1+R()*30,y=1+R()*37,d=M.sd(x,y);if(d<s*.5+.1||Math.hypot(x-cx,y-cy)<8||!free(x,y,s))continue;put.push([k,x,y,s,R()*12|0]);n++}
 for(const p of[['log',11.3,17.9,1.15,3],['log',20.8,17.7,1.15,9],['log',16,25.1,1.15,0],['barrelw',7.5,17.6,.6,1],['barrelw',8.3,16.9,.55,3],['barrelw',24.7,29.6,.6,1],['chest',7.6,29.3,.6,0]])K.put(p[0],p[1],p[2],p[3],p[4],p[0]=='log'?'floresta':'praia');
 put.sort((a,b)=>a[2]-b[2]);for(const p of put)K.put(...p);for(const t of T)tent(K,...t);
 for(const p of h.pads)foot(K,p[0],p[1],1.45,'#8e8576','#7a7164');
 // bonfire: a ring of stones around crossed logs
 K.at(cx,cy,c.fire_r,g=>{lw(.08);g.fillStyle='rgba(10,12,16,.35)';g.beginPath();g.arc(.06,.08,1.22,0,TAU);g.fill();circ(g,0,0,1,'#2d2420');const Q=rng(3);for(let i=0;i<13;i++){const a=i/13*TAU;ell(g,Math.cos(a)*1.02,Math.sin(a)*1.02,.26,.2,['#8b837b','#77706a','#9d958b'][Q()*3|0],1,a+1.571)}for(const a of[.3,1.35,2.4])rot(g,a,()=>limb(g,[[-.78,0],[.78,0]],'#5a3d28',.2))});
 if(o.area)return;
 const reach=10.4,torch=[[5,9.4],[26,32.4],[26,7.6]].map(([X,Y])=>{let b=null;for(let i=0;i<500;i++){const x=X+(R()-.5)*7,y=Y+(R()-.5)*6,m=Math.min(...put.filter(p=>p[3]>.7).map(p=>Math.hypot(p[1]-x,p[2]-y)-p[3]),...T.map(p=>Math.hypot(p[0]-x,p[1]-y)-2));if(!b||m>b[2])b=[x,y,m]}return b});let US=[];
 if(o.units){const us=[];const add=(id,x,y,r,rt,p)=>{if(us.some(u=>Math.hypot(u[1]-x,u[2]-y)<(u[3]+r)*1.1)||h.pads.some(p=>Math.hypot(p[0]-x,p[1]-y)<2))return;us.push([id,x,y,r,rt,p])};add('champion',16,15.2,.85,0,'hit');add('ranger',12,23.6,.85,-2.2);add('stormcaller',20.2,23.4,.85,2.2);
  for(let i=0;i<900&&us.length<44;i++){const a=R()*TAU,q=7.2+R()*10,x=cx+Math.cos(a)*q,y=cy+Math.sin(a)*q;if(x<1||x>31||y<1||y>38||put.some(p=>p[3]>1.3&&Math.hypot(p[1]-x,p[2]-y)<p[3]+.3)||T.some(p=>Math.hypot(p[0]-x,p[1]-y)<2.3))continue;add(['grunt','grunt','grunt','orc_archer','brute'][R()*5|0],x,y,.55,Math.atan2(cx-x,-(cy-y))+0)}
  us.sort((a,b)=>a[2]-b[2]);US=us;for(const u of us)K.u(...u);for(const[i,id,r]of[[0,'spike',1.2],[1,'cannon',1.3],[2,'drum',1.2],[3,'frost',1.2]])K.u(id,h.pads[i][0],h.pads[i][1],r)}
 // night, cut open where there is light
 const n=document.createElement('canvas');n.width=cv.width>>1;n.height=cv.height>>1;const q=n.getContext('2d');q.scale(.5,.5);q.fillStyle='rgba(6,10,28,.77)';q.fillRect(0,0,cv.width,cv.height);q.globalCompositeOperation='destination-out';
 const hole=(x,y,r)=>{const z=q.createRadialGradient(px(x),py(y),0,px(x),py(y),r*Z*1.08);z.addColorStop(0,'rgba(0,0,0,1)');z.addColorStop(.8,'rgba(0,0,0,.82)');z.addColorStop(.92,'rgba(0,0,0,.7)');z.addColorStop(1,'rgba(0,0,0,0)');q.fillStyle=z;q.fillRect(0,0,cv.width,cv.height)};hole(cx,cy,reach);if(o.units)for(const t of torch)hole(t[0],t[1],c.torch_r);g.drawImage(n,0,0,cv.width,cv.height);
 g.save();g.globalCompositeOperation='lighter';K.glow(cx,cy,reach*1.25,'255,110,40',.42);K.glow(cx,cy,4.5,'255,170,70',.4);if(o.units)for(const t of torch)K.glow(t[0],t[1],c.torch_r*1.2,'255,110,40',.45);g.restore();
 K.im('fire',5,cx,cy-.05,2.0);if(o.units)torch.forEach((t,i)=>K.im('fire',i*4,t[0],t[1],.95));
 // eyes of the orcs in the dark
 for(const u of US)if(Math.hypot(u[1]-cx,u[2]-cy)>reach-.4&&torch.every(t=>Math.hypot(u[1]-t[0],u[2]-t[1])>c.torch_r-.4)){const a=u[4]-1.571;for(const s of[-1,1]){const x=u[1]+Math.cos(a)*.3-Math.sin(a)*s*.17,y=u[2]+Math.sin(a)*.3+Math.cos(a)*s*.17;K.glow(x,y,.45,'255,140,40',.6);g.fillStyle='#ffb340';g.beginPath();g.arc(px(x),py(y),.09*Z,0,TAU);g.fill()}}
 const E=rng(4);for(let i=0;i<44;i++){const x=E()*32,y=E()*39,near=Math.hypot(x-cx,y-cy)<reach;K.glow(x,y,near?.35:.5,near?'255,170,80':'190,235,130',.6);g.fillStyle=near?'#ffc76a':'#dff5a0';g.beginPath();g.arc(px(x),py(y),.07*Z,0,TAU);g.fill()}}
window.ARENA={siege:[siege,27.5,34.2],hunt:[hunt,18,22.4],horde:[horde,32,39.8]};
})();
