// Trophies of the event results (approved by Wesley, 2026-12-24): cup(place, px) -> svg. 1 = most ornate, then 2, 3, 4 = plain iron for the rest.
const K='#0d0f12',MET={1:['#fff3b0','#f8bd3c','#b36a14','#7a4309'],2:['#ffffff','#c8d3dd','#7c8b9a','#4c5966'],3:['#f8c99c','#c9804a','#7f4622','#54290f'],4:['#aab2ba','#77808a','#4b535c','#31373d']};
let n=0;
const star=(x,y,r,k=.42)=>{let d='';for(let i=0;i<10;i++){const a=-Math.PI/2+i*Math.PI/5,q=i%2?r*k:r;d+=(i?'L':'M')+(x+q*Math.cos(a)).toFixed(1)+' '+(y+q*Math.sin(a)).toFixed(1)}return d+'z'};
const mir=g=>g+`<g transform="translate(260 0) scale(-1 1)">${g}</g>`;
const gem=(x,y,r,c,d,l)=>`<path d="M${x} ${y-r}L${x+r} ${y}L${x} ${y+r}L${x-r} ${y}z" fill="${c}" stroke="${K}" stroke-width="4"/><path d="M${x} ${y-r+3}L${x+r-3} ${y}H${x}z" fill="${l}"/><path d="M${x} ${y+r-3}L${x-r+3} ${y}H${x}z" fill="${d}"/>`;
const leaves=(cnt,R,cx,cy,a0,a1,c,s=1)=>{let g='';for(let i=0;i<cnt;i++){const t=a0+(a1-a0)*i/(cnt-1),a=t*Math.PI/180,x=cx+R*Math.cos(a),y=cy+R*Math.sin(a),k=s*(1-.35*i/(cnt-1));for(const o of [-34,34])g+=`<g transform="translate(${x.toFixed(1)} ${y.toFixed(1)}) rotate(${(t+90+o).toFixed(1)}) scale(${k.toFixed(2)})"><path d="M0 0C9 -5 20 -7 31 0C20 8 9 6 0 0z" fill="${o<0?c[0]:c[1]}" stroke="${K}" stroke-width="4"/><path d="M5 0H22" stroke="${c[2]}" stroke-width="2"/></g>`}return g};
function cup(p,s){const m=MET[p],u='c'+(++n),G=`url(#${u}g)`,ink=`stroke="${K}" stroke-width="6" stroke-linejoin="round" stroke-linecap="round"`;
const defs=`<defs><linearGradient id="${u}g" x1="0" x2="1"><stop offset="0" stop-color="${m[1]}"/><stop offset=".22" stop-color="${m[0]}"/><stop offset=".45" stop-color="${m[1]}"/><stop offset="1" stop-color="${m[2]}"/></linearGradient><clipPath id="${u}b"><path d="M78 62H182C182 118 168 150 130 158C92 150 78 118 78 62z"/></clipPath></defs>`;
const line=(d,w)=>`<path d="${d}" fill="none" stroke="${K}" stroke-width="${w+11}" stroke-linecap="round"/><path d="${d}" fill="none" stroke="${m[1]}" stroke-width="${w}" stroke-linecap="round"/><path d="${d}" fill="none" stroke="${m[0]}" stroke-width="${w*.35}" stroke-linecap="round" transform="translate(-1.500 -1.500)"/>`;
const ball=(x,y,r)=>`<circle cx="${x}" cy="${y}" r="${r}" fill="${G}" stroke="${K}" stroke-width="5"/>`;
let back='',body='',top='',front='',base='';
// handles
if(p==1)back=mir(leaves(8,112,130,128,112,212,['#8fd05e','#4f9a3c','#2c6a26'],1.05))+mir(line('M80 76C40 50 22 92 48 112C64 124 84 118 90 138',9)+line('M48 112C34 124 44 140 56 132',6)+ball(47,72,8));
if(p==2)back=mir(line('M80 76C42 56 28 98 52 116C66 126 82 122 90 138',9)+ball(48,78,7));
if(p==3)back=mir(line('M80 78C38 70 42 124 90 134',10));
if(p==4)back=mir(line('M80 78C42 74 46 122 88 130',9));
// bowl
body=`<path d="M78 62H182C182 118 168 150 130 158C92 150 78 118 78 62z" fill="${G}" ${ink}/><g clip-path="url(#${u}b)">`;
if(p<=2)body+=[92,111,130,149,168].map((x,i)=>`<path d="M${x-9} 134C${x-9} 122 ${x+9} 122 ${x+9} 134L${130+(x-130)*.3} 164z" fill="${i%2?m[2]:m[0]}" opacity=".75" stroke="${m[3]}" stroke-width="2.500"/>`).join('');
if(p==3)body+=`<path d="M78 128Q130 146 182 128" fill="none" stroke="${m[3]}" stroke-width="4"/><path d="M78 121Q130 139 182 121" fill="none" stroke="${m[0]}" stroke-width="2.500"/>`;
body+=`<path d="M90 66C90 104 96 126 108 140" stroke="#fff" stroke-width="6" opacity=".55" fill="none" stroke-linecap="round"/><path d="M182 62C182 118 168 150 130 158C156 140 164 110 166 62z" fill="${m[3]}" opacity=".35"/></g><path d="M78 62H182C182 118 168 150 130 158C92 150 78 118 78 62z" fill="none" ${ink}/>`;
// rim
top=`<rect x="70" y="${p==4?52:48}" width="120" height="${p==4?14:18}" rx="7" fill="${G}" ${ink}/>`;
if(p<=2)top+=Array.from({length:9},(_,i)=>`<circle cx="${82+i*12}" cy="57" r="3" fill="${m[3]}"/>`).join('');
// emblem
if(p==1)front=`<circle cx="130" cy="98" r="25" fill="#b3202b" stroke="${K}" stroke-width="5"/><circle cx="130" cy="98" r="20" fill="none" stroke="${m[0]}" stroke-width="3"/><path d="${star(130,99,16,.45)}" fill="${m[0]}" stroke="${m[3]}" stroke-width="2"/>`+mir(gem(92,92,8,'#3f8fe0','#205a9c','#a9d6ff'));
if(p==2)front=`<circle cx="130" cy="96" r="22" fill="#2f5f9c" stroke="${K}" stroke-width="5"/><path d="${star(130,97,16,.45)}" fill="${m[0]}" stroke="${m[3]}" stroke-width="2"/>`;
if(p==3)front=`<path d="${star(130,96,21,.45)}" fill="${m[0]}" stroke="${K}" stroke-width="5" stroke-linejoin="round"/>`;
// crown standing on the rim (1st only)
if(p==1)top=`<path d="M94 48L88 14L110 30L130 4L150 30L172 14L166 48z" fill="${G}" ${ink}/><path d="M97 41H163" stroke="${m[3]}" stroke-width="4"/>${gem(130,32,8,'#e23a4c','#8f1626','#ff9aa4')}${mir(ball(88,13,6))}${ball(130,5,7)}`+top;
if(p==2)top=`<path d="M92 48C96 30 164 30 168 48z" fill="${G}" ${ink}/>${ball(130,28,8)}`+top;
// stem
const stem=`<path d="M118 156H142L148 186H112z" fill="${G}" ${ink}/>`+(p<=3?`<rect x="${p==1?108:112}" y="164" width="${p==1?44:36}" height="11" rx="5.500" fill="${G}" stroke="${K}" stroke-width="5"/>`:'');
// base
const plate=(y,w,h,t)=>`<rect x="${130-w/2}" y="${y}" width="${w}" height="${h}" rx="4" fill="${m[1]}" stroke="${K}" stroke-width="4"/><text x="130" y="${y+h-4.500}" text-anchor="middle" font-family="G" font-size="${h+1}" fill="${m[3]}">${t}</text>`;
if(p==1)base=`<path d="M96 184H164L172 200H88z" fill="${G}" ${ink}/><rect x="80" y="200" width="100" height="28" rx="3" fill="#4a2b1c" ${ink}/><path d="M84 205H176" stroke="#7d5036" stroke-width="4"/>${plate(204,34,20,1)}${mir(gem(97,214,6,'#e23a4c','#8f1626','#ff9aa4'))}<rect x="68" y="228" width="124" height="16" rx="5" fill="${G}" ${ink}/>`;
if(p==2)base=`<path d="M98 184H162L168 200H92z" fill="${G}" ${ink}/><rect x="84" y="200" width="92" height="28" rx="3" fill="#2f3a4a" ${ink}/><path d="M88 205H172" stroke="#5c6d85" stroke-width="4"/>${plate(204,32,20,2)}<rect x="76" y="228" width="108" height="14" rx="5" fill="${G}" ${ink}/>`;
if(p==3)base=`<path d="M100 184H160L166 200H94z" fill="${G}" ${ink}/><rect x="84" y="200" width="92" height="30" rx="4" fill="#3b2a22" ${ink}/>${plate(204,32,20,3)}`;
if(p==4)base=`<path d="M100 184H160L168 206H92z" fill="${G}" ${ink}/>`;
return `<svg width="${s}" height="${s}" viewBox="-34 -34 328 328" style="display:block">${defs}${back}${body}${front}${top}${stem}${base}</svg>`}
module.exports={cup};
