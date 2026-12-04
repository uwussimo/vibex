import{t as e}from"./jsx-runtime-DvyzxtsQ.js";import{n as t}from"./index-Blb_VBvP.js";var n=e(),r=t();function i(e){let t=e.trim(),n=t.match(/^#([0-9a-f]{3}|[0-9a-f]{6})$/i);if(n){let e=n[1].length===3?n[1].split(``).map(e=>e+e).join(``):n[1];return[parseInt(e.slice(0,2),16),parseInt(e.slice(2,4),16),parseInt(e.slice(4,6),16)]}let r=t.match(/^rgba?\(\s*([\d.]+)\s*,\s*([\d.]+)\s*,\s*([\d.]+)/i);return r?[Math.round(+r[1]),Math.round(+r[2]),Math.round(+r[3])]:null}function a(e){let t=i(e);return t?`rgb(${t[0]}, ${t[1]}, ${t[2]})`:null}function o(e){let t=i(e);return t?`${t[0]}, ${t[1]}, ${t[2]}`:null}var s={dark:{strokeOpacity:1.16,innerOpacity:.47,bloomOpacity:.89,innerShadow:`rgba(255, 255, 255, 0.1)`,saturation:1.2,brightness:1.1},light:{strokeOpacity:1.2,innerOpacity:.85,bloomOpacity:.5,innerShadow:`rgba(0, 0, 0, 0.08)`,saturation:1.6,brightness:.95,hueRange:40,hueDuration:8.5,hueBase:5,strength:.8,bandStrength:1.7}},c=[{x:0,w:74,h:46,band:0},{x:-36,w:54,h:40,band:1},{x:36,w:54,h:40,band:1},{x:-72,w:48,h:32,band:2},{x:72,w:48,h:32,band:2},{x:-108,w:42,h:26,band:1},{x:108,w:42,h:26,band:1}],l=36*c.length,u={colorful:{dark:[`rgb(255, 70, 120)`,`rgb(60, 190, 255)`,`rgb(175, 70, 255)`,`rgb(60, 220, 130)`,`rgb(255, 150, 40)`,`rgb(90, 100, 255)`,`rgb(40, 200, 190)`],light:[`rgb(255, 201, 21)`,`rgb(126, 196, 255)`,`rgb(180, 40, 230)`,`rgb(235, 100, 160)`,`rgb(255, 176, 122)`,`rgb(154, 160, 255)`,`rgb(127, 217, 238)`]},mono:{dark:[`rgb(215, 215, 215)`,`rgb(180, 180, 180)`,`rgb(190, 190, 190)`,`rgb(160, 160, 160)`,`rgb(170, 170, 170)`,`rgb(150, 150, 150)`,`rgb(155, 155, 155)`],light:[`rgb(60, 60, 60)`,`rgb(90, 90, 90)`,`rgb(85, 85, 85)`,`rgb(110, 110, 110)`,`rgb(105, 105, 105)`,`rgb(125, 125, 125)`,`rgb(120, 120, 120)`]},ocean:{dark:[`rgb(80, 140, 255)`,`rgb(40, 200, 230)`,`rgb(120, 90, 255)`,`rgb(30, 170, 210)`,`rgb(160, 80, 240)`,`rgb(60, 110, 255)`,`rgb(40, 190, 180)`],light:[`rgb(40, 100, 240)`,`rgb(20, 160, 200)`,`rgb(90, 60, 230)`,`rgb(20, 130, 180)`,`rgb(130, 50, 220)`,`rgb(40, 80, 230)`,`rgb(20, 150, 150)`]},sunset:{dark:[`rgb(255, 110, 60)`,`rgb(255, 180, 40)`,`rgb(255, 60, 90)`,`rgb(255, 210, 80)`,`rgb(240, 70, 140)`,`rgb(255, 140, 50)`,`rgb(230, 50, 110)`],light:[`rgb(235, 80, 30)`,`rgb(230, 150, 10)`,`rgb(230, 30, 70)`,`rgb(225, 175, 30)`,`rgb(215, 40, 110)`,`rgb(235, 110, 20)`,`rgb(205, 30, 90)`]},forest:{dark:[`rgb(70, 220, 120)`,`rgb(40, 200, 180)`,`rgb(140, 230, 80)`,`rgb(30, 170, 140)`,`rgb(190, 235, 70)`,`rgb(50, 190, 110)`,`rgb(30, 150, 120)`],light:[`rgb(30, 170, 80)`,`rgb(20, 150, 130)`,`rgb(90, 180, 30)`,`rgb(20, 130, 100)`,`rgb(130, 180, 20)`,`rgb(30, 150, 80)`,`rgb(20, 120, 90)`]},candy:{dark:[`rgb(255, 90, 170)`,`rgb(255, 120, 220)`,`rgb(210, 80, 255)`,`rgb(255, 150, 190)`,`rgb(180, 110, 255)`,`rgb(255, 70, 140)`,`rgb(230, 100, 240)`],light:[`rgb(235, 40, 140)`,`rgb(230, 70, 190)`,`rgb(180, 40, 230)`,`rgb(235, 100, 160)`,`rgb(150, 70, 230)`,`rgb(230, 30, 110)`,`rgb(200, 60, 210)`]},ice:{dark:[`rgb(150, 230, 255)`,`rgb(90, 200, 255)`,`rgb(190, 240, 255)`,`rgb(120, 190, 255)`,`rgb(160, 220, 250)`,`rgb(80, 170, 255)`,`rgb(200, 235, 255)`],light:[`rgb(30, 160, 220)`,`rgb(20, 130, 210)`,`rgb(60, 180, 230)`,`rgb(40, 120, 220)`,`rgb(50, 160, 220)`,`rgb(20, 110, 220)`,`rgb(70, 170, 230)`]},gold:{dark:[`rgb(255, 200, 70)`,`rgb(255, 170, 40)`,`rgb(255, 220, 110)`,`rgb(240, 150, 30)`,`rgb(255, 235, 140)`,`rgb(230, 160, 40)`,`rgb(250, 210, 90)`],light:[`rgb(200, 140, 10)`,`rgb(190, 120, 0)`,`rgb(210, 160, 30)`,`rgb(180, 110, 0)`,`rgb(205, 170, 40)`,`rgb(175, 115, 5)`,`rgb(195, 150, 20)`]}};function d(e,t){let n=e.match(/^rgb\(\s*([\d.]+)\s*,\s*([\d.]+)\s*,\s*([\d.]+)\s*\)$/);return n?`rgba(${n[1]}, ${n[2]}, ${n[3]}, ${t.toFixed(2)})`:e}function f(e,t=1){return Math.max(.5,Math.round(e*t*100)/100)}function p(e,t){return`calc(50% + (var(--vb-cx-${t}) + var(--vb-x${e}-${t})) * var(--vb-w-${t}) * var(--vb-z-${t}, 1))`}function m({id:e,colors:t,alpha:n,sw:r,sh:i,y:a,fade:o,count:s}){return(s?c.slice(0,s):c).map((s,c)=>{let l=n>=1?t[c%t.length]:d(t[c%t.length],n),u=`calc(${Math.round(s.w*r)}px * var(--vb-w-${e}) * var(--vb-z-${e}, 1))`,f=`calc(${Math.round(s.h*i)}px * var(--vb-h-${e}) * var(--vb-l${c}-${e}) * var(--vb-z-${e}, 1))`,m=`calc(100% + (${a}px + var(--vb-y${c}-${e})) * var(--vb-z-${e}, 1))`;return`radial-gradient(ellipse ${u} ${f} at ${p(c,e)} ${m}, ${l} 0%, transparent ${o}%)`}).join(`,
    `)}function h(e,t,n=1){return`
@property --vb-opacity-${e} {
  syntax: "<number>";
  initial-value: 0;
  inherits: true;
}

[data-voice-beam="${e}"] {
  position: relative;
  border-radius: ${t}px;
  overflow: hidden;
  --vb-level-${e}: 0;
  --vb-glow-${e}: 0.4;
}

[data-voice-beam="${e}"][data-active] {
  animation: vb-fade-in-${e} 0.6s ease forwards;
}

[data-voice-beam="${e}"][data-fading] {
  animation: vb-fade-out-${e} 0.5s ease forwards;
}

/* The surface — under the host's content (z 5), above its background. */
[data-voice-beam="${e}"] [data-voice-beam-surface] {
  display: none;
  position: absolute;
  inset: 0;
  width: 100%;
  height: 100%;
  border-radius: inherit;
  pointer-events: none;
  z-index: 4;
}

/* The pixels that fly into the closing button: above the content, and not
   faded with the effect — they outlive it by their flight. */
[data-voice-beam="${e}"] [data-voice-beam-flyers] {
  position: absolute;
  inset: 0;
  width: 100%;
  height: 100%;
  pointer-events: none;
  /* With the surface, under the host's content (z 5): the flyers pass
     beneath the buttons' fills, as the wave does. Later in the DOM than
     the surface, so they still cross over the wave. */
  z-index: 4;
  /* The surface's strength, but not its fade: the flyers are its pixels. */
  opacity: var(--voice-strength, 1);
}

/* Opening from a button: the pixels fly out first and the wave fades in
   behind them, landing as they land. */
[data-voice-beam="${e}"][data-active][data-arriving] {
  animation-delay: 0.22s;
  animation-duration: 0.65s;
}

/* The pixel looks' halo: a small copy of the picture beneath
   it, stretched and blurred into a soft glow of its own colours. */
[data-voice-beam="${e}"] [data-voice-beam-pixel-glow] {
  display: none;
  position: absolute;
  inset: 0;
  width: 100%;
  height: 100%;
  border-radius: inherit;
  pointer-events: none;
  z-index: 4;
  filter: blur(${Math.round(7*Math.sqrt(n)*10)/10}px) saturate(1.3);
}

[data-voice-beam="${e}"][data-active] [data-voice-beam-pixel-glow],
[data-voice-beam="${e}"][data-fading] [data-voice-beam-pixel-glow] {
  display: block;
  opacity: calc(var(--vb-opacity-${e}, 1) * var(--voice-strength, 1) * var(--vb-pixel-glow-${e}, 0.6));
}

[data-voice-beam="${e}"][data-active] [data-voice-beam-surface],
[data-voice-beam="${e}"][data-fading] [data-voice-beam-surface] {
  display: block;
  opacity: calc(var(--vb-opacity-${e}, 1) * var(--voice-strength, 1));
}

@keyframes vb-fade-in-${e} {
  to { --vb-opacity-${e}: 1; }
}

@keyframes vb-fade-out-${e} {
  from { --vb-opacity-${e}: 1; }
  to { --vb-opacity-${e}: 0; }
}

[data-voice-beam="${e}"][data-paused] {
  animation-play-state: paused !important;
}
`}function g(e){if(e.look===`pixel`){let{id:t}=e;return`${g({...e,look:`glow`,distortion:!1})}
${h(t,e.borderRadius,e.scale)}
[data-voice-beam="${t}"]::before,
[data-voice-beam="${t}"][data-active]::before,
[data-voice-beam="${t}"][data-fading]::before {
  content: none !important;
}
[data-voice-beam="${t}"][data-active]::after,
[data-voice-beam="${t}"][data-fading]::after {
  z-index: 4;
}
`}if(e.look===`surface`)return h(e.id,e.borderRadius,e.scale);let{id:t,borderRadius:n,borderWidth:r,strokeOpacity:i,innerOpacity:o,bloomOpacity:s,innerShadow:l,colorVariant:d,colors:p,brightness:_,saturation:v,theme:y,hueBase:b=0,glowSize:x=1,glowWidth:ee=1,glowHeight:S=1,strokeScale:C=1,innerScale:w=1,innerHeight:T=1,bloomScale:E=1,bloomHeight:D=1,coreSize:O=1,coreLight:k=0,coreLightWidth:te=1,coreLightHeight:A=1,rangeWidth:j=1,rangeHeight:ne=1,softness:M=1,distortion:N=!1,scale:P=1}=e,F=Math.round(28*P*10)/10,I=Math.round(9*P*10)/10,re=Math.max(0,n-r),ie=Math.round(Math.max(40,Math.min(95,70*M))),ae=e=>ee*e,oe=e=>S*e,L=e=>Math.round(e*10)/10,R=`var(--vb-z-${t}, 1)`,z=e=>`calc(${L(e)}px * ${R})`,se=y===`dark`,ce=u[d][se?`dark`:`light`].map((e,t)=>{let n=p?.[t];return n&&a(n)||e}),B=d===`mono`?.6:1,le=(i*B).toFixed(2),ue=(o*B).toFixed(2),de=(s*B).toFixed(2),V=_.toFixed(2),H=v.toFixed(2),U=`hue-rotate(calc(var(--voice-hue-base, ${b}deg) + var(--vb-hue-${t})))`,W=N?` url(#vb-distort-${t})`:``,G=`filter: ${U} brightness(${V}) saturate(${H});`,fe=`filter: ${U} brightness(${V}) saturate(${H})${W};`,pe=`filter: blur(${z(f(10,x))}) ${U} brightness(${V}) saturate(${H});`,me=`filter: blur(${z(f(10,x))}) ${U} brightness(${V}) saturate(${H})${W};`,he=`calc(50% + var(--vb-cx-${t}) * var(--vb-w-${t}) * ${R})`,ge=`calc(100% + (2px + var(--vb-cy-${t})) * ${R})`,_e=se?`radial-gradient(ellipse calc(${L(30*O)}px * var(--vb-w-${t}) * ${R}) calc(${L(30*O)}px * var(--vb-h-${t}) * ${R}) at ${he} ${ge}, rgba(255, 255, 255, 0.45) 0%, rgba(255, 255, 255, 0.14) 30%, transparent 65%)`:`radial-gradient(ellipse calc(${L(40*O)}px * var(--vb-w-${t}) * ${R}) calc(${L(30*O)}px * var(--vb-h-${t}) * ${R}) at ${he} ${ge}, rgba(0, 0, 0, 0.55) 0%, rgba(0, 0, 0, 0.22) 35%, transparent 70%)`,ve=m({id:t,colors:ce,alpha:1,sw:ae(C),sh:oe(C),y:2,fade:ie}),ye=m({id:t,colors:ce,alpha:.46,sw:ae(.9*w),sh:oe(.9*w*T),y:0,fade:ie}),be=m({id:t,colors:ce,alpha:se?.9:.7,sw:ae(1.15*E),sh:oe(1.5*E*D),y:0,fade:Math.min(95,ie+2)}),xe=(e,n,r,i=0)=>`radial-gradient(ellipse calc(${L(e*j)}px * var(--vb-w-${t}) * var(--vb-mw-${t}) * ${R}) calc((${L(n*ne)}px * var(--vb-h-${t}) + var(--vb-bh-${t})) * ${R}) at ${he} calc(100% + var(--vb-cy-${t}) * ${R}), white 0%, rgba(255, 255, 255, 0.5) ${r}%${i>0?`, rgba(255, 255, 255, ${i}) 85%`:``}, transparent 100%)`,Se=(e,n)=>`opacity: calc(var(--vb-opacity-${t}, 1) * var(--vb-glow-${t}) * ${n} * var(--voice-${e}-opacity, 1) * var(--voice-strength, 1));`,Ce=(e,t,r,i)=>`${e} {
  ${t}
  position: absolute;
  inset: 0;
  border-radius: ${z(n)};
  background: ${ye};
  box-shadow: inset 0 0 ${z(I)} 1px ${l};
  -webkit-mask-image:
    ${xe(170,64,45,.3)},
    linear-gradient(white, transparent ${z(F)}, transparent calc(100% - ${F}px * ${R}), white),
    linear-gradient(to right, white, transparent ${z(F)}, transparent calc(100% - ${F}px * ${R}), white);
  -webkit-mask-composite: source-in, source-over;
  mask-image:
    ${xe(170,64,45,.3)},
    linear-gradient(white, transparent ${z(F)}, transparent calc(100% - ${F}px * ${R}), white),
    linear-gradient(to right, white, transparent ${z(F)}, transparent calc(100% - ${F}px * ${R}), white);
  mask-composite: intersect, add;
  pointer-events: none;
  /* Its own compositing layer: WebKit otherwise re-rasterizes the
     filtered layer into the parent every frame on the CPU (a phone-sized
     host runs at a sixth of the frame rate without this). */
  will-change: transform;
  z-index: 1;
  ${r}
  ${Se(`inner`,ue)}
  ${i}
}`;return`
@property --vb-opacity-${t} {
  syntax: "<number>";
  initial-value: 0;
  inherits: true;
}

[data-voice-beam="${t}"] {
  position: relative;
  border-radius: ${n}px;
  overflow: hidden;
  --vb-h-${t}: 0.8;
  --vb-w-${t}: 1;
${c.map((e,n)=>`  --vb-x${n}-${t}: ${e.x}px;
  --vb-l${n}-${t}: 1;
  --vb-y${n}-${t}: 0px;`).join(`
`)}
  --vb-glow-${t}: 0.4;
  --vb-z-${t}: 1;
  --vb-cx-${t}: 0px;
  --vb-cy-${t}: 0px;
  --vb-bh-${t}: 0px;
  --vb-bendA-${t}: 0;
  --vb-mw-${t}: 1;
  --vb-hue-${t}: 0deg;
  --vb-level-${t}: 0;
}

[data-voice-beam="${t}"][data-active] {
  animation: vb-fade-in-${t} 0.6s ease forwards;
}

[data-voice-beam="${t}"][data-fading] {
  animation: vb-fade-out-${t} 0.5s ease forwards;
}

/* Stroke — the colours painted into the 1px edge ring, masked to the centred ellipse. */
[data-voice-beam="${t}"][data-active]::after,
[data-voice-beam="${t}"][data-fading]::after {
  content: "";
  position: absolute;
  inset: 0;
  border-radius: ${z(re)};
  padding: ${z(r)};
  clip-path: inset(0 round ${z(n)});
  background:
    ${_e},
    ${ve};
  -webkit-mask:
    ${xe(170,64,45)},
    linear-gradient(#fff 0 0) content-box,
    linear-gradient(#fff 0 0);
  -webkit-mask-composite: source-in, xor;
  mask:
    ${xe(170,64,45)},
    linear-gradient(#fff 0 0) content-box,
    linear-gradient(#fff 0 0);
  mask-composite: intersect, exclude;
  pointer-events: none;
  /* Its own compositing layer: WebKit otherwise re-rasterizes the
     filtered layer into the parent every frame on the CPU (a phone-sized
     host runs at a sixth of the frame rate without this). */
  will-change: transform;
  z-index: 2;
  ${Se(`stroke`,le)}
  ${G}
}

/* Inner glow — soft light inside the element, faded off at the corners.
   With distortion on, this copy is clipped to ABOVE the band line (the
   polygon the driver writes each frame) and a mirror layer below carries
   the displacement filter, so only the glow under the line warps. */
${Ce(`[data-voice-beam="${t}"][data-active]::before,
[data-voice-beam="${t}"][data-fading]::before`,`content: "";`,N?`clip-path: var(--vb-clip-above-${t}, inset(0 round ${n}px));`:`clip-path: inset(0 round ${n}px);`,G)}
${N?Ce(`[data-voice-beam="${t}"][data-active] [data-voice-beam-warp="inner"],
[data-voice-beam="${t}"][data-fading] [data-voice-beam-warp="inner"]`,`display: block;`,`clip-path: var(--vb-clip-below-${t}, inset(0 round ${n}px));`,fe):``}

/* Bloom — the blurred halo, tallest of the three, above the content. */
[data-voice-beam="${t}"] [data-voice-beam-bloom],
[data-voice-beam="${t}"] [data-voice-beam-warp] {
  display: none;
  position: absolute;
  inset: 0;
  border-radius: ${z(re)};
  pointer-events: none;
  /* Its own compositing layer: WebKit otherwise re-rasterizes the
     filtered layer into the parent every frame on the CPU (a phone-sized
     host runs at a sixth of the frame rate without this). */
  will-change: transform;
  opacity: 0;
}

[data-voice-beam="${t}"] [data-voice-beam-bloom],
[data-voice-beam="${t}"] [data-voice-beam-warp="bloom"] {
  -webkit-mask: ${xe(200,130,35)};
  mask: ${xe(200,130,35)};
  background: ${be};
  z-index: 3;
}

[data-voice-beam="${t}"][data-active] [data-voice-beam-bloom],
[data-voice-beam="${t}"][data-fading] [data-voice-beam-bloom] {
  display: block;
  clip-path: ${N?`var(--vb-clip-above-${t}, inset(0 round ${n}px))`:`inset(0 round ${n}px)`};
  ${Se(`bloom`,de)}
  ${pe}
}
${N?`
[data-voice-beam="${t}"][data-active] [data-voice-beam-warp="bloom"],
[data-voice-beam="${t}"][data-fading] [data-voice-beam-warp="bloom"] {
  display: block;
  clip-path: var(--vb-clip-below-${t}, inset(0 round ${n}px));
  ${Se(`bloom`,de)}
  ${me}
}

/* Processing drops the distortion: the driver marks the wrapper once the
   warp has faded out, the warp layers leave the paint and the base layers
   give up their split at the band line. */
[data-voice-beam="${t}"][data-voice-warp="off"]::before,
[data-voice-beam="${t}"][data-voice-warp="off"] [data-voice-beam-bloom] {
  clip-path: inset(0 round ${n}px);
}

[data-voice-beam="${t}"][data-voice-warp="off"] [data-voice-beam-warp] {
  display: none;
}`:``}

/* Epicentre — a soft white wash at the source, under the band line (the
   driver's clip; unclipped when no line is drawn), sitting above every
   glow layer and the band's halo so the centre reads lighter than the
   band (same z as the band canvases, painted after them). Sized by the voice like the
   other layers; off unless \`coreLight\` is set (the light theme sets it).
   Up to 1 it is the wash's opacity; past 1 the solid white core widens
   too, for a centre that stays lighter than a strong band. It follows the
   glow's presence but not \`strength\`, which would only dim it. */
${k>0?(()=>{let e=Math.max(0,Math.min(2,k-1)),n=Math.min(1,e),r=Math.max(0,e-1),i=1+.3*e,a=L(45*n+27*r),o=L(40+25*n+15*r),s=Math.min(1,.55+.35*n+.1*r).toFixed(2),c=L(72+14*n+8*r);return`[data-voice-beam="${t}"] [data-voice-beam-core] {
  display: none;
  position: absolute;
  inset: 0;
  border-radius: ${z(re)};
  overflow: hidden;
  pointer-events: none;
  /* Its own compositing layer: WebKit otherwise re-rasterizes the
     filtered layer into the parent every frame on the CPU (a phone-sized
     host runs at a sixth of the frame rate without this). */
  will-change: transform;
  /* The blur sits on this wrapper and the band-line clip on the child,
     so the cut edge is blurred too rather than left hard. */
  filter: blur(${z(f(8,x))});
  z-index: 4;
}

[data-voice-beam="${t}"] [data-voice-beam-core] > div {
  position: absolute;
  inset: 0;
  background: radial-gradient(ellipse calc(${L(120*te*i*P)}px * var(--vb-w-${t}) * ${R}) calc((${L(70*A*i*P)}px * var(--vb-h-${t}) + var(--vb-bh-${t})) * ${R}) at ${he} calc(100% + var(--vb-cy-${t}) * ${R}), white 0%, white ${a}%, rgba(255, 255, 255, ${s}) ${o}%, transparent ${c}%);
  clip-path: var(--vb-clip-below-${t}, none);
}

[data-voice-beam="${t}"][data-active] [data-voice-beam-core],
[data-voice-beam="${t}"][data-fading] [data-voice-beam-core] {
  display: block;
  opacity: calc(var(--vb-opacity-${t}, 1) * min(1, var(--vb-glow-${t}) * ${Math.min(1,k).toFixed(2)} * ${(1.6+1.4*e).toFixed(2)}) * var(--voice-core-light-opacity, 1));
}
`})():``}
/* Band — the canvas the driver draws the bend's contour on: an organic
   bell with chromatic fringes. Fades with the root, follows the strength
   and turns with the hue drift like the other layers. */
[data-voice-beam="${t}"] [data-voice-beam-band],
[data-voice-beam="${t}"] [data-voice-beam-band-halo] {
  display: none;
  position: absolute;
  inset: 0;
  width: 100%;
  height: 100%;
  pointer-events: none;
  /* Its own compositing layer: WebKit otherwise re-rasterizes the
     filtered layer into the parent every frame on the CPU (a phone-sized
     host runs at a sixth of the frame rate without this). */
  will-change: transform;
  z-index: 4;
}

[data-voice-beam="${t}"][data-active] [data-voice-beam-band],
[data-voice-beam="${t}"][data-fading] [data-voice-beam-band],
[data-voice-beam="${t}"][data-active] [data-voice-beam-band-halo],
[data-voice-beam="${t}"][data-fading] [data-voice-beam-band-halo] {
  display: block;
  opacity: calc(var(--vb-opacity-${t}, 1) * var(--voice-band-opacity, 1) * var(--voice-strength, 1));
  /* The blur vars are 0 where the canvas blurs its own strokes; where the
     2D context has no filter (WebKit) the driver sets them and the layers
     are blurred here instead — the ridge on the band canvas, its wider
     halo on the canvas beneath. */
  filter: blur(var(--vb-band-blur-${t}, 0px)) ${U} brightness(${V}) saturate(${H});
}

[data-voice-beam="${t}"][data-active] [data-voice-beam-band-halo],
[data-voice-beam="${t}"][data-fading] [data-voice-beam-band-halo] {
  filter: blur(var(--vb-band-halo-blur-${t}, 0px)) ${U} brightness(${V}) saturate(${H});
}

/* Resolution. The soft layers — inner light and its warp mirror, bloom and
   its mirror, the epicentre — are rastered at half size and scaled back
   up by the compositor: the box is halved, every length inside rides the
   layer's factor \`--vb-z\` at 0.5 (the driver also writes the band-line
   clips at half scale), and the will-change transform is rastered
   pre-scale where the engine does that (Chromium, Safari 18). For blurred
   gradients that is the same picture at a quarter of the raster and
   filter work, which is what a phone at 3x runs out of. The 1px stroke
   stays full-res on every screen: at half size it is half a CSS pixel,
   which a 3x phone rasters into a faint smear instead of the hairline,
   and the layer is cheap (no blur). The component sets
   \`data-voice-halfres\`. */
[data-voice-beam="${t}"][data-voice-halfres]::before,
[data-voice-beam="${t}"][data-voice-halfres] [data-voice-beam-warp],
[data-voice-beam="${t}"][data-voice-halfres] [data-voice-beam-bloom],
[data-voice-beam="${t}"][data-voice-halfres] [data-voice-beam-core] {
  --vb-z-${t}: 0.5;
  inset: auto;
  left: 0;
  top: 0;
  width: 50%;
  height: 50%;
  transform: translateZ(0) scale(2);
  transform-origin: 0 0;
}
${N?`[data-voice-beam="${t}"][data-voice-halfres][data-active]::before,
[data-voice-beam="${t}"][data-voice-halfres][data-fading]::before,
[data-voice-beam="${t}"][data-voice-halfres][data-active] [data-voice-beam-bloom],
[data-voice-beam="${t}"][data-voice-halfres][data-fading] [data-voice-beam-bloom] {
  clip-path: var(--vb-clip-above-z-${t}, inset(0 round ${z(n)}));
}
[data-voice-beam="${t}"][data-voice-halfres][data-active] [data-voice-beam-warp],
[data-voice-beam="${t}"][data-voice-halfres][data-fading] [data-voice-beam-warp] {
  clip-path: var(--vb-clip-below-z-${t}, inset(0 round ${z(n)}));
}
/* Processing (warp off): the mirrors are gone, so the base layers paint
   the whole box again — this must outweigh the split above. */
[data-voice-beam="${t}"][data-voice-halfres][data-voice-warp="off"]::before,
[data-voice-beam="${t}"][data-voice-halfres][data-voice-warp="off"] [data-voice-beam-bloom] {
  clip-path: inset(0 round ${z(n)});
}`:`[data-voice-beam="${t}"][data-voice-halfres][data-active]::before,
[data-voice-beam="${t}"][data-voice-halfres][data-fading]::before,
[data-voice-beam="${t}"][data-voice-halfres][data-active] [data-voice-beam-bloom],
[data-voice-beam="${t}"][data-voice-halfres][data-fading] [data-voice-beam-bloom] {
  clip-path: inset(0 round ${z(n)});
}`}
[data-voice-beam="${t}"][data-voice-halfres] [data-voice-beam-core] > div {
  clip-path: var(--vb-clip-below-z-${t}, none);
}
@keyframes vb-fade-in-${t} {
  to { --vb-opacity-${t}: 1; }
}

@keyframes vb-fade-out-${t} {
  from { --vb-opacity-${t}: 1; }
  to { --vb-opacity-${t}: 0; }
}

[data-voice-beam="${t}"][data-paused],
[data-voice-beam="${t}"][data-paused]::after,
[data-voice-beam="${t}"][data-paused]::before,
[data-voice-beam="${t}"][data-paused] [data-voice-beam-bloom] {
  animation-play-state: paused !important;
}
`}var _=null;function v(){if(typeof window>`u`)return null;let e=window;return e.AudioContext??e.webkitAudioContext??null}function y(){let e=v();return e?(_||=new e,_.state===`suspended`&&_.resume().catch(()=>{}),_):null}var b=new WeakMap;function x(e){let t=y();if(!t||e.getAudioTracks().length===0)return null;let n=b.get(e);n||(n={node:t.createMediaStreamSource(e),refs:0},b.set(e,n)),n.refs+=1;let r=t.createAnalyser();r.fftSize=1024,r.smoothingTimeConstant=.5,n.node.connect(r);let i=!1;return{analyser:r,release:()=>{if(!i){i=!0;try{n.node.disconnect(r)}catch{}if(--n.refs,n.refs<=0){try{n.node.disconnect()}catch{}b.delete(e)}}}}}var ee=2,S=3.2,C=6;function w(e,t){let n=Math.imul(e,668265261)^Math.imul(t,374761393);return n=Math.imul(n^n>>>15,0x85ebca6b),n^=n>>>13,(n>>>0)/4294967296}var T=[0,8,2,10,12,4,14,6,3,11,1,9,15,7,13,5].map(e=>(e+.5)/16),E=4,D=.16,O=new WeakMap;function k(e){let t=O.get(e.canvas);if(!t)return null;let n=performance.now(),r=new Set;return t.forEach((e,i)=>{n>e?t.delete(i):r.add(i)}),t.size||O.delete(e.canvas),r.size?r:null}function te(e,t,n){let r=O.get(e.canvas);r||O.set(e.canvas,r=new Map),r.set(t,Math.max(r.get(t)??0,n))}function A(e,t,n,r,i,a,o=-1){if(e.litN>=e.litX.length){let t=Math.max(1024,e.litX.length*2),n=(e,n)=>{let r=n(t);return r.set(e),r};e.litX=n(e.litX,e=>new Float32Array(e)),e.litY=n(e.litY,e=>new Float32Array(e)),e.litS=n(e.litS,e=>new Float32Array(e)),e.litV=n(e.litV,e=>new Float32Array(e)),e.litC=n(e.litC,e=>new Int32Array(e)),e.litM=n(e.litM,e=>new Int32Array(e))}let s=e.litN++;e.litX[s]=t,e.litY[s]=n,e.litS[s]=r,e.litV[s]=i,e.litC[s]=a,e.litM[s]=o}var j=140,ne=16,M=.95,N=170,P=13;function F(e,t){let n=e.getContext(`2d`);if(!n)return null;let r=t?.getContext(`2d`)??null,i=new Float32Array;return{canvas:e,ctx:n,glowCanvas:r?t:null,glowCtx:r,magnetKey:``,mx:i,my:i,mvx:i,mvy:i,litX:i,litY:i,litS:i,litV:i,litC:new Int32Array,litM:new Int32Array,litN:0,dust:i,dustC:new Int32Array,dustCols:0,dustAny:!1,travelX:NaN,travelV:0}}var I=c.length,re=new Float32Array(I*3),ie=new Float32Array(I),ae=new Float32Array(I),oe=new Float32Array(I),L=new Float32Array(I),R=.62,z=1.35,se=new Float32Array(9),ce=0,B=1,le=new Float32Array,ue=0,de=0,V=1,H=0,U=.18,W=0,G=new Float32Array(3),fe=new Map,pe=()=>``,me=.12,he=2,ge=.6,_e=2.5;function ve(e){let t=e*Math.PI/180,n=Math.cos(t),r=Math.sin(t);return[.213+n*.787-r*.213,.715-n*.715-r*.715,.072-n*.072+r*.928,.213-n*.213+r*.143,.715+n*.285+r*.14,.072-n*.072-r*.283,.213-n*.213-r*.787,.715-n*.715+r*.715,.072+n*.928+r*.072]}function ye(e){return[.213+.787*e,.715-.715*e,.072-.072*e,.213-.213*e,.715+.285*e,.072-.072*e,.213-.213*e,.715-.715*e,.072+.928*e]}function be(e,t,n,r,i,a){i[a]=Math.min(1,Math.max(0,e[0]*t+e[1]*n+e[2]*r)),i[a+1]=Math.min(1,Math.max(0,e[3]*t+e[4]*n+e[5]*r)),i[a+2]=Math.min(1,Math.max(0,e[6]*t+e[7]*n+e[8]*r))}function xe(e,t){de=0;let n=t.band;if(!n||n.length<2||e.bandWidth<=0||(de=Math.min(1,.6*e.bandStrength*t.bandAlpha)*.85,de<=.004))return;le.length<n.length&&(le=new Float32Array(n.length)),ue=n.length,ce=n[0][0],B=(n[n.length-1][0]-ce)/(n.length-1)||1;for(let e=0;e<n.length;e++)le[e]=n[e][1];V=Math.max(.9,1.5*e.bandWidth*(1+.35*t.level)),H=t.bandSplit*.55,U=e.bandTail>0?.015:.18;let r=ve(t.hue),i=ye(e.saturation),a=e.layers.brightness,o=new Float32Array(3),s=[e.bandColors.core,e.bandColors.above,e.bandColors.below];for(let e=0;e<3;e++){let[t,n,c]=s[e].split(`,`).map(e=>Number(e)/255);be(r,t,n,c,o,0),be(i,Math.min(1,o[0]*a),Math.min(1,o[1]*a),Math.min(1,o[2]*a),se,e*3)}}function Se(e,t){let n=ve(t),r=ye(e.saturation),i=e.layers.brightness,a=new Float32Array(3);for(let t=0;t<I;t++){let[o,s,c]=e.palette[t%e.palette.length];be(n,o/255,s/255,c/255,a,0),be(r,Math.min(1,a[0]*i),Math.min(1,a[1]*i),Math.min(1,a[2]*i),re,t*3)}}var Ce=0,we=0,Te=0,Ee=1,De=.5,Oe=0,ke=0,Ae=0;function je(e){if(Oe<=0)return 1;let t=(e-ke)*Ae;return 1+Oe*t*t}function Me(e,t,n,r){let i=1,a=je(e);for(let o=0;o<I;o++){let s=(e-n.lobeX[o])*ie[o],c=(t-(n.ch+n.lobeY[o]))*ae[o]*a,l=s*s+c*c,u=Math.sqrt(l)/r,d=u<1?1-u:0;oe[o]=d,L[o]=n.lobeL[o]>.01?Math.exp(-l/(R*R))*Math.min(1,n.lobeL[o]):0,i*=1-d*.92}return 1-i}function Ne(e,t,n,r,i,a){let o=e,s=1;if(we!==0){let t=Math.abs(we)*De,n=(e-(Ce+we*Te*.85))*we,r,i;n>0?(r=Ce+we*n*4,i=1):(r=Ce,i=Math.max(0,1+n/Ee)**1.35),o=e+(r-e)*t,s=1+(i-1)*t}Pe(o,t),s<1&&(W*=s,G[0]*=s,G[1]*=s,G[2]*=s);let c=(o-n.beamX)/i,l=(t-(n.ch+n.cy))/a*je(o),u=Math.sqrt(c*c+l*l);if(u>=1)return 0;let d=u<.45?1-.5*u/.45:.5*(1-(u-.45)/.55);return Me(o,t,n,r)*d*s}function Pe(e,t){if(W=0,G[0]=G[1]=G[2]=0,de<=.004||ue<2)return;let n=(e-ce)/B;if(n<0||n>ue-1)return;let r=Math.min(ue-2,Math.floor(n)),i=le[r]+(le[r+1]-le[r])*(n-r),a=n/(ue-1),o=Math.min(1,Math.min(a,1-a)/U),s=de*o;if(s<=.004)return;let c=1/(V*V),l=t-i,u=t-(i-H),d=t-(i+H),f=Math.exp(-l*l*c),p=Math.exp(-u*u*c)*.6,m=Math.exp(-d*d*c)*.6;G[0]=f*s,G[1]=p*s,G[2]=m*s,W=Math.min(1,Math.max(f,p,m)*s)}var K=new Float32Array(3);function Fe(){let e=0,t=0,n=0,r=0;for(let i=0;i<I;i++){let a=L[i];e+=a,t+=re[i*3]*a,n+=re[i*3+1]*a,r+=re[i*3+2]*a}for(let i=0;i<3;i++){let a=G[i]*_e;a<=0||(e+=a,t+=se[i*3]*a,n+=se[i*3+1]*a,r+=se[i*3+2]*a)}if(e<=1e-6)return!1;t/=e,n/=e,r/=e;let i=.2126*t+.7152*n+.0722*r;return K[0]=Math.min(1,Math.max(0,i+(t-i)*z)),K[1]=Math.min(1,Math.max(0,i+(n-i)*z)),K[2]=Math.min(1,Math.max(0,i+(r-i)*z)),!0}function Ie(e,t,n){J.set(e.canvas,e);let{cw:r,ch:i}=n,a=Math.min(ee,typeof window<`u`&&window.devicePixelRatio||1),o=Math.round(r*a),s=Math.round(i*a),{canvas:l,ctx:u}=e;(l.width!==o||l.height!==s)&&(l.width=o,l.height=s),u.setTransform(a,0,0,a,0,0),u.clearRect(0,0,r,i),Se(t,n.hue),xe(t,n);let d=t.layers,f=d.glowWidth*1.15*d.bloomScale,p=d.glowHeight*1.5*d.bloomScale*d.bloomHeight;for(let e=0;e<I;e++){let t=c[e];ie[e]=1/Math.max(1,Math.round(t.w*f)*n.w),ae[e]=1/Math.max(1,Math.round(t.h*p)*n.h*Math.max(.02,n.lobeL[e]))}let m=Math.max(40,Math.min(95,70*d.softness))/100,h=Math.max(1,170*t.rangeWidth*n.w*n.maskWidth),g=Math.max(1,64*t.rangeHeight*n.h+n.lift),_=Math.min(1,n.glow*1.15);Oe=Math.max(0,t.pixelDome)*2.2,ke=r/2,Ae=2/Math.max(1,r);let v=0,y=0;for(let e=0;e<I;e++)v+=n.lobeL[e],y+=n.lobeX[e]*n.lobeL[e];let b=v>1e-4?y/v:r/2,x=Math.max(0,n.dt);if(e.travelX===e.travelX&&x>0){let t=(b-e.travelX)/x;e.travelV+=(t-e.travelV)*(1-Math.exp(-x/.08))}e.travelX=b;let S=n.gather??0;if(Ce=b,we=S>.02&&!t.reducedMotion?Math.max(-1,Math.min(1,e.travelV/(r*.33)))*S:0,we!==0){let e=0;for(let t=0;t<I;t++)e+=n.lobeY[t]*n.lobeL[t];let t=n.ch+(v>1e-4?e/v:0),i=Me(b,t,n,m),a=8;if(i>.01)for(let e=4;e<r/2&&!(Me(b+e,t,n,m)+Me(b-e,t,n,m)<i);e+=4)a=e;Te=a,Ee=Math.max(24,a*3.2)}let C=Math.max(0,n.ch+n.cy-g);if(de>.004)for(let e=0;e<ue;e++)C=Math.min(C,le[e]-3*V-H);C=Math.max(0,C);let w=t.lookPlugin?.kind===`pixel`?t.lookPlugin:null;w?w.paint($e(e,u,t,n,m,h,g,_,C)):Ue(e,u,t,n,m,h,g,_,C);let{glowCanvas:T,glowCtx:D}=e;if(T&&D){let e=Math.max(1,Math.ceil(r/E)),n=Math.max(1,Math.ceil(i/E));if((T.width!==e||T.height!==n)&&(T.width=e,T.height=n),D.clearRect(0,0,e,n),t.pixelGlow>0){if(D.imageSmoothingEnabled=!0,D.imageSmoothingQuality=`high`,D.drawImage(l,0,0,e,n),w){let t=Math.max(1,Math.min(4,Math.round(w.halo??1)));if(t>1){D.globalCompositeOperation=`lighter`;for(let r=1;r<t;r++)D.drawImage(l,0,0,e,n);D.globalCompositeOperation=`source-over`}}else if(fe.size){D.save(),D.setTransform(e/r,0,0,n/i,0,0),D.globalCompositeOperation=`lighter`;for(let e=0;e<he;e++)fe.forEach((e,t)=>{D.fillStyle=pe(t),D.fill(e)});D.restore()}}}}var Le=.3;function Re(e,t,n,r,i){let a=t*n;if(e.dust.length!==a||e.dustCols!==t){e.dust=new Float32Array(a),e.dustC=new Int32Array(a),e.dustCols=t,e.dustAny=!1;return}if(!e.dustAny||r<=0)return;let o=i>0?Math.exp(-r/i):0,s=e.dust,c=!1;for(let e=0;e<a;e++)s[e]<=0||(s[e]*=o,s[e]<.02?s[e]=0:c=!0);e.dustAny=c}function ze(e,t,n,r,i){if(r<=.05||n<Le)return;let a=Math.min(1,n*r);a>e.dust[t]&&(e.dust[t]=a,e.dustC[t]=i,e.dustAny=!0)}function Be(e,t,n,r,i,a,o,s){let c=t.dust[n];if(!(c>0))return!1;let l=.22+.78*w(r+17,i+31);if(c<l)return!1;let u=Math.min(1,(c-l)*5)*.9,d=t.dustC[n];return e.fillStyle=`rgba(${d>>16&255},${d>>8&255},${d&255},${u.toFixed(3)})`,e.fillRect(a-s/2,o-s/2,s,s),!0}function Ve(e,t,n,r,i,a,o,s){let c=t.reducedMotion?0:Math.max(0,Math.min(1,t.pixelMagnet)),l=`${r}x${i}@${a.toFixed(2)}`;e.magnetKey!==l&&(e.magnetKey=l,e.mx=new Float32Array(r*i),e.my=new Float32Array(r*i),e.mvx=new Float32Array(r*i),e.mvy=new Float32Array(r*i));let u=j*Math.sqrt(Math.max(.05,t.scale))*(.55+.45*c),d=n.pointer&&c>0?n.pointer.x:NaN,f=n.pointer&&c>0?n.pointer.y:NaN;if(et.clear(),d===d){let t=Math.max(1,Math.round(ne*c)),n=[];for(let c=0;c<e.litN;c++){let l=e.litM[c];if(l<0||l>=r*i)continue;let p=o+(l%r+.5)*a,m=s+(Math.floor(l/r)+.5)*a,h=Math.hypot(d-p,f-m);h>u||(n.length<t?(n.push([h,l]),n.sort((e,t)=>e[0]-t[0])):h<n[t-1][0]&&(n[t-1]=[h,l],n.sort((e,t)=>e[0]-t[0])))}for(let e=0;e<n.length;e++){let[t,r]=n[e],i=t/u;et.set(r,(1-i*i)*(1-.35*e/Math.max(1,n.length)))}}let p=Math.min(.05,n.dt),m=p>0?Math.max(1,Math.ceil(p/(1/120))):0;return{px:d,py:f,steps:m,h:m?p/m:0}}function He(e,t,n,r,i,a,o){let{mx:s,my:c,mvx:l,mvy:u}=e,d=s[n],f=c[n],p=et.get(n)??0,m=p>0?(t.px-a)*M*p:0,h=p>0?(t.py-o)*M*p:0;if(t.steps&&(p>.001||d!==0||f!==0||l[n]!==0||u[n]!==0)){let e=.8+.4*w(r,i),a=N/e,o=P/e,g=l[n],_=u[n],v=t.h;for(let e=0;e<t.steps;e++)g+=((m-d)*a-g*o)*v,_+=((h-f)*a-_*o)*v,d+=g*v,f+=_*v;p<=.001&&Math.abs(d)+Math.abs(f)<.02&&Math.abs(g)+Math.abs(_)<.05&&(d=f=g=_=0),s[n]=d,c[n]=f,l[n]=g,u[n]=_}return[d,f]}function Ue(e,t,n,r,i,a,o,s,c){let{cw:l,ch:u}=r,d=S*Math.sqrt(Math.max(.05,n.scale))*Math.max(.3,n.pixelSize),f=Math.max(1,d-Math.max(.6,d*.22)),p=Math.ceil(l/d),m=Math.ceil(u/d),h=u-m*d,g=(l-p*d)/2,_=new Map,v=new Map;fe.clear();let y=f*.42,b=Ve(e,n,r,p,m,d,g,h);Re(e,p,m,r.dt,n.pixelDust);let x=n.pixelDust>0?r.gather??0:0,ee=f*.8;e.litN=0;let w=k(e);for(let n=m-1;n>=0;n--){let l=h+(n+.5)*d;if(l+d<c)break;for(let c=0;c<p;c++){let u=g+(c+.5)*d,m=n*p+c,[h,S]=He(e,b,m,c,n,u,l),E=u+h,D=l+S,O=1-(1-Ne(u,l,r,i,a,o)*s)*(1-W);if(O<=.004){Be(t,e,m,c,n,u,l,ee);continue}let k=Math.min(1,O**.65*1.15),te=T[(n&3)*4+(c&3)],j=k>=te*.92+.03;if(!j&&(Be(t,e,m,c,n,u,l,ee)||k<.06)||!Fe())continue;let ne=Math.max(0,k-.7)/.3,M=e=>Math.min(5,Math.floor((e+(1-e)*ne*.6)*5+te)),N=(M(K[0])*C+M(K[1]))*C+M(K[2]);if(w&&w.has(m)){if(j){let t=e=>Math.round(M(e)/5*255);A(e,E,D,f*(1+ge*W),Math.max(k,W),t(K[0])<<16|t(K[1])<<8|t(K[2]),m)}continue}let P=j?_:v,F=P.get(N);F||(F=new Path2D,P.set(N,F));let I=j?f*(1+ge*W):y;if(F.rect(E-I/2,D-I/2,I,I),j&&W>me){let e=fe.get(N);e||(e=new Path2D,fe.set(N,e)),e.rect(E-I/2,D-I/2,I,I)}if(j){let t=e=>Math.round(M(e)/5*255),n=t(K[0])<<16|t(K[1])<<8|t(K[2]);A(e,E,D,I,Math.max(k,W),n,m),ze(e,m,k,x,n)}}}let E=e=>{let t=e%C,n=Math.floor(e/C)%C,r=Math.floor(e/36),i=e=>Math.round(e/5*255);return`rgb(${i(r)},${i(n)},${i(t)})`};pe=E,t.globalAlpha=D,v.forEach((e,n)=>{t.fillStyle=E(n),t.fill(e)}),t.globalAlpha=1,_.forEach((e,n)=>{t.fillStyle=E(n),t.fill(e)})}var We=null,Ge=null,Ke=1,qe=1,Je=1,Ye=1,Xe=0,Ze={px:NaN,py:NaN,steps:0,h:0},Qe=null,q={ctx:null,config:null,cw:0,ch:0,top:0,lobes:L,rgb:K,light(e,t){return 1-(1-Ne(e,t,Ge,Ke,qe,Je)*Ye)*(1-W)},blend:Fe,hash:w,bayer:(e,t)=>T[(t&3)*4+(e&3)],grid(e,t,n,r,i){let a=We,o=Ge;Ze=Ve(a,q.config,o,e,t,n,r,i),Re(a,e,t,o.dt,q.config.pixelDust),Xe=q.config.pixelDust>0?o.gather??0:0,a.litN=0,Qe=k(a)},pull:(e,t,n,r,i)=>He(We,Ze,e,t,n,r,i),away:e=>Qe!==null&&Qe.has(e),lit(e,t,n,r,i,a){A(We,e,t,n,r,i,a),Qe&&Qe.has(a)||ze(We,a,r,Xe,i)},dust:(e,t,n,r,i,a)=>Be(q.ctx,We,e,t,n,r,i,a)};function $e(e,t,n,r,i,a,o,s,c){return We=e,Ge=r,Ke=i,qe=a,Je=o,Ye=s,q.ctx=t,q.config=n,q.cw=r.cw,q.ch=r.ch,q.top=c,e.litN=0,Qe=null,q}var et=new Map,tt=26,J=new WeakMap;function nt(e,t){let n=new Map,r=J.get(e);if(!r||!t.size)return n;for(let e=0;e<r.litN;e++)t.has(r.litM[e])&&n.set(r.litM[e],e);return n}var rt=new WeakMap;function Y(e,t){let n=e.getContext(`2d`);if(!n||!t.length)return;let r=rt.get(e);if(r||rt.set(e,r={flyers:[],running:!1}),r.flyers.push(...t),r.running)return;r.running=!0;let i=r,a=t=>{let r=e.clientWidth,o=e.clientHeight,s=Math.min(ee,typeof window<`u`&&window.devicePixelRatio||1),c=Math.round(r*s),l=Math.round(o*s);(e.width!==c||e.height!==l)&&(e.width=c,e.height=l),n.setTransform(s,0,0,s,0,0),n.clearRect(0,0,r,o);let u=i.flyers.find(e=>e.surface)?.surface??null,d=u?J.get(u):void 0,f=u?nt(u,new Set(i.flyers.filter(e=>e.arrive).map(e=>e.cell))):new Map;i.flyers=i.flyers.filter(e=>{let r=((t-e.t0)/1e3-e.delay)/e.dur,i=e.arrive?f.get(e.cell):void 0;if(e.arrive&&d&&i!==void 0&&(e.x1=d.litX[i],e.y1=d.litY[i],e.s=Math.max(1.5,d.litS[i]),e.rgb=ot(d.litC[i])),r>=1){if(!e.arrive||t>=e.hold)return!1;if(i===void 0){e.gone||=t;let r=1-(t-e.gone)/150;if(r<=0)return!1;n.fillStyle=`rgba(${e.rgb},${r.toFixed(3)})`}else e.gone=0,n.fillStyle=`rgb(${e.rgb})`;return n.fillRect(e.x1-e.s/2,e.y1-e.s/2,e.s,e.s),!0}if(r<=0)return e.arrive||(n.fillStyle=`rgb(${e.rgb})`,n.fillRect(e.x0-e.s/2,e.y0-e.s/2,e.s,e.s)),!0;let a=e=>e*e*(2.2-1.2*e),o=e.arrive?1-a(1-r):a(r),s=t=>{let n=1-t,r=n*n*e.x0+2*n*t*e.cx+t*t*e.x1,i=n*n*e.y0+2*n*t*e.cy+t*t*e.y1;if(!e.wa)return[r,i];let a=2*n*(e.cx-e.x0)+2*t*(e.x1-e.cx),o=2*n*(e.cy-e.y0)+2*t*(e.y1-e.cy),s=Math.hypot(a,o)||1,c=e.wa*Math.sin(Math.PI*t)*Math.sin(2*Math.PI*e.wf*t+e.wp);return[r-o/s*c,i+a/s*c]},[c,l]=s(o),[u,p]=s(Math.max(0,o-.07)),m=e.s*(e.arrive?.35+.65*o:1-.65*o),h=e.arrive?Math.min(1,r/.15):r>.85?(1-r)/.15:1;return n.strokeStyle=`rgba(${e.rgb},${(.35*h).toFixed(3)})`,n.lineWidth=m*.7,n.beginPath(),n.moveTo(u,p),n.lineTo(c,l),n.stroke(),n.fillStyle=`rgba(${e.rgb},${h.toFixed(3)})`,n.fillRect(c-m/2,l-m/2,m,m),!0}),i.flyers.length?requestAnimationFrame(a):(n.clearRect(0,0,r,o),i.running=!1)};requestAnimationFrame(a)}function it(e,t,n){let r=e.litN,i=new Set,a=0;for(let t=0;t<r;t++)a+=.15+e.litV[t]*e.litV[t];let o=Math.min(t,r);for(let t=0;i.size<o&&t<o*12;t++){let t=n()*a,o=0;for(;o<r-1&&(t-=.15+e.litV[o]*e.litV[o],!(t<=0));o++);i.add(o)}return[...i]}function X(){let e=Math.random()*0xffffffff>>>0||0x9e3779b9;return()=>(e^=e<<13,e^=e>>>17,e^=e<<5,(e>>>0)/4294967296)}function Z(e){return{x:e.x,y:e.y+(e.h??0)*.3}}function at(e,t,n,r){let i=Z(n),a=n.w??n.h??0;i.x+=(r()-.5)*a*.5,i.y+=(r()-.5)*(n.h??0)*.25;let o=n.y+(n.h??0)/2,s=i.x-e,c=i.y-t,l=Math.sqrt(s*s+c*c)||1;return{dist:l,ex:i.x,ey:i.y,cx:i.x-s*(.02+.4*r())+(r()-.5)*l*.22,cy:Math.max(o+4,Math.min(t,o+(t-o)*(.25+.55*r()))),wa:r()<.25?0:(r()-.5)*Math.min(18,4+l*.05)*2,wf:.6+r()*1.4,wp:r()*Math.PI*2}}var ot=e=>`${e>>16&255},${e>>8&255},${e&255}`;function st(e,t,n,r){if(r||e.litN===0)return;let i=X(),a=performance.now(),o=it(e,tt,i),s=o.map(t=>{let r=e.litX[t],o=e.litY[t],{dist:s,cx:c,cy:l,ex:u,ey:d,wa:f,wf:p,wp:m}=at(r,o,n,i);return{x0:r,y0:o,cx:c,cy:l,x1:u,y1:d,wa:f,wf:p,wp:m,s:Math.max(1.5,e.litS[t]),rgb:ot(e.litC[t]),delay:Math.min(.22,s/2400)+i()*.14,dur:.38+Math.min(.4,s/900)+i()*.26,t0:a,arrive:!1,cell:-1,surface:null,hold:0,gone:0}});if(!s.length)return;let c=a+(Math.max(...s.map(e=>e.delay+e.dur))+.05)*1e3+600;for(let t of o)te(e,e.litM[t],c);Y(t,s)}function ct(e,t,n,r,i){if(r||e.litN===0)return;let a=X(),o=performance.now(),s=[];for(let t of it(e,tt,a)){let r=e.litX[t],c=e.litY[t],{dist:l,cx:u,cy:d,ex:f,ey:p,wa:m,wf:h,wp:g}=at(r,c,n,a),_=Math.min(.08,l/4e3)+a()*.1,v=.38+Math.min(.4,l/900)+a()*.26;s.push({x0:f,y0:p,cx:u,cy:d,x1:r,y1:c,wa:m,wf:h,wp:g,s:Math.max(1.5,e.litS[t]),rgb:ot(e.litC[t]),delay:_,dur:v,t0:o,arrive:!0,cell:e.litM[t],surface:e.canvas,hold:Math.max(i,o+(_+v)*1e3),gone:0}),te(e,e.litM[t],o+(_+v)*1e3)}Y(t,s)}var lt={gather:0,offset:0,stretch:0,heldLevel:0,cornerFollow:0},ut=new WeakMap;function dt(e){let t=ut.get(e);return t||(t={level:0,bands:[0,0,0],phase:0,motion:{...lt},t:0,lastTs:0,warp:1,drift:0,fast:0,fastBands:[0,0,0]},ut.set(e,t)),t}var ft=new Set,pt=new Float32Array(c.length),mt=new Float32Array(c.length),ht=new Float32Array(c.length),gt=new Float32Array(c.length),_t=new Float32Array(c.length),vt=null,yt=0,bt=1e3/60-2,xt=22,St=500,Ct=4e3,wt=0,Tt=!1,Et=!1,Dt=0,Ot=0,kt=Math.PI*2,At=5,jt=1.7,Mt=[[80,300],[300,2e3],[2e3,6e3]];function Nt(e){return e<0?0:e>1?1:e}function Pt(e,t){let n=t/2;return((e+n)%t+t)%t-n}function Ft(e,t){let n=e/(t/2+4);return Math.max(0,1-n*n)}function It(e,t){if(e<=t)return 0;let n=(e-t)/Math.max(.001,1-t);return Nt((1-Math.exp(-3*n))/(1-Math.exp(-3)))}function Lt(e,t,n,r,i){let a=t>e?r:i,o=1-Math.exp(-n/Math.max(.001,a));return e+(t-e)*o}var Rt=2,zt=.06,Bt=.35,Vt=.03,Ht=.03,Ut=!(typeof navigator<`u`&&/AppleWebKit/.test(navigator.userAgent)&&!/Chrome\/|Chromium\/|Edg\/|OPR\//.test(navigator.userAgent)),Wt=.05,Gt=6,Kt=12,qt=.1,Jt=170,Yt=64,Xt=56;function Zt(e,t,n,r){let i=e<0?1-r:1+r,a=Math.max(.05,n*i),o=Math.exp(-((Math.abs(e)/a)**+t)),s=Math.exp(-((1/a)**t));return Math.max(0,(o-s)/(1-s))}function Qt(e,t,n,r,i){if(n<=0||t<=0)return 0;let a=t*Math.max(0,Math.min(.98,r));return e<=a?0:n*Math.min(1,(e-a)/Math.max(1,t-a))**+Math.max(.5,i)}function $t(e,t,n){return Math.max(0,Math.min(e,t/2,n/2))}function en(e,t,n,r=0){if(n<=0)return 0;let i=Math.min(e,t-e)-r;if(i>=n)return 0;if(i<=0)return n;let a=n-i;return n-Math.sqrt(Math.max(0,n*n-a*a))}function tn(e,t,n,r){let i=n/2+t.cx*t.w,a=Jt*e.rangeWidth*t.w*t.mw,o=r*.82*Math.min(1,e.scale),s=Math.min(o,(Yt*e.rangeHeight*t.h+t.lift)*e.bandPosition),c=r-e.bandOffset,l=Math.min(1,t.corner*4),u=e.bandTail*(1-l*l*(3-2*l)),d=u>.001,f=d?e.bandTailOverflow:0,p=d?-f:i-a,m=d?n+f:i+a,h=[];for(let o=0;o<=Xt;o++){let l=p+(m-p)*o/Xt,d=Math.max(-1,Math.min(1,(l-i)/Math.max(1,a))),g=(l<i?i:n-i)+f,_=Zt(d,e.bandCurve,e.bandSpread,e.bandSkew)+Qt(Math.abs(l-i),g,u,e.bandTailPosition,e.bandTailCurve),v=t.corner>0?en(l,n,$t(e.radius,n,r))*t.corner:0;h.push([l,c-s*_-v])}return h}function nn(e,t,n,r,i){for(let[a,o]of[[``,1],[`-z`,.5]]){let s=e=>(e*o).toFixed(1)+`px`,c=n.map(([e,t])=>`${s(e)} ${s(t)}`),l=`polygon(0 ${s(i)}, ${c.join(`, `)}, ${s(r)} ${s(i)})`,u=`polygon(0 0, ${s(r)} 0, ${s(r)} ${s(i)}, ${c.slice().reverse().join(`, `)}, 0 ${s(i)})`;e.style.setProperty(`--vb-clip-below${a}-${t}`,l),e.style.setProperty(`--vb-clip-above${a}-${t}`,u)}}function rn(e,t,n){let r=n;for(let e=0;e<t.length;e++)t[e][1]<r&&(r=t[e][1]);let i=Math.max(0,Math.min(.9,Math.floor((r-Gt)/n/Wt)*Wt));if(i===e.filterTop)return;e.filterTop=i;let a=1+Math.max(qt,Kt/n),o=e.filter;o.setAttribute(`x`,`-10%`),o.setAttribute(`width`,`120%`),o.setAttribute(`y`,`${(i*100).toFixed(0)}%`),o.setAttribute(`height`,`${((a-i)*100).toFixed(1)}%`)}function an(e,t,n){let{canvas:r,ctx:i,el:a,config:o}=e;if(!r||!i)return;let s=a.clientWidth,c=a.clientHeight;if(!s||!c)return;let l=Math.min(Rt,typeof window<`u`&&window.devicePixelRatio||1),u=Math.round(s*l),d=Math.round(c*l);(r.width!==u||r.height!==d)&&(r.width=u,r.height=d),i.setTransform(l,0,0,l,0,0),i.clearRect(0,0,s,c);let f=e.haloCanvas,p=e.haloCtx;f&&p&&((f.width!==u||f.height!==d)&&(f.width=u,f.height=d),p.setTransform(l,0,0,l,0,0),p.clearRect(0,0,s,c));let m=Math.min(1,.6*o.bandStrength*t.strength);if(m<.005||o.bandWidth<=0)return;let h=o.theme===`dark`,g=o.bandWidth*(1+.35*t.level),_=o.bandAberration*(.35+.65*t.level),v=(4+12*_)*o.scale,y=4*_*o.scale,b=(e,t)=>{i.beginPath(),i.moveTo(n[0][0]+e,n[0][1]+t);for(let r=1;r<n.length;r++)i.lineTo(n[r][0]+e,n[r][1]+t)},x={r:o.bandColors.above,g:o.bandColors.mid,c:o.bandColors.core,b:o.bandColors.below},ee=(h?.42:.4)*m,S=14*g,C=3.5*o.bandWidth/2,w=C*l,T=typeof i.filter==`string`,E=T?`0px`:`${C.toFixed(2)}px`;e.cssBlur!==E&&(a.style.setProperty(`--vb-band-blur-${o.id}`,E),a.style.setProperty(`--vb-band-halo-blur-${o.id}`,T?`0px`:`${(C*3).toFixed(2)}px`),e.cssBlur=E);let D=[[1,.16],[.72,.2],[.46,.26],[.22,.34]],O=[{rgb:x.r,a:1,ox:y,oy:-v},{rgb:x.g,a:.55,ox:y*.35,oy:-v*.35},{rgb:x.b,a:1,ox:-y,oy:v},{rgb:x.c,a:.9,ox:0,oy:0}];i.lineCap=`round`,i.lineJoin=`round`,i.globalCompositeOperation=`source-over`;let k=n[0][0],te=n[n.length-1][0],A=(e,t)=>{let n=i.createLinearGradient(k,0,te,0),r=o.bandTail>0?.015:.18;return n.addColorStop(0,`rgba(${e}, 0)`),n.addColorStop(r,`rgba(${e}, ${t.toFixed(3)})`),n.addColorStop(1-r,`rgba(${e}, ${t.toFixed(3)})`),n.addColorStop(1,`rgba(${e}, 0)`),n},j=!T&&p?p:i;T&&(i.filter=`blur(${(w*3).toFixed(1)}px)`),j.lineCap=`round`,j.lineJoin=`round`,j.strokeStyle=A(x.c,ee*.3),j.lineWidth=S*2.2,j.beginPath(),j.moveTo(n[0][0],n[0][1]);for(let e=1;e<n.length;e++)j.lineTo(n[e][0],n[e][1]);j.stroke(),T&&(i.filter=`blur(${w.toFixed(1)}px)`);for(let e of O)for(let[t,n]of D)i.strokeStyle=A(e.rgb,ee*e.a*n),i.lineWidth=Math.max(.6,S*t),b(e.ox,e.oy),i.stroke();T&&(i.filter=`none`),i.globalCompositeOperation=`source-over`}function on(e){return(1-Math.cos(kt*e))/2}function sn(e,t){let n=e.analyser,r=e.time,i=e.freq;n.getFloatTimeDomainData(r);let a=0;for(let e=0;e<r.length;e++)a+=r[e]*r[e];t.level=Math.sqrt(a/r.length)*At*e.config.sensitivity,n.getByteFrequencyData(i);let o=n.context.sampleRate/n.fftSize;for(let n=0;n<3;n++){let[r,a]=Mt[n],s=Math.max(0,Math.floor(r/o)),c=Math.min(i.length-1,Math.ceil(a/o)),l=0;for(let e=s;e<=c;e++)l+=i[e];let u=c>=s?l/(c-s+1)/255:0;t.bands[n]=u*jt*e.config.sensitivity}}var Q={level:0,bands:[0,0,0]};function cn(e){vt=requestAnimationFrame(cn);let t=wt?e-wt:0;if(wt=e,Tt){if(Et=!Et,Et)return;e>=Ot&&(Tt=!1,Dt=0)}else t>xt?Dt?e-Dt>St&&(Tt=!0,Et=!1,Ot=e+Ct):Dt=e:Dt=0;e-yt<bt||(yt=e,ft.forEach(t=>{var n,r;let{el:i,config:a,source:o,s}=t,u=a.paused;if(u&&t.paintedConfig===a)return;let d=u?0:s.lastTs?Math.min(.05,(e-s.lastTs)/1e3):1/60;s.lastTs=e,s.t+=d;let f=s.t;if(!u){if(t.analyser)sn(t,Q);else{let e=o.getLevel?Nt(o.getLevel()):0;Q.level=e,Q.bands[0]=e,Q.bands[1]=e*(.72+.28*Math.sin(f*9.1)),Q.bands[2]=e*(.6+.4*Math.sin(f*13.7+2))}}let p=It(Q.level,a.threshold);s.level=Lt(s.level,p,d,a.attack,a.release);for(let e=0;e<3;e++){let n=It(Q.bands[e],a.threshold*.6);s.bands[e]=Lt(s.bands[e],n,d,a.attack,a.release*1.15),t.surface&&(s.fastBands[e]=Lt(s.fastBands[e],n,d,a.attack*.6,Ht))}t.surface&&(s.fast=Lt(s.fast,p,d,a.attack*.6,Ht));let m=l*a.lobeSpacing;if(!u){let e=o.getMotion?.call(o);s.motion=e?{gather:Nt(e.gather),offset:e.offset??0,stretch:Nt(e.stretch??0),heldLevel:Nt(e.heldLevel??0),cornerFollow:Nt(e.cornerFollow??0)}:lt}let h=s.motion,g=h.gather,_=i.clientWidth,v=i.clientHeight,y=a.reducedMotion?0:h.offset*m/2,b=1-g*.6,x=1-g*.45,ee=1+g*.3*h.stretch,S=a.reducedMotion?.5:.5+.5*Math.sin(kt*f/a.breatheDuration),C=s.level+(1-s.level)*a.idle*S,w=Math.max(0,Math.min(1,(g-.25)/.75)),T=w*w*(3-2*w),E=Math.max(C,h.heldLevel*T),D=.15+.85*E,O=.5+a.reach*E,k=(.85+a.spread*E)*ee;if(a.flow!==0&&!a.reducedMotion&&(s.phase=((s.phase+a.flow*E*d)%m+m)%m,s.drift+=a.flow*E*d),t.surface){for(let e=0;e<c.length;e++){let t=c[e],n=Pt(t.x*a.lobeSpacing+s.phase,m);gt[e]=_/2+(y+n*b)*k;let r=a.bands?.6+.7*s.fastBands[t.band]:1;_t[e]=(r+(1-r)*g)*Ft(n,m)}let e=s.fast+(1-s.fast)*a.idle*S;_&&v&&t.surface.look.draw(t.surface.state,a,{cw:_,ch:v,lobeX:gt,lobeL:_t,w:k,lift:Math.max(e,h.heldLevel*T),glow:D,t:f,dt:d,drift:s.drift,gather:g}),i.style.setProperty(`--vb-level-${a.id}`,s.level.toFixed(3)),i.style.setProperty(`--vb-glow-${a.id}`,D.toFixed(3)),(n=t.onLevel)==null||n.call(t,s.level),t.paintedConfig=a;return}i.style.setProperty(`--vb-level-${a.id}`,s.level.toFixed(3)),i.style.setProperty(`--vb-cx-${a.id}`,`${y.toFixed(1)}px`),i.style.setProperty(`--vb-mw-${a.id}`,x.toFixed(3));let te=a.bend*E;i.style.setProperty(`--vb-bh-${a.id}`,`${Math.max(0,te).toFixed(1)}px`);let A=a.bend>0?Math.min(1,te/a.bend):0;i.style.setProperty(`--vb-bendA-${a.id}`,A.toFixed(3));let j={cx:y,w:k,h:O,mw:x,lift:te,strength:A,level:s.level,corner:g},ne=_/2+y*k,M=30*a.scale*k,N=$t(a.radius,_,v),P=g*h.cornerFollow;i.style.setProperty(`--vb-cy-${a.id}`,`${(-en(ne,_,N,M*1.4)*P).toFixed(1)}px`),s.warp=Lt(s.warp,g>.02?0:1,d,Bt,zt);let F=s.warp,I=t.displace!=null&&F<Vt;if(I!==t.warpOff&&(t.warpOff=I,I?i.setAttribute(`data-voice-warp`,`off`):i.removeAttribute(`data-voice-warp`)),_&&v&&(t.ctx||t.displace)){let e=tn(a,j,_,v);(t.displace&&!I||a.coreLight>0)&&nn(i,a.id,e,_,v),t.filter&&!I&&Ut&&rn(t,e,v),t.ctx&&an(t,j,e)}if(t.displace&&!I){let e=a.reducedMotion?0:a.distortion*120*a.scale*(.15+.85*E)*F;t.displace.scale.baseVal=e,t.noiseShift&&(t.noiseShift.dx.baseVal=8*a.scale*Math.sin(f*.9),t.noiseShift.dy.baseVal=4*a.scale*Math.sin(f*.6+1.3))}i.style.setProperty(`--vb-glow-${a.id}`,D.toFixed(3)),i.style.setProperty(`--vb-h-${a.id}`,O.toFixed(3)),i.style.setProperty(`--vb-w-${a.id}`,k.toFixed(3));for(let e=0;e<c.length;e++){let t=c[e],n=Pt(t.x*a.lobeSpacing+s.phase,m),r=(a.bands?.6+.7*s.bands[t.band]:1)*Ft(n,m);i.style.setProperty(`--vb-x${e}-${a.id}`,`${(n*b).toFixed(1)}px`),i.style.setProperty(`--vb-l${e}-${a.id}`,r.toFixed(3));let o=_/2+(y+n*b)*k,l=-en(o,_,N,M)*P;i.style.setProperty(`--vb-y${e}-${a.id}`,`${l.toFixed(1)}px`),pt[e]=o,mt[e]=l,ht[e]=r}let re=a.staticColors||a.reducedMotion||a.hueRange===0?0:-a.hueRange+2*a.hueRange*on(f/a.hueDuration);if(i.style.setProperty(`--vb-hue-${a.id}`,`${re.toFixed(2)}deg`),t.pixel&&_&&v){if(e-t.hueBaseReadAt>500){t.hueBaseReadAt=e;let n=getComputedStyle(i).getPropertyValue(`--voice-hue-base`).trim(),r=n?parseFloat(n):NaN;t.hueBaseOverride=Number.isFinite(r)?r:null}Ie(t.pixel,a,{cw:_,ch:v,lobeX:pt,lobeY:mt,lobeL:ht,w:k,h:O,maskWidth:x,lift:te,cy:-en(ne,_,N,M*1.4)*P,glow:D,beamX:ne,hue:(t.hueBaseOverride??a.hueBase)+re,band:a.bandStrength>0?tn(a,j,_,v):null,bandAlpha:A,bandSplit:(4+12*a.bandAberration*(.35+.65*s.level))*a.scale,level:s.level,dt:d,pointer:t.pointer,gather:g});let n=pn.get(t.el);if(n&&t.pixel.litN>0){pn.delete(t.el);let e=t.el.querySelector(`:scope > [data-voice-beam-flyers]`);e&&performance.now()-n.at<1500&&ct(t.pixel,e,n.origin,a.reducedMotion,n.at+fn)}}(r=t.onLevel)==null||r.call(t,s.level),t.paintedConfig=a}))}function ln(){vt??=(yt=0,wt=0,Dt=0,requestAnimationFrame(cn))}function un(){ft.size===0&&vt!=null&&(cancelAnimationFrame(vt),vt=null)}function dn(e){let t=ut.get(e);t&&(t.level=0,t.fast=0,t.bands=[0,0,0],t.fastBands=[0,0,0])}var fn=950,pn=new WeakMap;function mn(e,t){pn.set(e,{origin:t,at:performance.now()})}function hn(e,t){for(let n of ft){if(n.el!==e||!n.pixel)continue;let r=e.querySelector(`:scope > [data-voice-beam-flyers]`);r&&st(n.pixel,r,t,n.config.reducedMotion);return}}function gn(e,t,n,r){let i={el:e,config:t,source:n,onLevel:r,analyser:null,releaseAnalyser:null,time:null,freq:null,canvas:null,ctx:null,haloCanvas:null,haloCtx:null,displace:null,noiseShift:null,filter:null,filterTop:-1,s:dt(e),paintedConfig:null,cssBlur:null,warpOff:e.hasAttribute(`data-voice-warp`),surface:null,pixel:null,pointer:null,hueBaseOverride:null,hueBaseReadAt:0};if(t.look===`dither`||t.lookPlugin?.kind===`pixel`){let n=e.querySelector(`:scope > [data-voice-beam-surface]`),r=e.querySelector(`:scope > [data-voice-beam-pixel-glow]`);n&&(i.pixel=F(n,r)),e.style.setProperty(`--vb-pixel-glow-${t.id}`,t.pixelGlow.toFixed(3))}else if(t.lookPlugin?.kind===`surface`){let n=e.querySelector(`:scope > [data-voice-beam-surface]`),r=n?t.lookPlugin.create(n):null;r&&(i.surface={look:t.lookPlugin,state:r})}t.distortion>0&&(i.displace=e.querySelector(`:scope > svg feDisplacementMap`),i.noiseShift=e.querySelector(`:scope > svg feOffset`),i.filter=e.querySelector(`:scope > svg filter`));let a=e.querySelector(`:scope > [data-voice-beam-band]`);if(a){i.canvas=a,i.ctx=a.getContext(`2d`);let t=e.querySelector(`:scope > [data-voice-beam-band-halo]`);t&&(i.haloCanvas=t,i.haloCtx=t.getContext(`2d`))}if(i.s.lastTs=0,n.stream){let e=x(n.stream);e&&(i.analyser=e.analyser,i.releaseAnalyser=e.release,i.time=new Float32Array(e.analyser.fftSize),i.freq=new Uint8Array(e.analyser.frequencyBinCount))}let o=null;if(i.pixel&&t.pixelMagnet>0){let t=t=>{let n=e.getBoundingClientRect();i.pointer={x:t.clientX-n.left,y:t.clientY-n.top}},n=()=>{i.pointer=null};e.addEventListener(`pointermove`,t,{passive:!0}),e.addEventListener(`pointerdown`,t,{passive:!0}),e.addEventListener(`pointerleave`,n,{passive:!0}),e.addEventListener(`pointercancel`,n,{passive:!0}),o=()=>{e.removeEventListener(`pointermove`,t),e.removeEventListener(`pointerdown`,t),e.removeEventListener(`pointerleave`,n),e.removeEventListener(`pointercancel`,n)}}return ft.add(i),ln(),()=>{var e;o?.(),ft.delete(i),(e=i.releaseAnalyser)==null||e.call(i),un()}}var $={scale:1,glowSize:1,strokeOpacity:1,innerOpacity:1,bloomOpacity:1,idle:.18,reach:1.2,spread:1.05,flow:48,bend:60,bandStrength:1.55,bandWidth:2.15,bandPosition:.35,bandCurve:1.75,bandSpread:.87,bandSkew:.12,bandOffset:-27,bandTail:.59,bandTailPosition:.67,bandTailCurve:2.4,bandTailOverflow:15,bandAberration:.89,distortion:.62,distortionDetail:2.3,glowWidth:.65,glowHeight:1.25,lobeSpacing:.85,rangeWidth:.75,rangeHeight:1,softness:1.07,coreSize:1,coreLight:0,coreLightWidth:1,coreLightHeight:1,strokeScale:1,innerScale:1,innerHeight:1,bloomScale:1,bloomHeight:1,pixelSize:1},_n={default:{},pill:{scale:.45,glowSize:.95,strokeOpacity:1.2,innerOpacity:.85,reach:1.35,spread:1.1,flow:0,bend:23,bandStrength:1.55,bandWidth:1.85,bandCurve:1.95,bandSpread:.38,bandOffset:-16,bandTail:0,distortion:.45,distortionDetail:3,glowWidth:.65,glowHeight:.95,lobeSpacing:.45,rangeWidth:.8,rangeHeight:.7,softness:.88,coreSize:.25,strokeScale:1.25,innerScale:.95,bloomScale:1.05,bloomHeight:2.25},mobile:{scale:1.25,spread:.45,reach:3,flow:60,bend:70,bandWidth:2.4,bandCurve:1.55,bandSpread:.9,bandOffset:-50,bandTail:.62,bandTailPosition:.42,bandTailCurve:2.7,bandTailOverflow:22,bandStrength:1.8,distortionDetail:2,glowWidth:1.15,glowHeight:2.1,lobeSpacing:1.35,rangeWidth:1.25,rangeHeight:1.2,softness:1.1}},vn={default:{brightness:1.15},pill:{brightness:1.35,saturation:1.5},mobile:{strength:1,brightness:1.2,saturation:1.5}},yn={default:{},pill:{},mobile:{strength:1}};function bn(e=`default`,t=`dark`){return(t===`light`?yn[e]:void 0)??vn[e]}var xn={default:{bandStrength:1.7},pill:{bandStrength:2},mobile:{bandStrength:1.7}},Sn={scale:1.05,spread:.6,bandStrength:3,bandPosition:.44,glowWidth:1.2,rangeHeight:.85,softness:1.09,innerHeight:1.2,bloomHeight:.35},Cn={bend:68,bandStrength:1.3,bandWidth:2.45,bandSkew:0},wn={default:{pixelSize:.85},mobile:{scale:1,spread:.9,flow:56,bend:19,bandStrength:1.05,bandWidth:3,bandPosition:.5,bandTailPosition:.21,glowWidth:1.6,glowHeight:3,lobeSpacing:1.2,softness:.84,coreSize:.85,innerHeight:1.6,bloomHeight:.3}},Tn={default:.38};function En(e,t){return(t===`dither`?Tn[e]:void 0)??.6}var Dn={mobile:1.5};function On(e){return Dn[e]??1.1}var kn={mobile:.6};function An(e){return kn[e]??0}function jn(e,t,n,r){let i=r===`dither`,a=i?{...Sn,...Cn}:Sn,o=i?wn[t]:r.kind===`pixel`?r.types?.[t]:void 0;if(t===`mobile`&&n===`dark`)return{...e,...a,...o};let s=Mn(`mobile`,`dark`),c={...e};for(let t of Object.keys(a)){let n=a[t];c[t]=s[t]?Math.round(e[t]*(n/s[t])*1e3)/1e3:n}return{...c,...o}}function Mn(e=`default`,t=`dark`,n=`glow`){let r=Nn(e,t);return n===`dither`?jn(r,e,t,`dither`):typeof n==`object`&&n.kind===`pixel`?jn(r,e,t,n):r}function Nn(e,t){let n=_n[e],r={};return t===`light`&&(n.reach===void 0&&(r.reach=1.8),n.spread===void 0&&(r.spread=.8),n.coreLight===void 0&&(r.coreLight=1.8)),{...$,...r,...n,...t===`light`?xn[e]:void 0}}var Pn={dark:{core:`255, 255, 255`,above:`255, 70, 80`,mid:`90, 255, 150`,below:`80, 140, 255`},light:{core:`197, 139, 255`,above:`255, 122, 182`,mid:`126, 196, 255`,below:`45, 255, 171`}},Fn=1,In=16,Ln=6e4,Rn=typeof navigator<`u`&&/AppleWebKit/.test(navigator.userAgent)&&!/Chrome\/|Chromium\/|Edg\/|OPR\//.test(navigator.userAgent),zn=(()=>{if(typeof document>`u`)return!0;let e=document.createElement(`canvas`).getContext(`2d`);return!!e&&typeof e.filter==`string`})(),Bn=new Set;function Vn(e){Bn.has(e)||typeof console>`u`||(Bn.add(e),console.warn(`voice-glow: look="${e}" is not built in; drawing the glow. Built in: "glow", "dither". `+(e===`mosaic`||e===`dots`||e===`lines`?`Mosaic, dots and lines are Libraries Pro looks since 0.5.0: pass the look object (look={mosaic}).`:`Other looks plug in as objects (VoiceLook).`)))}function Hn(){let[e,t]=(0,r.useState)(()=>typeof window>`u`||window.matchMedia(`(prefers-color-scheme: dark)`).matches?`dark`:`light`);return(0,r.useEffect)(()=>{if(typeof window>`u`)return;let e=window.matchMedia(`(prefers-color-scheme: dark)`),n=e=>t(e.matches?`dark`:`light`);return e.addEventListener(`change`,n),()=>e.removeEventListener(`change`,n)},[]),e}function Un(){let[e,t]=(0,r.useState)(()=>typeof window>`u`||!window.matchMedia?!1:window.matchMedia(`(prefers-reduced-motion: reduce)`).matches);return(0,r.useEffect)(()=>{if(typeof window>`u`||!window.matchMedia)return;let e=window.matchMedia(`(prefers-reduced-motion: reduce)`),n=e=>t(e.matches);return e.addEventListener(`change`,n),()=>e.removeEventListener(`change`,n)},[]),e}function Wn(e,t){return e===`auto`?t:e}var Gn=(0,r.forwardRef)(function({children:e,type:t=`default`,look:a=`glow`,pixelSize:c,pixelGlow:l,pixelDust:d,pixelDome:f,pixelMagnet:p,pixelExitTarget:m,dotSize:h=1,dotGap:_=1,dotShape:v=`round`,lineWidth:y=1,lineGap:b=1,linePattern:x=`rows`,seeThrough:ee=!1,texture:S=.6,gravity:C=1,surfaceHeight:w=1,surfaceCurve:T=1,surfaceTail:E=0,surfaceTailPosition:D=.6,surfaceTailCurve:O=2.4,surfaceFade:k=.2,scale:te,stream:A=null,level:j=0,sensitivity:ne=3.1,threshold:M=.015,attack:N=.325,release:P=.86,idle:F,breatheDuration:I=5.2,reach:re,spread:ie,bands:ae=!0,flow:oe,motion:L=null,colorVariant:R=`colorful`,colors:z,tint:se,tintAmount:ce=1,bandColors:B,theme:le=`dark`,staticColors:ue=!1,hueRange:de,hueDuration:V,active:H=!0,paused:U=!1,borderRadius:W,brightness:G,saturation:fe,glowSize:pe,strokeOpacity:me,innerOpacity:he,bloomOpacity:ge,bend:_e,bandStrength:ve,bandWidth:ye,bandPosition:be,bandCurve:xe,bandSpread:Se,bandSkew:Ce,bandOffset:we,bandTail:Te,bandTailPosition:Ee,bandTailCurve:De,bandTailOverflow:Oe,bandAberration:ke,distortion:Ae,distortionDetail:je,glowWidth:Me,glowHeight:Ne,lobeSpacing:Pe,rangeWidth:K,rangeHeight:Fe,softness:Ie,coreSize:Le,coreLight:Re,coreLightWidth:ze,coreLightHeight:Be,strokeScale:Ve,innerScale:He,innerHeight:Ue,bloomScale:We,bloomHeight:Ge,strength:Ke,className:qe,style:Je,css:Ye,onLevel:Xe,onActivate:Ze,onDeactivate:Qe,onAnimationEnd:q,...$e},et){let tt=(0,r.useId)().replace(/:/g,`-`),J=Wn(le,Hn()),nt=z?z.join(`|`):``,rt=B?[B.core,B.above,B.mid,B.below].join(`|`):``,Y=typeof a==`object`&&a?a:null,it=Y?Y.name:a===`dither`?`dither`:`glow`;!Y&&a!==it&&Vn(String(a));let X=Mn(t,J,Y??it),Z=Math.max(.05,te??X.scale),at=pe??X.glowSize,ot=c??X.pixelSize,st=p??(Y?.kind===`pixel`?Y.magnet??.7:.7),ct=l??En(t,it),lt=d??On(t),ut=f??An(t),dt=me??X.strokeOpacity,ft=he??X.innerOpacity,pt=ge??X.bloomOpacity,mt=F??X.idle,ht=re??X.reach,gt=ie??X.spread,_t=(oe??X.flow)*Z,vt=(_e??X.bend)*Z,yt=ve??X.bandStrength,bt=(ye??X.bandWidth)*Z,xt=be??X.bandPosition,St=xe??X.bandCurve,Ct=Se??X.bandSpread,wt=Ce??X.bandSkew,Tt=(we??X.bandOffset)*Z,Et=Te??X.bandTail,Dt=Ee??X.bandTailPosition,Ot=De??X.bandTailCurve,kt=(Oe??X.bandTailOverflow)*Z,At=ke??X.bandAberration,jt=Ae??X.distortion,Mt=(je??X.distortionDetail)/Z,Nt=(Me??X.glowWidth)*Z,Pt=(Ne??X.glowHeight)*Z,Ft=(Pe??X.lobeSpacing)*Z,It=(K??X.rangeWidth)*Z,Lt=(Fe??X.rangeHeight)*Z,Rt=Ie??X.softness,zt=(Le??X.coreSize)*Z,Bt=Math.max(0,Math.min(3,Re??X.coreLight)),Vt=ze??X.coreLightWidth,Ht=Be??X.coreLightHeight,Ut=Ve??X.strokeScale,Wt=He??X.innerScale,Gt=Ue??X.innerHeight,Kt=We??X.bloomScale,qt=Ge??X.bloomHeight,Jt=Un(),Yt=(0,r.useRef)(null),[Xt,Zt]=(0,r.useState)(H),[Qt,$t]=(0,r.useState)(!1),[en,tn]=(0,r.useState)(!0),[nn,rn]=(0,r.useState)(null),[an,on]=(0,r.useState)(0);(0,r.useEffect)(()=>{if(!Rn)return;let e=Yt.current;if(!e)return;let t=()=>on(e.clientWidth*e.clientHeight);if(t(),typeof ResizeObserver>`u`)return;let n=new ResizeObserver(t);return n.observe(e),()=>n.disconnect()},[]);let sn=Y?.kind===`surface`,Q=it===`dither`||Y?.kind===`pixel`,cn=sn||Q,ln=Q?`pixel`:sn?`surface`:`glow`,un=cn||Rn&&an>Ln?0:jt;(0,r.useEffect)(()=>{if(W!=null)return;let e=Yt.current;if(!e)return;let t=()=>{let t=e.firstElementChild;if(!t)return;let n=getComputedStyle(t),r=parseFloat(n.borderTopLeftRadius);!isNaN(r)&&r>0&&rn(r)};t();let n=new MutationObserver(t);return n.observe(e,{childList:!0,subtree:!1}),()=>n.disconnect()},[W,e]),(0,r.useEffect)(()=>{H&&!Xt&&!Qt?Zt(!0):!H&&Xt&&!Qt&&$t(!0)},[H,Xt,Qt]);let fn=(0,r.useRef)(H);(0,r.useLayoutEffect)(()=>{let e=fn.current&&!H,t=!fn.current&&H;fn.current=H;let n=Yt.current;if(t&&n&&dn(n),!(e||t)||!Q||!n||!m)return;let r=n.getBoundingClientRect(),i=m.getBoundingClientRect(),a={x:i.left+i.width/2-r.left,y:i.top+i.height/2-r.top,w:i.width,h:i.height};e?hn(n,a):Jt||(mn(n,a),n.setAttribute(`data-arriving`,``),window.setTimeout(()=>n.removeAttribute(`data-arriving`),1200))},[H]),(0,r.useEffect)(()=>{let e=Yt.current;if(!e||typeof IntersectionObserver>`u`)return;let t=new IntersectionObserver(e=>{for(let t of e)tn(t.isIntersecting)},{rootMargin:`256px`});return t.observe(e),()=>t.disconnect()},[]);let pn=(0,r.useCallback)(e=>{let t=e.animationName;t.includes(`fade-out`)?(Zt(!1),$t(!1),Qe?.()):t.includes(`fade-in`)&&Ze?.(),q?.(e)},[Ze,Qe,q]),$=s[J],_n=W??nn??In,vn=bn(t,J),yn=Ke??vn.strength??$.strength??1,xn=de??$.hueRange??24,Sn=V??$.hueDuration??12,Cn=G??vn.brightness??$.brightness,wn=fe??vn.saturation??$.saturation,Tn=(0,r.useMemo)(()=>g({id:tt,borderRadius:_n,borderWidth:Fn,strokeOpacity:$.strokeOpacity*dt,innerOpacity:$.innerOpacity*ft,bloomOpacity:$.bloomOpacity*pt,innerShadow:$.innerShadow,colorVariant:R,colors:z,brightness:Cn,saturation:wn,theme:J,hueBase:$.hueBase??0,glowSize:at*Z,glowWidth:Nt,glowHeight:Pt,strokeScale:Ut,innerScale:Wt,innerHeight:Gt,bloomScale:Kt,bloomHeight:qt,coreSize:zt,coreLight:Bt,coreLightWidth:Vt,coreLightHeight:Ht,rangeWidth:It,rangeHeight:Lt,softness:Rt,distortion:un>0,scale:Z,look:ln}),[tt,_n,$,R,nt,Cn,wn,J,X,at,dt,ft,pt,Z,Nt,Pt,Ut,Wt,Gt,Kt,qt,zt,Bt,Vt,Ht,It,Lt,Rt,un>0,ln]),Dn=(0,r.useMemo)(()=>({id:tt,sensitivity:Math.max(0,ne),threshold:Math.max(0,Math.min(.95,M)),attack:Math.max(0,N),release:Math.max(0,P),idle:Math.max(0,Math.min(1,mt)),breatheDuration:Math.max(.2,I),reach:Math.max(0,ht),spread:Math.max(0,gt),bands:ae,flow:_t,lobeSpacing:Math.max(.1,Ft),bend:Math.max(0,vt),bandStrength:Math.max(0,yt),bandWidth:Math.max(0,bt),bandPosition:Math.max(0,xt),bandCurve:Math.max(.3,St),bandSpread:Math.max(.05,Ct),bandSkew:Math.max(-.9,Math.min(.9,wt)),bandOffset:Tt,bandTail:Math.max(0,Math.min(1.5,Et)),bandTailPosition:Math.max(0,Math.min(.98,Dt)),bandTailCurve:Math.max(.5,Ot),bandTailOverflow:Math.max(0,kt),bandAberration:Math.max(0,Math.min(1,At)),rangeWidth:It,rangeHeight:Lt,theme:J,tint:se&&i(se)||null,tintAmount:Math.max(0,Math.min(1,ce)),bandColors:{core:B?.core&&o(B.core)||Pn[J].core,above:B?.above&&o(B.above)||Pn[J].above,mid:B?.mid&&o(B.mid)||Pn[J].mid,below:B?.below&&o(B.below)||Pn[J].below},distortion:Math.max(0,Math.min(1,un)),coreLight:Bt,scale:Z,radius:_n,hueRange:Math.max(0,xn),hueDuration:Math.max(.5,Sn),staticColors:R===`mono`||ue,reducedMotion:Jt,paused:U,look:it,lookPlugin:Y,palette:u[R][J].map((e,t)=>{let n=z?.[t];return n&&i(n)||i(e)||[255,255,255]}),saturation:wn,hueBase:$.hueBase??0,pixelSize:Math.max(.3,ot),pixelGlow:Math.max(0,Math.min(1,ct)),pixelDust:Math.max(0,lt),pixelDome:Math.max(0,ut),pixelMagnet:Math.max(0,Math.min(1,st)),dotSize:Math.max(.1,h),dotGap:Math.max(.3,_),dotShape:v===`square`?`square`:`round`,lineWidth:Math.max(.05,y),lineGap:Math.max(.3,b),linePattern:x===`columns`||x===`grid`?x:`rows`,seeThrough:ee,texture:Math.max(0,Math.min(1,S)),gravity:Math.max(.05,C),surfaceHeight:Math.max(.1,w),surfaceCurve:Math.max(-3,Math.min(5,T)),surfaceTail:Math.max(-2,Math.min(3,E)),surfaceTailPosition:Math.max(0,Math.min(.98,D)),surfaceTailCurve:Math.max(.5,O),surfaceFade:Math.max(0,Math.min(1,k)),layers:{glowWidth:Nt,glowHeight:Pt,innerScale:Wt,innerHeight:Gt,bloomScale:Kt,bloomHeight:qt,strokeScale:Ut,softness:Rt,coreSize:zt,innerOpacity:ft,bloomOpacity:pt,strokeOpacity:dt,brightness:Cn}}),[tt,ne,M,N,P,mt,I,ht,gt,ae,_t,Ft,vt,yt,bt,xt,St,Ct,wt,Tt,Et,Dt,Ot,kt,At,It,Lt,J,se,ce,rt,un,Bt,Z,_n,xn,Sn,ue,R,Jt,U,it,Y,ot,ct,lt,ut,st,nt,wn,$,h,_,v,y,b,x,ee,S,C,w,T,E,D,O,k,Nt,Pt,Wt,Gt,Kt,qt,Ut,Rt,zt,ft,pt,dt,Cn]),kn=(0,r.useRef)(j);kn.current=j;let jn=(0,r.useRef)(Xe);jn.current=Xe;let Nn=(0,r.useRef)(L);Nn.current=L,(0,r.useEffect)(()=>{if(!(Xt||Qt)||!en)return;let e=Yt.current;return e?gn(e,Dn,{stream:A,getLevel:()=>{let e=kn.current;return typeof e==`function`?e():e},getMotion:()=>{let e=Nn.current;return typeof e==`function`?e():e}},e=>jn.current?.call(jn,e)):void 0},[Dn,A,Xt,Qt,en]);let Bn=(0,r.useCallback)(e=>{Yt.current=e,typeof et==`function`?et(e):et&&(et.current=e)},[et]),Gn={...Je??{},"--voice-strength":Math.max(0,Math.min(1,yn))};return(0,n.jsxs)(n.Fragment,{children:[(0,n.jsx)(`style`,{children:Ye?`${Tn}
${Ye.split(`{id}`).join(tt)}`:Tn}),(0,n.jsxs)(`div`,{...$e,ref:Bn,"data-voice-beam":tt,"data-voice-type":t,"data-voice-look":it,"data-voice-halfres":``,"data-active":Xt&&!Qt?``:void 0,"data-fading":Qt?``:void 0,"data-paused":Xt&&!Qt&&(!en||U)?``:void 0,"data-listening":A?``:void 0,className:qe,style:Gn,onAnimationEnd:pn,children:[e,Q&&(0,n.jsx)(`canvas`,{"data-voice-beam-pixel-glow":!0,"aria-hidden":`true`}),cn&&(0,n.jsx)(`canvas`,{"data-voice-beam-surface":!0,"aria-hidden":`true`}),Q&&(0,n.jsx)(`canvas`,{"data-voice-beam-flyers":!0,"aria-hidden":`true`}),!cn&&(0,n.jsx)(`div`,{"data-voice-beam-bloom":!0}),!cn&&un>0&&(0,n.jsxs)(n.Fragment,{children:[(0,n.jsx)(`div`,{"data-voice-beam-warp":`inner`}),(0,n.jsx)(`div`,{"data-voice-beam-warp":`bloom`})]}),!cn&&!zn&&(0,n.jsx)(`canvas`,{"data-voice-beam-band-halo":!0,"aria-hidden":`true`}),!cn&&(0,n.jsx)(`canvas`,{"data-voice-beam-band":!0,"aria-hidden":`true`}),!cn&&Bt>0&&(0,n.jsx)(`div`,{"data-voice-beam-core":!0,children:(0,n.jsx)(`div`,{})}),!cn&&un>0&&(0,n.jsx)(`svg`,{"aria-hidden":`true`,width:`0`,height:`0`,style:{position:`absolute`,pointerEvents:`none`},children:(0,n.jsxs)(`filter`,{id:`vb-distort-${tt}`,x:`-20%`,y:`-20%`,width:`140%`,height:`140%`,colorInterpolationFilters:`sRGB`,children:[(0,n.jsx)(`feTurbulence`,{type:`fractalNoise`,baseFrequency:`${(.012*Mt).toFixed(4)} ${(.05*Mt).toFixed(4)}`,numOctaves:2,seed:7,result:`noise`}),(0,n.jsx)(`feOffset`,{in:`noise`,dx:`0`,dy:`0`,result:`moved`}),(0,n.jsx)(`feColorMatrix`,{in:`moved`,type:`matrix`,values:`1 0 0 0 0  0 0 0 0 0.5  0 0 0 0 0  0 0 0 0 1`,result:`map`}),(0,n.jsx)(`feDisplacementMap`,{in:`SourceGraphic`,in2:`map`,scale:0,xChannelSelector:`R`,yChannelSelector:`G`})]})})]})]})});export{Gn as t};