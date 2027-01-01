// The app icon (picked by Wesley, 2026-12-24): the orc boss's face on a red and gold shield, on dark rays.
// Run: node tools/art/app_icon.js. Writes game/icon/: icon.png (project), main.png (old launchers),
// foreground.png + background.png (adaptive; the launcher cuts the outer third away).
const path=require('path'),fs=require('fs'),{chromium}=require('playwright'),{icon}=require('./icons.js');
const OUT=path.join(__dirname,'../../game/icon'),INK='#0d0f12';
const rays=`<div class="in" style="background:repeating-conic-gradient(from 4deg at 50% 50%,rgba(255,255,255,.18) 0 10deg,transparent 10deg 20deg),radial-gradient(circle at 50% 50%,#5d6b80 0,#2b3442 46%,#12161c 100%)"></div>`;
const S='M50 8 C62 15 76 17 88 16 C90 50 82 78 50 94 C18 78 10 50 12 16 C24 17 38 15 50 8Z',S2='M50 17 C61 23 71 25 80 24.500 C81 50 74 71 50 84 C26 71 19 50 20 24.500 C29 25 39 23 50 17Z';
const shield=`<svg class="in" viewBox="0 0 100 100" stroke="${INK}" stroke-width="3.4" stroke-linejoin="round" style="width:100%;height:100%;filter:drop-shadow(0 .016em 0 #0007)"><path d="${S}" fill="#f3c050"/><path d="M50 8 C62 15 76 17 88 16 C90 50 82 78 50 94Z" fill="#c98a22" stroke="none"/><path d="${S}" fill="none"/><path d="${S2}" fill="#b13c30"/><path d="M50 17 C61 23 71 25 80 24.500 C81 50 74 71 50 84Z" fill="#8a2a22" stroke="none"/><path d="${S2}" fill="none"/></svg>`;
const face=`<div class="in" style="left:14%;top:10%;width:72%;height:72%;filter:drop-shadow(0 .02em 0 #0007)">${icon('hunt_boss',100).replace('width="100"','width="100%"').replace('height="100"','height="100%"')}</div>`;
const art=k=>`<div class="in" style="transform:scale(${k})">${shield}${face}</div>`;
// [file, size, content, round corners]
const L=[['icon',512,rays+art(1),0],['main',192,rays+art(.96),.2],['foreground',432,art(.57),0],['background',432,rays,0]];
(async()=>{const b=await chromium.launch(),p=await b.newPage();fs.mkdirSync(OUT,{recursive:true});
for(const[f,s,h,r]of L){await p.setViewportSize({width:s,height:s});await p.setContent(`<style>body{margin:0;font-size:${s}px;line-height:0}.in{position:absolute;inset:0}</style><div style="position:relative;width:${s}px;height:${s}px;overflow:hidden;border-radius:${r*s}px">${h}</div>`);await p.screenshot({path:`${OUT}/${f}.png`,omitBackground:true})}
await b.close()})();
