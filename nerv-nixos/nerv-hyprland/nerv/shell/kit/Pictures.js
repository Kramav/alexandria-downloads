.pragma library
// The seven pictures of the alarms. One language: thin red wire. Red = the reading. Pale and thin = what is left or lost. One pale line moves.
//   disk: 25 rings on each of 4 plates, one ring is 1%. heat: one square line for every 5 °C. battery: 20 rings, one is 5%.
//   memory: the cells of the stopped program lift off. drive: one torn place for each counted error (8 at most; where they lie is only drawn).
//   graphics: one cut for each restart. cores: one lane for each core, and in it the programs that wait.
// Each picture gets (cx, cy) its middle, s its size (1 = about 520 units wide), e the time in seconds, o its strength, q the small form.
var g, U = 1, M = 1, RED, INK, PALE, px = 1;      // the colors come with "draw"
const cl = x => Math.max(0, Math.min(1, x)), sm = x => { x = cl(x); return x * x * (3 - 2 * x) }, h1 = n => { const x = Math.sin(n * 127.1) * 43758.5; return x - Math.floor(x) };
function L(p, c, w, o, z) { g.globalAlpha = o === undefined ? 1 : o; g.strokeStyle = c; g.lineWidth = Math.max(w, 1 / px); g.beginPath(); p.forEach((q, i) => i ? g.lineTo(q[0], q[1]) : g.moveTo(q[0], q[1])); if (z) g.closePath(); g.stroke(); g.globalAlpha = 1 }
function F(p, c, o) { g.globalAlpha = o === undefined ? 1 : o; g.fillStyle = c; g.beginPath(); p.forEach((q, i) => i ? g.lineTo(q[0], q[1]) : g.moveTo(q[0], q[1])); g.closePath(); g.fill(); g.globalAlpha = 1 }
// Qt has no ellipse with a start and an end, so it is drawn as short lines.
function ell(x, y, r, k, c, w, o, a, b) {
    if (a === undefined) { a = 0; b = Math.PI * 2 }
    const n = Math.max(6, Math.ceil(Math.abs(b - a) * (4 + Math.sqrt(Math.abs(r)) * 0.9))), p = [];
    for (let i = 0; i <= n; i++) { const t = a + (b - a) * i / n; p.push([x + r * Math.cos(t), y + r * k * Math.sin(t)]) }
    L(p, c, w, o);
}
const iso = (cx, cy, s) => (x, y, z) => [cx + (x - z) * .84 * s, cy + (x + z) * .3 * s - y * s];
var GFX = {
 disk(cx,cy,s,e,o,q){const N=q?6:25,u=U;for(let d=0;d<4;d++){const y=cy+(1.5-d)*96*s;for(let r=1;r<=N;r++){const f=(d+r/N)/4<=u,R=(24+r*225/N)*s;ell(cx,y,R,.27,f?RED:INK,f?1.3:1,o*(f?.95:.3))}const a=e*1.6+d;L([[cx+Math.cos(a)*22*s,y+Math.sin(a)*6*s],[cx+Math.cos(a)*249*s,y+Math.sin(a)*67*s]],PALE,1.4,o)}},
 // the chip below, and above it one square line for every 5 degrees. They get narrower like hot air
 heat(cx,cy,s,e,o,q){const P=iso(cx,cy+150*s,s),sq=(h,r,c,w,a,z)=>L([P(-r,h,-r),P(r,h,-r),P(r,h,r),P(-r,h,r)],c,w,a,1),N=q?10:20,lit=N*U,at=(e*.45%1)*lit;
  for(let k=0;k<=3;k++)sq(-k*7,150,RED,1.3,o*(k?.55:1));if(!q)for(let i=0;i<9;i++)for(const[a,b]of[[150,i*33-132],[i*33-132,150]])L([P(a,-21,b),P(a,-40,b)],RED,1.2,o*.8);
  const n=q?2:4;for(let i=0;i<n;i++)for(let j=0;j<n;j++){const w=240/n,x=-120+i*w,z=-120+j*w;L([P(x+5,0,z+5),P(x+w-5,0,z+5),P(x+w-5,0,z+w-5),P(x+5,0,z+w-5)],RED,1,o*.6,1)}
  for(let k=1;k<=N;k++){const h=k*330/N,r=118-62*Math.pow(k/N,.7)+(q?0:7*Math.sin(k*.9-e*3)),on=k<=lit,mv=Math.abs(k-at)<.5;sq(h,r,mv?PALE:on?RED:INK,mv?2:1.3,o*(on?1:.35))}},
 // a cell with 20 rings, 5 percent each. The empty ones stay as pale lines
 battery(cx,cy,s,e,o,q){const N=q?10:20,u=U,R=118*s,top=cy-190*s,h=390*s;for(let k=0;k<N;k++){const y=top+h-(k+.5)*h/N,f=k<Math.max(1,Math.round(u*N));if(f&&!q)for(let r=.2;r<1;r+=.16)ell(cx,y,R*r,.27,RED,1.2,o*.9);ell(cx,y,R,.27,f?RED:INK,f?2:1,o*(f?1:.3))}
  for(const d of[-1,1])L([[cx+d*R,top],[cx+d*R,top+h]],INK,1,o*.45);ell(cx,top,R,.27,INK,1.2,o*.6);ell(cx,top+h,R,.27,RED,2,o);ell(cx,top-24*s,R*.36,.27,INK,1.2,o*.6);ell(cx,top-2*s,R*.36,.27,INK,1,o*.4);for(const d of[-1,1])L([[cx+d*R*.36,top-24*s],[cx+d*R*.36,top-2*s]],INK,1,o*.5);
  const f=e*.35%1,y=top+h*(1-u)*f;ell(cx,y,R,.27,PALE,1.5,o*(1-f*.6))},
 // all cells of the memory. The cells of the stopped program are lifted out and leave a hole
 memory(cx,cy,s,e,o,q){s*=.86;const P=iso(cx,cy+60*s,s),r=q?34:18,w=r*Math.sqrt(3),n=q?4:7,hx=(x,z,y,c,lw,a,fill)=>{const p=[0,1,2,3,4,5].map(i=>P(x+r*.88*Math.cos(Math.PI/3*i+Math.PI/6),y,z+r*.88*Math.sin(Math.PI/3*i+Math.PI/6)));if(fill)F(p,c,a*fill);L(p,c,lw,a,1)},up=sm(cl((e%5)/1.6)),lift=[];
  for(let j=-n;j<=n;j++)for(let i=-n;i<=n;i++){const x=i*w+(j&1?w/2:0),z=j*r*1.5;if(Math.max(Math.abs(x),Math.abs(z))>(q?170:205))continue;const out=Math.hypot(x-(q?30:52),z+(q?25:38))<(q?56:74);out?lift.push([x,z]):hx(x,z,0,RED,1.2,o,.2+.25*h1(i*7+j*31))}
  lift.forEach(([x,z])=>{hx(x,z,0,INK,1,o*.18)});if(!q){const a=lift[0],b=lift[lift.length-1];for(const[x,z]of[a,b])L([P(x,0,z),P(x,170*up,z)],PALE,1,o*.6)}lift.forEach(([x,z])=>hx(x,z,170*up,PALE,1.4,o*(1-.45*up)))},
 // one plate, seen steeper. Every counted error is one torn place
 drive(cx,cy,s,e,o,q){const K=.46,N=q?7:24,E=Math.max(1,Math.min(8,M)),a0=Array.from({length:E},(_,i)=>.5+i*Math.PI*2/E),hw=.21,head=e*1.1%(Math.PI*2);for(let r=1;r<=N;r++){const R=(30+r*215/N)*s;let a=-Math.PI/2;const cuts=a0.map(x=>[x-hw,x+hw]);let from=a0[E-1]+hw-Math.PI*2;cuts.forEach(([b,c])=>{ell(cx,cy,R,K,RED,1.3,o*.9,from,b);from=c});
   if(R>70*s)a0.forEach((m,i)=>{const near=Math.max(0,1-Math.abs(((head-m+9.42)%(6.283))-3.1416)/.5),d=(15+12*h1(r*7+i))*(1+near*.8)*s,j=(h1(r+i*9)-.5)*.16;ell(cx+Math.cos(m)*d*1.4,cy+Math.sin(m)*d*1.4*K,R,K,near>.2?PALE:RED,1.3,o*(h1(r*3+i*5)<.22?.15:.9),m-hw*.75+j,m+hw*.75+j)})}
  ell(cx,cy,22*s,K,RED,1.3,o);ell(cx,cy+16*s,245*s,K,RED,1.2,o*.5,.02,Math.PI-.02);L([[cx+Math.cos(head)*30*s,cy+Math.sin(head)*30*K*s],[cx+Math.cos(head)*245*s,cy+Math.sin(head)*245*K*s]],PALE,1.5,o)},
 // the picture that the chip draws. Every restart is one cut
 graphics(X0,Y0,s,e,o,q){g.save();g.translate(X0,Y0);g.transform(.84,.2,0,1,0,0);const cx=0,cy=0;const N=q?14:44,w=470*s,h=300*s,C=Math.max(1,Math.min(5,M)),cuts=Array.from({length:C},(_,i)=>(i+1.05)/(C+1)),sh=[0,46,-34,30,-22,38],x0=cx-w/2,y0=cy-h/2,sc=(e*.55)%1,j=e%2.2<.16?1:0;for(let k=0;k<=N;k++){const v=k/N,p=cuts.filter(c=>v>=c).length,dx=(sh[p]*(1+j*.7))*s,y=y0+h*v+(p-C/2)*16*s,mv=Math.abs(v-sc)<.6/N;
   const hexes=v>.18&&v<.86,half=hexes?(v<.52?(v-.18)/.34:(.86-v)/.34)*92*s+30*s:0;const seg=(a,b)=>L([[a+dx,y],[b+dx,y]],mv?PALE:RED,mv?2:1.3,o*(mv?1:.85));if(half){seg(x0,cx-half);seg(cx+half,x0+w);if(!q)L([[cx-half+dx,y],[cx+half+dx,y]],RED,1,o*.22)}else seg(x0,x0+w)}
  cuts.concat([1]).map((c,i)=>[i?cuts[i-1]:0,c]).forEach(([a,b],p)=>{const dx=sh[p]*(1+j*.7)*s,ya=y0+h*a+(p-C/2)*16*s,yb=y0+h*b+(p-C/2)*16*s-(b<1?h/N:0);for(const x of[x0,x0+w])L([[x+dx,ya],[x+dx,yb]],RED,1.6,o)});g.restore()},
 // one lane for each core. The boxes are the programs that stand in line
 cores(cx,cy,s,e,o,q){const P=iso(cx,cy+16*s,s),n=q?4:8,W0=360/n,box=(x,z,w,d,h,c,a,f)=>{const t=[P(x,h,z),P(x+w,h,z),P(x+w,h,z+d),P(x,h,z+d)];if(f)F(t,c,a*f);L(t,c,1.3,a,1);L([P(x,h,z+d),P(x,0,z+d),P(x+w,0,z+d),P(x+w,h,z+d)],c,1.3,a);L([P(x+w,0,z+d),P(x+w,0,z),P(x+w,h,z)],c,1.3,a)};
  const st=e*.9,f=sm((st%1)*2.2);for(let i=0;i<n;i++){const z=-180+i*W0,d=W0*.62;L([P(-230,0,z+d/2),P(150,0,z+d/2)],RED,1,o*.3);const len=Math.max(1,Math.min(7,Math.round(M)))+(h1(i*5+1)<.3?1:0);for(let k=len;k>=0;k--){const x=112-(k+1-f)*(q?62:54);if(k==0&&f>.85)continue;box(x,z,q?36:30,d,q?30:24,k==0?PALE:RED,o*(k==len?f:1),k==0?0:.18)}box(150,z,64,d,52,RED,o,.5)}}
};
function draw(context, id, w, h, size, e, small, u, m, red, ink, pale, scale) {
    g = context; U = cl(u); M = m; RED = red; INK = ink; PALE = pale; px = scale;
    if (GFX[id]) GFX[id](w / 2, h / 2, size, e, 1, small);
}
