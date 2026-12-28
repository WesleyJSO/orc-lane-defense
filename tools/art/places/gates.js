// Four new looks for the orc gate (mock, 2026-12-28). gate(g, look, w, taken): 1 unit = 1 S, x 0 = middle of
// the road, y 0 = top row of the map, w = width of the road. Units walk under it. Needs tools/art/units.js (Pen).
const RED='#a85147',BLUE='#7f97b5',DARKRED='#7d3a34',DARKBLUE='#5f7590',INKC='#0d0f12';
const pen=g=>{const p=new Pen(g,'ember');p.k=.7;return p};
const F=(o={})=>({flat:1,lw:.16,...o});
// darkness the orcs come out of, and the shadow of the gate on the road
function under(g,h,y0,y1){let q=g.createLinearGradient(0,-1,0,y0+.9);q.addColorStop(0,'rgba(8,9,12,.92)');q.addColorStop(.55,'rgba(8,9,12,.7)');q.addColorStop(1,'rgba(8,9,12,0)');g.fillStyle=q;g.fillRect(-h,-1,2*h,y0+1.9);
 q=g.createLinearGradient(0,y1-.1,0,y1+.75);q.addColorStop(0,'rgba(8,9,12,.42)');q.addColorStop(1,'rgba(8,9,12,0)');g.fillStyle=q;g.fillRect(-h,y1-.1,2*h,.85)}
const footShadow=(g,x,y,a,b)=>{g.fillStyle='rgba(0,0,0,.32)';g.beginPath();g.ellipse(x+.18,y,a,b,0,0,7);g.fill()};
// horned skull, s = size
function skull(p,x,y,s,o={}){const g=p.g;g.save();g.translate(x,y);g.scale(s,s);p.k=.7/s*.95;
 for(const d of[-1,1])p.sh(g=>{g.moveTo(d*.42,-.32);g.quadraticCurveTo(d*1.15,-.2,d*1.45,-1.05);g.quadraticCurveTo(d*1.75,.2,d*.5,.22);g.closePath()},o.horn||'#c9bd9d',F());
 p.sh(g=>{g.moveTo(-.32,.78);g.lineTo(-.38,.42);g.bezierCurveTo(-1.05,.35,-.85,-.72,0,-.72);g.bezierCurveTo(.85,-.72,1.05,.35,.38,.42);g.lineTo(.32,.78);g.closePath()},'bone',F());
 g.fillStyle='rgba(13,15,18,.16)';g.beginPath();g.moveTo(.1,-.68);g.bezierCurveTo(.85,-.6,.95,.35,.36,.4);g.lineTo(.3,.74);g.lineTo(.1,.74);g.quadraticCurveTo(.5,0,.1,-.68);g.fill();
 g.fillStyle=INKC;for(const d of[-1,1]){g.beginPath();g.ellipse(d*.32,-.02,.2,.23,d*.3,0,7);g.fill()}
 g.beginPath();g.moveTo(0,.2);g.lineTo(.1,.38);g.lineTo(-.1,.38);g.fill();
 g.strokeStyle=INKC;g.lineWidth=.07;for(const x of[-.12,.12]){g.beginPath();g.moveTo(x,.56);g.lineTo(x,.76);g.stroke()}
 if(o.eyes)for(const d of[-1,1]){g.fillStyle='#ff9b2f';g.beginPath();g.arc(d*.31,0,.1,0,7);g.fill()}
 p.k=.7;g.restore()}
// blue shield with the player's tower (a taken gate)
function crest(p,x,y,s){const g=p.g;g.save();g.translate(x,y);g.scale(s,s);p.k=.7/s;
 p.sh(g=>{g.moveTo(-.75,-.8);g.lineTo(.75,-.8);g.quadraticCurveTo(.8,.45,0,1);g.quadraticCurveTo(-.8,.45,-.75,-.8);g.closePath()},BLUE,F());
 p.sh(g=>{for(const q of[[-.36,.38],[-.36,-.42],[-.15,-.42],[-.15,-.2],[.15,-.2],[.15,-.42],[.36,-.42],[.36,.38]])g.lineTo(...q);g.closePath()},'cloth',F({lw:.12}));p.k=.7;g.restore()}
const log=(p,x,y0,y1,r,c)=>{p.poly([[x-r,y1],[x-r,y0+r*1.5],[x,y0],[x+r,y0+r*1.5],[x+r,y1]],c);p.poly([[x-r*.72,y0+r*1.62],[x,y0+r*.45],[x+r*.72,y0+r*1.62]],'#c9a778',F({lw:.01}));p.g.fillStyle='rgba(13,15,18,.22)';p.g.fillRect(x+r*.25,y0+r*1.7,r*.62,y1-y0-r*1.8)};
const rope=(p,x0,x1,y,w=.2)=>{p.bar(x0,y,x1,y,w,'#c4ad82');const g=p.g;g.strokeStyle='rgba(13,15,18,.55)';g.lineWidth=.05;for(let x=x0+.08;x<x1;x+=.17){g.beginPath();g.moveTo(x-.05,y+w/2);g.lineTo(x+.05,y-w/2);g.stroke()}};
const cloth=(p,x,y,w,h,c)=>p.poly([[x-w,y],[x+w,y],[x+w*.9,y+h],[x+w*.4,y+h*.72],[x,y+h*1.1],[x-w*.5,y+h*.75],[x-w*.95,y+h*.95]],c);

// 1. palisade: sharpened logs, two lashed beams with stakes, the big skull
function palisade(g,w,t){const p=pen(g),h=w/2;under(g,h,1.2,1.75);const col=t?BLUE:RED;
 for(const d of[-1,1])footShadow(g,d*(h+.5),2.75,.85,.3);
 for(let x=-h+.45;x<h-.2;x+=.62)if(Math.abs(x)>.7||t)p.poly([[x-.17,1],[x-.17,.45],[x,.02],[x+.17,.45],[x+.17,1]],'#8f755b',F({lw:.14}));
 for(const[y,c]of[[.92,'wood'],[1.42,'#775b41']]){p.bar(-h-.35,y,h+.35,y,.34,c);g.strokeStyle='rgba(13,15,18,.3)';g.lineWidth=.06;for(let x=-h+.5;x<h-.6;x+=1.7){g.beginPath();g.moveTo(x,y+.05);g.lineTo(x+.8,y+.05);g.stroke()}}
 const at=w>8?[-w/3,-w/6,w/6,w/3]:[-w*.29,w*.29];
 at.forEach((x,i)=>{if(w>8&&(i==1||i==2)&&w<9)return;cloth(p,x,1.2,.34,.95,col)});
 
 for(const d of[-1,1]){log(p,d*(h+.95),.75,2.75,.27,'#7d634b');log(p,d*(h+.08),.5,2.8,.27,'#86694c');log(p,d*(h+.5),.1,2.95,.34,'wood');rope(p,d*(h+.5)-.72,d*(h+.5)+.72,1.2);rope(p,d*(h+.5)-.72,d*(h+.5)+.72,2.2)}
 {const s=Math.min(1,w/4);t?crest(p,0,1.15,s):skull(p,0,1.2,1.05*s)}}

// 2. the beast's mouth: a carved orc face over the road, the orcs come out between the teeth
function mouth(g,w,t){const p=pen(g),h=w/2,G=t?'#75796f':'#5f9150',GD=t?'#5d6159':'#46733c';under(g,h,1.5,2.1);
 for(const d of[-1,1])footShadow(g,d*(h+.45),2.8,.8,.3);
 // teeth
 const n=Math.max(4,Math.round(w/1.05)),s=(w-.5)/n;for(let i=0;i<n;i++){const x=-h+.25+s*(i+.5),l=(i%2?.55:.8);p.poly([[x-s*.36,1.35],[x+s*.36,1.35],[x,1.45+l]],'bone',F({lw:.14}))}
 // head
 const e=.95+.3*Math.min(1,Math.max(0,(w-4)/2));
 for(const d of[-1,1])p.sh(g=>{g.moveTo(d*(h+.5),.35);g.lineTo(d*(h+1.35),.1);g.lineTo(d*(h+.75),1.25);g.closePath()},GD,F());
 p.sh(g=>{g.moveTo(-h-.75,1.7);g.lineTo(-h-.7,.85);g.quadraticCurveTo(-h-.5,.3,-h+.3,.28);g.lineTo(-e-1.1,.22);g.quadraticCurveTo(0,-.12,e+1.1,.22);g.lineTo(h-.3,.28);g.quadraticCurveTo(h+.5,.3,h+.7,.85);g.lineTo(h+.75,1.7);g.quadraticCurveTo(h*.6,1.35,.8,1.62);g.quadraticCurveTo(0,1.78,-.8,1.62);g.quadraticCurveTo(-h*.6,1.35,-h-.75,1.7);g.closePath()},G,F());
 g.save();g.beginPath();g.rect(-h-.68,1.12,w+1.36,.28);g.fillStyle='rgba(13,15,18,.2)';g.fill();g.restore();
 if(w>7.5)for(const d of[-1,1])for(let x=e+1.7;x<h-.2;x+=.85){p.circ(d*x,.8,.13,GD,F({lw:.1}))}
 const fs=Math.min(1,w/4);g.save();g.translate(0,.8*(1-fs));g.scale(fs,fs);
 // war paint
 for(const d of[-1,1])p.poly([[d*(e+.62),.35],[d*(e+1.0),.33],[d*(e+.9),1.3],[d*(e+.6),1.32]],t?BLUE:RED,F({lw:.1}));
 // eyes under heavy brows
 for(const d of[-1,1]){g.fillStyle=INKC;g.beginPath();g.ellipse(d*e*.72,.78,.42,.27,d*.2,0,7);g.fill();
  if(t)p.ln(d*(e*.72-.25),.82,d*(e*.72+.25),.78,.09,'#8f938a');else{p.glow(d*e*.72,.8,.9,'fire',.8);g.fillStyle='#ffb238';g.beginPath();g.ellipse(d*e*.72,.82,.24,.17,d*.2,0,7);g.fill();g.fillStyle=INKC;g.beginPath();g.ellipse(d*e*.72,.82,.06,.15,0,0,7);g.fill()}
  p.poly([[d*.18,.72],[d*.2,.4],[d*(e+.5),.2],[d*(e+.45),.5]],GD,F({lw:.13}))}
 // nose
 p.sh(g=>{g.moveTo(-.2,.75);g.quadraticCurveTo(-.62,1.4,-.3,1.42);g.lineTo(.3,1.42);g.quadraticCurveTo(.62,1.4,.2,.75);g.closePath()},GD,F({lw:.13}));g.fillStyle=INKC;for(const d of[-1,1]){g.beginPath();g.ellipse(d*.2,1.24,.1,.08,0,0,7);g.fill()}
 g.restore();
 // big tusks standing at both sides of the road
 for(const d of[-1,1]){const x=d*(h+.4);p.sh(g=>{g.moveTo(x-d*.45,2.85);g.quadraticCurveTo(x-d*.75,1.6,x-d*.3,.75);g.quadraticCurveTo(x-d*.05,1.5,x+d*.5,2.0);g.quadraticCurveTo(x+d*.6,2.5,x+d*.45,2.85);g.closePath()},'bone',F());
  p.g.fillStyle='rgba(13,15,18,.14)';p.g.beginPath();p.g.moveTo(x+d*.42,2.8);p.g.quadraticCurveTo(x+d*.55,2.4,x+d*.44,2.03);p.g.quadraticCurveTo(x+d*.1,1.75,x-d*.1,1.5);p.g.quadraticCurveTo(x+d*.1,2.2,x+d*.05,2.8);p.g.fill();
  p.bar(x-d*.5,2.62,x+d*.5,2.62,.3,t?DARKBLUE:'iron')}
 if(t)crest(p,0,1.2,.62)}

// 3. black fortress: two stone towers, a wall with teeth, the raised iron bars
function fortress(g,w,t){const p=pen(g),h=w/2,S='#565c66',S2='#444a53',S3='#6d747e';under(g,h,1.6,2.0);
 for(const d of[-1,1])footShadow(g,d*(h+.5),2.95,1.05,.3);
 // iron bars, raised: only the points show
 for(let x=-h+.4;x<h-.2;x+=.6)p.poly([[x-.12,1.3],[x-.12,1.85],[x,2.2],[x+.12,1.85],[x+.12,1.3]],'#8a929c',F({lw:.12}));p.bar(-h+.2,1.78,h-.2,1.78,.1,'iron');
 // wall over the road
 p.poly([[-h-.2,.4],[h+.2,.4],[h+.2,1.6],[-h-.2,1.6]],S2);g.fillStyle=S3;g.fillRect(-h-.1,.48,w+.2,.32);
 g.strokeStyle='rgba(13,15,18,.45)';g.lineWidth=.06;g.beginPath();g.moveTo(-h,1.2);g.lineTo(h,1.2);for(let x=-h+.6,i=0;x<h;x+=.75,i++){const y=i%2?.85:1.2;g.moveTo(x,y);g.lineTo(x,y+.36)}g.stroke();
 for(let k=0,m=Math.round(w/1.15),x;k<m;k++){x=-h+w/m*(k+.5);p.poly([[x-.3,.08],[x+.3,.08],[x+.3,.62],[x-.3,.62]],S3,F({lw:.14}))}
 for(const d of[-1,1])if(w>5.5)cloth(p,d*w*.27,.95,.36,.95,t?BLUE:RED);
 // towers
 for(const d of[-1,1]){const x=d*(h+.42);p.poly([[x-.8,1.2],[x+.8,1.2],[x+.88,3],[x-.88,3]],S2);
  g.strokeStyle='rgba(13,15,18,.45)';g.lineWidth=.06;g.beginPath();for(const y of[2.0,2.5]){g.moveTo(x-.8,y);g.lineTo(x+.8,y)}for(const[a,b]of[[-.35,2],[.4,2],[0,2.5],[-.4,1.6],[.38,1.6]]){g.moveTo(x+a,b);g.lineTo(x+a,b+.48)}g.stroke();
  p.poly([[x-.14,1.85],[x,1.68],[x+.14,1.85],[x+.14,2.42],[x-.14,2.42]],t?'#1b1f26':'#ff9b2f',F({lw:.12}));if(!t)p.glow(x,2.1,.9,'fire',.55);
  p.poly([[x-.95,.12],[x+.95,.12],[x+.95,1.5],[x-.95,1.5]],S);p.poly([[x-.6,.42],[x+.6,.42],[x+.6,1.15],[x-.6,1.15]],'#2c3038',F({lw:.1}));
  for(const a of[-.68,0,.68])for(const y of[.2,1.38])p.poly([[x+a-.23,y-.2],[x+a+.23,y-.2],[x+a+.23,y+.2],[x+a-.23,y+.2]],S3,F({lw:.12}));
  p.poly([[x-.16,.95],[x,.28],[x+.16,.95]],'#8a929c',F({lw:.12}))}
 {const s=Math.min(1,w/4);t?crest(p,0,1.0,.95*s):skull(p,0,1.05,.92*s,{eyes:1})}}

// 4. giant's bones: two huge ribs as an arch, a spine across, a dragon skull
function bones(g,w,t){const p=pen(g),h=w/2,B='#e4ddc8',B2='#c9bd9d';under(g,h,1.2,1.7);const col=t?BLUE:RED;
 for(const d of[-1,1])footShadow(g,d*(h+.55),2.75,.85,.3);
 // spine
 const n=Math.max(6,Math.round(w/.72)),s=(w+.4)/n;p.bar(-h,1.0,h,1.0,.16,B2);for(let i=0;i<n;i++){const x=-h-.2+s*(i+.5),y=1.0-.12*Math.cos(x/h*1.4);if(Math.abs(x)<.85)continue;p.poly([[x-.12,y-.2],[x,y-.8],[x+.12,y-.2]],B2,F({lw:.13}));p.sh(g=>g.roundRect(x-s*.38,y-.3,s*.76,.6,.16),B,F({lw:.14}));p.g.fillStyle='rgba(13,15,18,.15)';p.g.fillRect(x-s*.3,y+.05,s*.6,.18)}
 // strips of cloth and small skulls hang from it
 const at=w>8?[.2,.36]:[.31];for(const a of at)for(const d of[-1,1])cloth(p,d*w*a,1.2,.25,.95,col);
 // ribs
 for(const d of[-1,1]){const x=d*(h+.45);
  p.sh(g=>{g.moveTo(x+d*.95,2.7);g.quadraticCurveTo(x+d*1.15,1.1,x+d*.3,.45);g.quadraticCurveTo(x+d*.75,1.4,x+d*.5,2.7);g.closePath()},B2,F());
  p.sh(g=>{g.moveTo(x+d*.4,2.95);g.bezierCurveTo(x+d*.75,1.5,x+d*.3,.3,x-d*1.6,.12);g.bezierCurveTo(x-d*.35,.75,x-d*.2,1.7,x-d*.38,2.95);g.closePath()},B,F());
  p.g.fillStyle='rgba(13,15,18,.14)';p.g.beginPath();p.g.moveTo(x+d*.33,2.88);p.g.bezierCurveTo(x+d*.65,1.5,x+d*.2,.45,x-d*.9,.2);p.g.bezierCurveTo(x+d*.1,.8,x+d*.25,1.8,x+d*.05,2.88);p.g.fill();
  rope(p,x-.5,x+.55,2.35,.24);rope(p,x-.42,x+.62,1.45,.24);p.circ(x-d*.05,2.98,.3,'stoneD',F({lw:.13}));p.circ(x+d*.5,2.95,.34,'stone',F({lw:.13}));p.circ(x-d*.42,3.0,.22,'stone',F({lw:.13}))}
 // dragon skull, snout toward the player
 const z=Math.min(1,w/4);if(t){crest(p,0,1.05,z);return}
 g.save();g.translate(0,.15*(1-z));g.scale(z,z);
 for(const d of[-1,1]){p.sh(g=>{g.moveTo(d*.45,.25);g.quadraticCurveTo(d*1.3,.55,d*1.75,-.02);g.quadraticCurveTo(d*1.65,1.15,d*.5,.95);g.closePath()},B2,F());p.poly([[d*.55,.95],[d*1.12,1.25],[d*.5,1.35]],B2,F({lw:.14}))}
 p.sh(g=>{g.moveTo(-.55,.2);g.quadraticCurveTo(0,-.08,.55,.2);g.quadraticCurveTo(.92,.75,.55,1.2);g.lineTo(.4,2.0);g.quadraticCurveTo(0,2.3,-.4,2.0);g.lineTo(-.55,1.2);g.quadraticCurveTo(-.92,.75,-.55,.2);g.closePath()},B,F());
 g.fillStyle='rgba(13,15,18,.15)';g.beginPath();g.moveTo(.1,.1);g.quadraticCurveTo(1.1,.4,.5,1.2);g.lineTo(.36,1.98);g.lineTo(.12,2.1);g.closePath();g.fill();
 g.fillStyle=INKC;for(const d of[-1,1]){g.beginPath();g.moveTo(d*.16,.98);g.lineTo(d*.6,.55);g.lineTo(d*.56,1.02);g.closePath();g.fill();g.beginPath();g.ellipse(d*.15,1.75,.07,.13,d*.3,0,7);g.fill();p.poly([[d*.42,1.75],[d*.26,2.0],[d*.38,2.35]],'white',F({lw:.1}))}
 for(const d of[-1,1]){g.fillStyle='#ff9b2f';g.beginPath();g.arc(d*.45,.86,.09,0,7);g.fill()}g.restore()}
const LOOKS4=[palisade,mouth,fortress,bones];
