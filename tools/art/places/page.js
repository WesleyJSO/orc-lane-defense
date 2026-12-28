// Runs inside the page of bake_places.js: the data of a map and the sheets of sprites.
(()=>{
const{sprite,h2,rng,poly,rect,ell,circ,line,limb,sh,lw}=AMB.lib,TAU=6.2832,WS=34,INKA='rgba(13,15,18,.25)';
const WOOD=['#8a6a4b','#7b5d41','#977655'],r2=v=>Math.round(v*100)/100;
// ---------- one map: what the sim needs (layout) and what the picture needs (scene) ----------
window.mapData=(k,v,sc)=>{const M=AMB.build(k,'clear','day',sc,v),L=M.L,flat=[];
 // [sprite, x, y, size, variant, turn, stretch along y]
 if(k=='pantano'){const seen=new Set();for(const r of L.routes.concat(L.extra.filter(e=>e.pts)))for(let i=1;i<r.pts.length;i++){const p=r.pts[i-1],q=r.pts[i],key=[p,q].join();if(seen.has(key))continue;seen.add(key);const l=Math.hypot(q[0]-p[0],q[1]-p[1]),n=Math.floor(l/.78),ex=L.extra.includes(r);for(let j=1;j<n;j++){const v=h2(i*50+j,r.w*10+p[0]*3|0,5),x=p[0]+(q[0]-p[0])*j/n,y=p[1]+(q[1]-p[1])*j/n;if(y>41||(!ex&&(Math.floor((y+x*.3)/6)%2==0||M.sd(x,y)<-r.w/2-.4))||v<.08)continue;flat.push(['plank',x,y,1,v*3|0,Math.atan2(q[1]-p[1],q[0]-p[0])+(v-.5)*.12,(r.w/2-.55+v*.25)/2])}}}
 if(k=='montanha'){const B=[];let a0=null;for(let x=-1;x<WS+1;x+=.05){const i=M.sd(x,M.river(x))<0;if(i&&a0===null)a0=x;if(!i&&a0!==null){B.push([(a0+x)/2,(x-a0)/2+.35]);a0=null}}
  for(const[x0,W]of B){for(const d of[-1,1])flat.push(['rail',x0+d*W,M.river(x0),1,0]);for(let j=0;j<8;j++)flat.push(['plank',x0,M.river(x0)-1.9+j*.54,1,h2(j,x0|0,4)*3|0,1.571,W/2-.05])}}
 if(M.fence){const[x,y,W,,A]=M.fence;flat.push(['fence',x,y,(W-.0)/3.95,0,A])}
 const under=M.items.filter(i=>i[5]),top=M.items.filter(i=>!i[5]&&i[0]!='volcano'),near=(M.lavaAt||[]).filter(p=>p[0]>-2&&p[0]<36);
 const pick=rng(5);while(near.length>40)near.splice(pick()*near.length|0,1);
 const scene={seed:M.a.seed,clear:M.clear,ponds:M.ponds,fields:M.fields,relief:M.relief||[],land:M.land||[],river:M.river?[v?(M.river(0)):12.5,v?.35:.75]:null,duck:M.duck&&[M.duck[0],M.duck[1]],smoke:M.items.filter(i=>i[0]=='volcano'||i[0]=='vent').map(i=>[i[1],i[2],i[3]]),steam:near};
 const cut=a=>typeof a=='number'?r2(a):a&&Array.isArray(a)?a.map(cut):a;
 return{layout:{id:k+(v+1),place:k,w:L.w,base:L.base,gates:L.gates,routes:L.routes,extra:L.extra,clear:cut(M.clear)},scene:cut(scene),items:[...flat,...under.map(i=>[...i.slice(0,5)]),...top.map(i=>i.slice(0,5))]}};

// ---------- sprites ----------
const OWN={// drawn with 1 = 1 S
 plank:(g,v,snow)=>{lw(.075);poly(g,[[-.31,-2],[.31,-2],[.31,2],[-.31,2]],snow&&v!=1?'#dfe7ec':WOOD[v]);line(g,[[-.05,-1.7],[-.05,1.5]],INKA,.05)},
 rail:(g)=>{lw(.08);limb(g,[[0,-2.1],[0,2.1]],'#7b5d41',.2);for(const v of[-2,0,2])ell(g,0,v,.24,.24,'#977655')},
 fence:(g,v,snow)=>{lw(.07);const W=3.95,H=3.05;for(const[p,q]of[[[-W,-H],[W,-H]],[[W,-H],[W,H]],[[W,H],[.8,H]],[[-.9,H],[-W,H]],[[-W,H],[-W,-H]]]){const l=Math.hypot(q[0]-p[0],q[1]-p[1]),n=Math.round(l/1.3);limb(g,[p,q],'#8a6a4b',.1);for(let i=0;i<=n;i++)rect(g,p[0]+(q[0]-p[0])*i/n,p[1]+(q[1]-p[1])*i/n,.3,.3,snow?'#e3e9ee':'#9d7b57')}}};
const SIZE={plank:2.3,rail:2.6,fence:4.6};
const trim=c=>{const w=c.width,h=c.height,d=c.getContext('2d').getImageData(0,0,w,h).data;let a=w,b=h,e=0,f=0;for(let y=0;y<h;y++)for(let x=0;x<w;x++)if(d[(y*w+x)*4+3]>2){a=Math.min(a,x);e=Math.max(e,x);b=Math.min(b,y);f=Math.max(f,y)}return[Math.max(0,a-1),Math.max(0,b-1),Math.min(w,e+2),Math.min(h,f+2)]};
// list: [name, variant, biggest size]; k = px per S. One row of cells after the other. Gives the picture and per cell
// [x, y, w, h, centre x, centre y, px per unit of size]
window.sheet=(place,sky,list,K,W)=>{const cells=list.map(([n,v,s])=>{let c,z;if(OWN[n]){c=document.createElement('canvas');const S=Math.ceil(SIZE[n]*2*K);c.width=c.height=S;const g=c.getContext('2d');g.translate(S/2,S/2);g.scale(K,K);OWN[n](g,v,sky=='snow');z=K}else{const q=sprite(n,v,place,s,K,sky);c=q.c;z=s*K}const t=trim(c);return{c,t,w:t[2]-t[0],h:t[3]-t[1],k:z}});
 const order=cells.map((c,i)=>i).sort((a,b)=>cells[b].h-cells[a].h);let x=2,y=2,row=0;for(const i of order){const q=cells[i];if(x+q.w+4>W){x=2;y+=row+4;row=0}q.x=x;q.y=y;x+=q.w+4;row=Math.max(row,q.h)}
 const H=Math.ceil((y+row+2)/4)*4,o=document.createElement('canvas');o.width=W;o.height=H;const g=o.getContext('2d');for(const q of cells)g.drawImage(q.c,q.t[0],q.t[1],q.w,q.h,q.x,q.y,q.w,q.h);
 return[o.toDataURL('image/webp',.92),cells.map(q=>[q.x,q.y,q.w,q.h,r2(q.c.width/2-q.t[0]),r2(q.c.height/2-q.t[1]),q.k]),[W,H]]};
})();
// ---------- birds, butterflies and the duck: 1 row of cells per colour, the wings in FLAP pictures ----------
(()=>{
const{poly,ell,circ,line,sh,lw,INK}=AMB.lib,FLAP=6;
const BIRDS=['#d9594c','#e6b444','#5f9fc4','#4b3f3a','#7a5a3c','#25222b','#fbfbf6','#eef0ea','#e9e6dc'],FLY=['#f2e07a','#e98f5a','#f4f1e6'];
window.life=()=>{const Z=104,k=44,c=document.createElement('canvas');c.width=Z*10;c.height=Z*7;const g=c.getContext('2d'),ids={};let n=0;
 const cell=(id,z,f)=>{const x=n%10*Z,y=(n/10|0)*Z;ids[id]=ids[id]||[];ids[id].push([x,y]);n++;g.save();g.beginPath();g.rect(x,y,Z,Z);g.clip();g.translate(x+Z/2,y+Z/2);g.scale(z,z);f();g.restore()};
 BIRDS.forEach((c,b)=>{for(let i=0;i<FLAP;i++)cell('bird'+b,k,()=>{lw(.1);const q=.45+.35*i/(FLAP-1);for(const s of[-1,1])sh(g,g=>{g.moveTo(.28,0);g.quadraticCurveTo(.25,s*q*.8,-.25,s*q*1.45);g.quadraticCurveTo(-.3,s*q*.5,-.25,0);g.closePath()},c);sh(g,g=>g.ellipse(.05,0,.55,.17,0,0,6.2832),c);poly(g,[[-.4,-.05],[-.85,-.2],[-.85,.2],[-.4,.05]],c);poly(g,[[.58,-.07],[.82,0],[.58,.07]],'#f0b03a',.6)})});
 FLY.forEach((c,b)=>{for(let i=0;i<4;i++)cell('fly'+b,k,()=>{lw(.16);const f=.35+.65*i/3;for(const s of[-1,1]){ell(g,s*.5*f,-.18,.5*f,.5,c,1,s*.4);ell(g,s*.38*f,.4,.34*f,.34,c)}line(g,[[0,-.5],[0,.6]],INK,.2)})});
 cell('duck',34,()=>{lw(.17);ell(g,0,0,.85,.5,'#f3f1e8');poly(g,[[-.7,-.2],[-1.15,0],[-.7,.2]],'#e2dfd2',.8);poly(g,[[1.0,-.13],[1.38,0],[1.0,.13]],'#ef9b35',.8);circ(g,.78,0,.3,'#ffffff')});
 return[c.toDataURL('image/webp',.92),{size:Z,k,duck_k:34,ids}]};
// ---------- the castle wall of each place: 40 x 5.5 S, its merlons start .55 S below the top ----------
window.walls=(list,K)=>{const c=document.createElement('canvas');c.width=40*K;c.height=5.5*K*list.length;const g=c.getContext('2d'),rows={};
 list.forEach(([k,sky],n)=>{const base=AMB.A[k].base,snow=sky=='snow'||sky=='ash',by=.8;rows[k+(sky?'_'+sky:'')]=n;g.save();g.translate(0,n*5.5*K);g.beginPath();g.rect(0,0,40*K,5.5*K);g.clip();g.scale(K,K);g.translate(3,0);
  g.fillStyle=INK;g.fillRect(-3,by-.18,40,6);g.fillStyle=base;g.fillRect(-3,by,40,6);g.fillStyle='rgba(13,15,18,.16)';for(let y=0;y<5;y++)for(let x=-2;x<24;x++)if((x+y)%2)g.fillRect(x*1.6,by+.85+y*.8,1.5,.72);
  for(let x=-3+.0;x<37;x+=1.35){if(x>13.4&&x<19.4)continue;g.fillStyle=INK;g.fillRect(x-.1,by-.55,1.0,1.25);g.fillStyle=base;g.fillRect(x,by-.45,.8,1.05);g.fillStyle=sky=='snow'?'#f4f8fb':sky=='ash'?'#a7a2a4':'rgba(255,255,255,.24)';g.fillRect(x,by-.45,.8,snow?.36:.24)}
  g.fillStyle=INK;g.fillRect(14.7,by-.3,4.6,.95);g.fillStyle='#8a6a4b';for(let i=0;i<7;i++)g.fillRect(14.85+i*.62,by-.15,.52,.65);g.restore()});
 return[c.toDataURL('image/webp',.92),{k:K,rows}]};
})();
