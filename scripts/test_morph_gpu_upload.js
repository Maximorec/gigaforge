/* Exercise the exact generated GPU upload method against an instrumented GL stub.
   This validates texture lifetimes, not hardware rendering. */
const fs=require('fs'),vm=require('vm'),assert=require('assert');
const html=fs.readFileSync(__dirname+'/../gigaforge/desktop/qml/photonic/reference-field.html','utf8');
const start=html.indexOf(' upload(){'),end=html.indexOf(' targetBind(',start);assert(start>=0&&end>start);
const c=vm.createContext({});vm.runInContext(`let routes=[], masks=[],panelFields=[],W=1100,H=720,revision=0;const zeroForces=Array.from({length:257},()=>({amp:0,spin:0,mx:0,my:0}));const window={GFPhotonicHost:{morphRevision:()=>revision}};this.Upload=class {${html.slice(start,end)}};this.set=(rs,ms,rev)=>{routes=rs;masks=ms;revision=rev;for(const r of routes)r.forces=zeroForces;};`,c);
let calls=[],bound;const g={bindTexture(t,v){bound=v},texImage2D(){calls.push('allocate:'+bound)},texSubImage2D(){calls.push('update:'+bound)},texParameteri(){}};
const h=new c.Upload();Object.assign(h,{g,base:'base',force:'force',mask:'mask',maskCanvas:{},mc:{fillRect(){},beginPath(){},roundRect(){},stroke(){},fill(){}},tex(t){calls.push('allocate:'+t)}});
const routes=[{base:Array.from({length:257},(_,i)=>[i,0,0,1])}],masks=[];c.set(routes,masks,0);h.upload();assert(calls.includes('allocate:base')&&calls.includes('allocate:mask'));calls=[];
routes[0].base[0][0]=42;c.set(routes,masks,1);h.upload();assert.deepEqual(calls,['update:base']);calls=[];
c.set(routes,[{x:10,y:10,w:20,h:20,pad:0}],1);h.upload();assert.deepEqual(calls,['allocate:mask']);calls=[];
const ms=h.maskRef;c.set([],ms,1);h.upload();assert(calls.includes('allocate:base')&&!calls.includes('allocate:mask'));console.log('PASS: full allocation, spline-only update, mask-only update, route retirement');
