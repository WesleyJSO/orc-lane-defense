// Ten paths per place (Wesley, 2026-12-28), written to game/data/layouts.json by bake_places.js (34 S wide, castle at the bottom).
// Every bend is wide enough that nobody walks past it in a straight line (Wesley, 2026-12-28).
// Number 1 of each place is a layout of the game already approved in the pictures. Needs window.LAYOUTS; gives window.PATHS.
(()=>{
const pts=s=>s.trim().split(/\s+/).map(p=>p.split(',').map(Number));
// organic places: cut the corners twice, so the road bends
const soft=p=>{for(let k=0;k<2;k++){const q=[p[0]];for(let i=0;i<p.length-1;i++){const[a,b]=[p[i],p[i+1]];if(i)q.push([a[0]*.75+b[0]*.25,a[1]*.75+b[1]*.25]);if(i<p.length-2)q.push([a[0]*.25+b[0]*.75,a[1]*.25+b[1]*.75])}q.push(p[p.length-1]);p=q}return p.map(q=>q.map(v=>Math.round(v*100)/100))};
const mirror=s=>pts(s).map(p=>(34-p[0])+','+p[1]).join(' ');
// w: road width. R: routes from a gate at the top to the castle ("17,47" is added). X: extra roads [w, points] or circles [x, y, r]
const mk=(id,bend,w,R,X=[])=>{const gates=[],routes=R.map(s=>{const p=pts(s),g=p[0][0];let i=gates.findIndex(q=>q[0]==g);if(i<0)i=gates.push([g,+(w*1.2).toFixed(1)])-1;const e=p[p.length-1];if(e[1]<47)p.push(e[1]>=42.9?[e[0],47]:[17,43],...(e[1]>=42.9?[]:[[17,47]]));return{gate:i,w,pts:bend?soft(p):p}});
 return{id,w:34,base:[10,24],gates,routes,extra:X.map(x=>x.length==3?{circle:x}:{w:x[0],pts:pts(x[1])})}};
const both=s=>[s,mirror(s)];
const P={
 // soft country lanes between fields
 campos:['fork',
  [1,7,['17,0 17,5 8,12 8,17 26,25 26,31 17,39']],
  [1,5.5,both('17,0 17,6 7.2,13 7.2,24 17,32 17,43')],
  [1,5,['6,0 6,9 17,17 17,43','17,0 17,43','28,0 28,18 17,28 17,43']],
  [1,5.5,['7,0 7,8 26.5,18 26.5,28 17,38','26.5,0 26.5,28 17,38']],
  [1,5,['17,0 17,4 7,10 7,16 27,25 27,32 17,40','17,0 17,4 27,10 27,32 17,40']],
  [1,5.5,both('11,0 11,6 5.8,13 5.8,20 17,29 17,43')],
  [1,5.3,['8,0 8,9 17,14 17,20 27,26 27,33 17,41','27,0 27,33 17,41']],
  [1,4.6,['17,0 17,6 5.6,13 5.6,33 16,43','17,0 17,43','17,0 17,6 28.4,13 28.4,33 18,43']],
  [1,5,both('8,0 8,6 5.5,12 11,20 5.5,28 10,36 14.5,43')]],
 // winding trails that lose themselves between the trees
 floresta:['wish',
  [1,4.8,['17,0 17,4 6,8 6,14 28,18 28,24 6,28 6,34 17,40']],
  [1,4.6,both('9,0 9,6 25,15 25,19 9,29 9,33 14.5,43')],
  [1,4.4,['17,0 17,12 8.5,23 25,33 17,43'],[[17,11,5],[8.5,22.5,4.8],[25,32.5,4.8]]],
  [1,5,['27,0 27,7 7,15 7,34 16,43','27,0 27,34 18,43']],
  [1,4.8,['6.5,0 6.5,34 14.5,43','21,0 21,6 29.5,14 15,24 29.5,33 19.5,43']],
  [1,4.4,[...both('17,0 17,8 9,17 5.2,25 5.2,33 14.5,43'),...both('17,0 17,8 9,17 17,28 17,43')]],
  [1,5,both('7,0 7,5 17,14 17,20 6.5,28 6.5,33 17,42')],
  [1,4.8,['27.6,0 27.6,4 9,10 5.5,22 9,33 16,43','27.6,0 27.6,4 28.8,11 15,21.5 29.2,32 18,43']],
  [1,4.2,['5.8,0 5.8,8 8.5,15 4.6,23 8,32 14,43','17,0 17,8 15,15 19,23 16,31 17,43','28.2,0 28.2,8 25.5,15 29.4,23 26,32 20,43']]],
 // boardwalks and dams: straight, with crossings over the water
 pantano:['bridges',
  [0,4.8,both('6.5,0 6.5,36 14.4,43'),[[3.6,'6.5,11 27.5,11'],[3.6,'6.5,21 27.5,21'],[3.6,'6.5,31 27.5,31']]],
  [0,4.4,['5.2,0 5.2,34 14.4,43','17,0 17,47','28.8,0 28.8,34 19.6,43'],[[3.4,'5.2,13 17,13'],[3.4,'17,21 28.8,21'],[3.4,'5.2,29 17,29']]],
  [0,4,['9,0 9,9 25,16.5 9,25 24.5,33 17,43'],[[9,9,4.6],[25,16.5,4.6],[9,25,4.6],[24.5,33,4.6]]],
  [0,4.6,['17,0 17,47','17,0 17,8 6.2,8 6.2,20 17,20 17,47','17,0 17,22 27.8,22 27.8,34 17,34 17,47']],
  [0,4.8,['27.5,0 27.5,9 6.5,9 6.5,19.5 27.5,19.5 27.5,30 6.5,30 6.5,35 16,43']],
  [0,4.8,both('6.5,0 6.5,35 14.4,43'),[[3.6,'6.5,9 27.5,20'],[3.6,'27.5,9 6.5,20'],[3.6,'6.5,31 27.5,31']]],
  [0,4.8,both('17,0 17,7 6.5,7 6.5,33 17,33 17,47'),[[3.6,'6.5,20 27.5,20']]],
  [0,4.6,['5.5,0 5.5,10 13,10 13,20 20.5,20 20.5,30 28.5,30 28.5,35 19,43','28.5,0 28.5,35 19,43']],
  [0,4.8,both('6.5,0 6.5,14 27.5,14 27.5,28 17,28 17,47')]],
 // wide caravan roads round dunes and wells
 deserto:['twin',
  [1,8,['17,0 17,4 9,10 9,17 25,26 25,33 17,41']],
  [1,4.6,both('17,0 17,3.5 4.5,10.5 4.5,13.5 17,22 4.5,29.5 4.5,34 17,42.5'),[[17,22,2.6]]],
  [1,6,both('6,0 6,31 16,43'),[[4,'6,23 28,14']]],
  [1,6,['28,0 28,8 7,20 7,31 17,41','7,0 7,31 17,41']],
  [1,5.6,['8,0 8,5 24,10 27.5,21 25,32 18,43','8,0 8,5 6.8,20 8.5,33 16,43']],
  [1,5.4,both('8,0 8,8 7,15 7,27 17,36 17,43'),[[4.4,'7,11.5 27,11.5']]],
  [1,5.6,both('17,0 17,9 6.8,26 6.8,33 17,42'),[[4,'10,23.5 24,23.5']]],
  [1,6,['7,0 7,6 27,13 27,17 7,26 7,31 17,40']],
  [1,5.6,['28,0 28,13 19,23 19,43','13.5,0 13.5,6 4.6,16 4.6,30 15.5,43']]],
 // passes and hairpins between the peaks
 montanha:['chain',
  [0,5,['17,0 17,4 27,8 27,11 7,17 7,27 26.5,33 26.5,36 17,42']],
  [0,5.2,['6.5,0 6.5,5 15.5,13 6.5,21 6.5,31 17,42','27.5,0 27.5,14 18.5,22 27.5,30 27.5,33 17,42']],
  [0,5.2,['9,0 9,31 17,42','9,0 9,6 27,14 27,31 17,42']],
  [0,5.2,['6.5,0 6.5,20 17,29 17,47','20,0 20,7 27.5,14 27.5,20 17,29 17,47']],
  [0,4.8,['8,0 8,4 26.5,10 26.5,13 7.5,19 7.5,26 26.5,32 26.5,35 17,43']],
  [0,4.8,['5.5,0 5.5,32 16,43','17,0 17,12 26.5,22 26.5,32 18,43','28.6,0 28.6,14 26.5,22 26.5,32 18,43']],
  [0,5,both('8.5,0 8.5,4 17,11 17,17 6.5,25 6.5,32 17,42')],
  [0,5.2,['27.5,0 27.5,33 18,43','27.5,0 27.5,6 7.5,15 7.5,33 16,43']],
  [0,5,['6.5,0 6.5,11 15,16 15,24 27.5,30 27.5,35 18,43','27.5,0 27.5,35 18,43']]],
 // paved streets at right angles, with round squares
 ruinas:['cross',
  [0,5,['6,0 6,22 17,22 17,47','17,0 17,47','28,0 28,22 17,22 17,47'],[[17,22,5.6]]],
  [0,5.2,both('17,0 17,7 6.8,7 6.8,25 17,25 17,47'),[[17,31,6]]],
  [0,5.4,['5.8,0 5.8,8.5 28,8.5 28,21 17,21 17,47'],[[17,30,5.6]]],
  [0,5,both('7.5,0 7.5,35 14.4,43'),[[17,20,7.4]]],
  [0,4.8,['5.5,0 5.5,11 17,11 17,47','17,0 17,47','28.5,0 28.5,31 17,31 17,47'],[[17,11,5.6],[17,31,5.6]]],
  [0,5,['27.5,0 27.5,9 6.5,9 6.5,22 27.5,22 27.5,35 17,35 17,47'],[[17,9,4.6],[17,22,4.6]]],
  [0,5,both('6.5,0 6.5,36 14,43'),[[4.4,'6.5,20 27.5,20'],[17,20,5]]],
  [0,4.8,both('17,0 17,5 11,5 6.2,10 6.2,29 11,34 17,34 17,47'),[[4,'6.2,19.5 27.8,19.5'],[17,19.5,4.8]]],
  [0,4.6,['5.5,0 5.5,34 17,34 17,47','17,0 17,47','28.5,0 28.5,34 17,34 17,47'],[[17,34,6]]]],
 // straight aisles between rows of graves, and shapes of death
 cemiterio:['three',
  [0,4.3,['4.6,0 4.6,11 8.5,21 8.5,35 15,43','13.1,0 13.1,11 8.5,21 8.5,35 15,43','20.9,0 20.9,11 25.5,21 25.5,35 19,43','29.4,0 29.4,11 25.5,21 25.5,35 19,43']],
  [0,5.4,['17,0 17,47','5.5,0 5.5,16 17,16 17,47','28.5,0 28.5,16 17,16 17,47']],
  [0,5.2,both('17,0 17,4 12,4 6,14 9.5,34 15,43')],
  [0,4,[...both('17,0 17,4 6,9 6,15 17,20.5 17,23.5 6,28.5 6,34 17,41 17,47'),...both('17,0 17,4 6,9 6,15 17,20.5 17,23.5 28,28.5 28,34 17,41 17,47')]],
  [1,5.2,both('17,0 17,3 6.5,8 5.8,20 12,28 11,36 14,43')],
  [0,4.8,['10,0 10,11 5.5,17 5.5,34 14.4,43','10,0 10,11 17,17 17,47','24,0 24,11 17,17 17,47','24,0 24,11 28.5,17 28.5,34 19.6,43']],
  [0,5,['6,0 6,34 15,43','17,0 17,8 28,17 28,34 19,43']],
  [0,4.8,['5.5,0 5.5,18 17,27 17,47','17,0 17,47','28.5,0 28.5,26 17,36 17,47']],
  [1,5.2,['7,0 7,34 15,43','7,0 7,4 20,6 28.5,14 28,26 19,43']]],
 // sand bars that curve round coves and lagoons
 praia:['short',
  [1,5,['17,0 17,3 3.6,10 30.4,20 3.6,31 17,41']],
  [1,5,['7.5,0 7.5,5 17,14 4.5,25 7,32 15.5,43','28.6,0 28.6,14 20,27 18.5,43']],
  [1,4.4,['10,0 10,10 24.5,20 10.5,31 17,43'],[[10,10,5.4],[24.5,20.5,5.4],[10.5,31,5.4]]],
  [1,5.4,both('17,0 17,5 6,10 6,31 17,37 17,43')],
  [1,5,['27,0 27,10 24,18 28,28 19,43','27,0 27,6 10,12 6,24 9,34 15,43']],
  [1,4.6,['6,0 6,12 9,20 17,29 17,43','17,0 17,43','28,0 28,22 17,36 17,43']],
  [1,5,['6.5,0 6.5,20 9,32 16,43','27.5,0 27.5,6 17.5,13 20,22 28,30 18,43']],
  [1,4.4,['17,0 17,8 5.5,22 7,33 16,43','17,0 17,43','17,0 17,8 28.5,22 27,33 18,43']],
  [1,5.2,['25.5,0 25.5,6 8,13 8,18 26.5,28 26.5,33 17,42','8,0 8,18 26.5,28 26.5,33 17,42']]],
 // cracked, broken roads round the craters
 lava:['trident',
  [0,5.4,both('17,0 17,5 6.8,12 6.8,27 17,35 17,47')],
  [0,5.8,['7,0 7,7 25.5,14 8,23 27,31 27,34 17,42']],
  [0,4.6,['6.5,0 6.5,5 15.5,13 5.5,22 14,31.5 14.5,43','21,0 21,5 29,13 19.5,22 28.5,31.5 19.5,43']],
  [0,4.8,['5.5,0 5.5,13 7.5,24 7.5,34 15.5,43','17,0 17,12 7.5,24 7.5,34 15.5,43','28.5,0 28.5,32 18,43']],
  [0,4.8,['25,0 25,10 9,21 24.5,32 17,43','9,0 9,21 24.5,32 17,43'],[[25,10,4.8],[9,21,4.8],[24.5,32,4.8]]],
  [0,5,['26.5,0 26.5,6 17,13 17,19 27,27 27,34 18,43','26.5,0 26.5,6 17,13 7,20 7,34 16,43']],
  [0,5,['28,0 28,10 20,14 20,22 12.5,26 12.5,34 17,43','6,0 6,24 12.5,34 17,43']],
  [0,4.3,['4.6,0 4.6,9 9,15 17,26 17,47','13,0 13,9 9,15 17,26 17,47','21,0 21,9 25,15 17,26 17,47','29.4,0 29.4,9 25,15 17,26 17,47']],
  [0,5.2,['7,0 7,33 16,43','7,0 7,7 27,16 27,33 18,43'],[[4,'27,17 7,26']]]]};
// Sand and earth have no sharp points (Wesley, 2026-12-28): how round the land between two roads is at its tip, in S, and
// how much a corner must stick out of that to be cut. First a wide curve where the land is wide enough (max: only a corner,
// not a whole strip of land), then a smaller one for what is left. Rock keeps its straight lines and loses only the needles;
// what was built (boardwalks of the swamp, streets of the ruins) stays as it is.
const wide=(r,s)=>[[r,1.08,2.3],[s,1.15,99]];
const ROUND={praia:wide(2.5,2),campos:wide(2.7,1.8),floresta:wide(2.2,1.6),deserto:wide(2.6,1.8),cemiterio:[[1.2,1.3,99]],montanha:[[.8,1.6,99]],lava:[[.8,1.6,99]]};
// Cuts every tip where a disc of radius r doesn't fit: a strip of road along the round end, the rest of the tip filled with discs.
const round=(l,[r,sharp,max])=>{const K=5,P=4,w=(34+2*P)*K+1,h=(47+P)*K+1,seg=[],disc=[],extra=[];
 const add=(p,b)=>{for(let i=1;i<p.length;i++)seg.push([p[i-1][0],i==1&&p[0][1]<2?-6:p[i-1][1],p[i][0],p[i][1],b/2])};
 for(const q of l.routes)add(q.pts,q.w);for(const e of l.extra)e.circle?disc.push(e.circle):add(e.pts,e.w);
 for(const g of l.gates)seg.push([g[0],-6,g[0],g[1]>10?3.2:1,g[1]/2]);
 const D=(x,y)=>{let d=Math.hypot(Math.max(Math.abs(x-17)-6,0),Math.max(42.4-y,0))-1;for(const[a,b,c,e,q]of seg){const dx=c-a,dy=e-b,L=dx*dx+dy*dy,u=L?Math.max(0,Math.min(1,((x-a)*dx+(y-b)*dy)/L)):0;d=Math.min(d,Math.hypot(x-a-u*dx,y-b-u*dy)-q)}for(const[a,b,q]of disc)d=Math.min(d,Math.hypot(x-a,y-b)-q);return d};
 const G=new Float32Array(w*h),core=[],rim=[],tip=new Map();for(let j=0;j<h;j++)for(let i=0;i<w;i++)G[j*w+i]=D(i/K-P,j/K-P);
 for(let j=0;j<h;j++)for(let i=0;i<w;i++)if(G[j*w+i]>=r&&G[j*w+i]<r+.45)core.push([i/K-P,j/K-P]);
 // land too narrow for the disc (and the rim of the road beside it, where the edge is uneven), with its way to the nearest place where the disc fits
 for(let j=0;j<h;j++)for(let i=0;i<w;i++){const o=j*w+i,x=i/K-P,y=j/K-P;if(G[o]<-.7||G[o]>=r||y<1.5||y>42.6||x<-1||x>35)continue;let b=1e9,c=null;for(const q of core){const d=(q[0]-x)**2+(q[1]-y)**2;if(d<b){b=d;c=q}}b=Math.sqrt(b);if(G[o]>=.1?b>r+.12:b+G[o]>r+.35)G[o]<.1?rim.push([x,y,b,c,G[o]]):tip.set(o,[x,y,b,c,G[o]])}
 const seen=new Set();for(const o0 of tip.keys()){if(seen.has(o0))continue;const part=[],st=[o0];seen.add(o0);while(st.length){const o=st.pop();part.push(tip.get(o));for(const e of[1,-1,w,-w,w+1,w-1,-w+1,-w-1])if(tip.has(o+e)&&!seen.has(o+e)){seen.add(o+e);st.push(o+e)}}
  const end=part.reduce((a,b)=>b[2]>a[2]?b:a);if(end[2]<r*sharp||end[2]>r*max||max<9&&(part.length>r*r*K*K||part.some(p=>Math.hypot(p[3][0]-end[3][0],p[3][1]-end[3][1])>r*1.3)))continue;
  // the way to the end must not cross a road: then the tip belongs to the land at its other end
  const over=[.2,.35,.5,.65,.8].some(u=>D(end[0]+(end[3][0]-end[0])*u,end[1]+(end[3][1]-end[1])*u)<-.2),c=over?part.reduce((a,b)=>b[2]<a[2]?b:a)[3]:end[3],an=Math.atan2(end[1]-c[1],end[0]-c[0]),half=Math.asin(Math.min(.97,r/(Math.hypot(end[0]-c[0],end[1]-c[1])+.25))),q=Math.PI/2-half+.12,b=.5,N=Math.max(3,Math.ceil(q*2/.55)),v=x=>Math.round(x*100)/100;
  // the strip may not cut into the land that stays
  const strip=[...Array(N+1)].map((_,i)=>{const t=an-q+2*q*i/N;return[v(c[0]+Math.cos(t)*(r+b)),v(c[1]+Math.sin(t)*(r+b))]}).filter(p=>core.every(e=>Math.hypot(e[0]-p[0],e[1]-p[1])>r+b-.14));
  if(strip.length>1)extra.push({w:b*2,pts:strip});
  let left=[...part,...rim.filter(q=>part.some(p=>Math.abs(p[0]-q[0])<.8&&Math.abs(p[1]-q[1])<.8))].filter(p=>Math.hypot(p[0]-c[0],p[1]-c[1])>r+b*2-.1);
  for(let k=0;k<12&&left.length;k++){const p=left.reduce((a,b)=>b[4]>a[4]?b:a),R=Math.min(p[4]+1.2,Math.hypot(p[0]-c[0],p[1]-c[1])-r);extra.push({circle:[v(p[0]),v(p[1]),v(R)]});left=left.filter(e=>Math.hypot(e[0]-p[0],e[1]-p[1])>R)}}
 return extra.length?{...l,extra:[...l.extra,...extra]}:l};
window.PATHS={};for(const k in P)PATHS[k]=P[k].map((q,i)=>{const l=typeof q=='string'?LAYOUTS.find(l=>l.id==q):mk(k+(i+1),...q);return (ROUND[k]||[]).reduce(round,l)});
})();
