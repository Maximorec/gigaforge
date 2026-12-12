/* Node unit tests for the exact shared production composition math. */
const assert=require('node:assert/strict');
const {rhythm,heroPlan,graphPlan,routeHierarchy,compositionApproach}=require('../gigaforge/desktop/qml/photonic/composition.js');
let checks=0;
for(const w of [360,430,480,620,740,960,1280,1920])for(const scale of [.8,1,1.3,1.5])for(const text of [1,1.25,1.5,2]){
  const p=heroPlan(w,scale,text),r=rhythm(w,scale);
  assert.ok(p.copy>=0&&p.coreSize<=p.core&&p.coreCenter>=p.copy+p.core/2);
  assert.ok(p.coreCenter+p.core/2<=w-p.state+1e-8);
  if(p.showState) assert.ok(p.coreCenter+p.core/2+p.gap<=w-p.state+1e-8);
  assert.ok(r.inset>r.gap&&r.gap>r.small);checks++;
}
for(const w of [240,280,360,480,720])for(const h of [200,240,310,480,720])for(const s of [.8,1,1.3])for(let n=0;n<=6;n++){
  const p=graphPlan(w,h,n,s);assert.equal(p.positions.length,n);
  for(const [x,y] of p.positions){assert.ok(x-p.nodeWidth/2>=0&&x+p.nodeWidth/2<=w&&y-p.nodeHeight/2>=0&&y+p.nodeHeight/2<=h);}
  for(let i=0;i<n;i++)for(let j=i+1;j<n;j++){const a=p.positions[i],b=p.positions[j];assert.ok(Math.abs(a[0]-b[0])>=p.nodeWidth-1e-8||Math.abs(a[1]-b[1])>=p.nodeHeight-1e-8);}
  // The actual core bounding square must not overlap any participant pill.
  for(const [x,y] of p.positions)assert.ok(Math.abs(x-w/2)>=(p.nodeWidth+p.coreSize)/2-1e-8||Math.abs(y-h/2)>=(p.nodeHeight+p.coreSize)/2-1e-8);
  checks++;
}
for(const role of ['hero','composer','graph','chat','context','sidebar','ambient'])assert.ok(routeHierarchy(role,false,false,true)<routeHierarchy(role,false,false,false));
assert.ok(routeHierarchy('graph',true,true,false)>routeHierarchy('graph',true,false,false));
let gain=1;for(let i=0;i<60;i++)gain=compositionApproach(gain,.49,1/60,true);
assert.ok(gain>.49&&gain<.52);assert.equal(compositionApproach(gain,.49,0,false),.49);
let a=compositionApproach(1,.49,1,true), b=1;for(let i=0;i<100;i++)b=compositionApproach(b,.49,.01,true);assert.ok(Math.abs(a-b)<1e-12);
console.log(`PASS ${checks} adaptive layout cases; bounded, non-overlapping nodes/core; hierarchy and frame-rate independence`);
const fs=require('node:fs'),vm=require('node:vm');
const profile=vm.createContext({});vm.runInContext(fs.readFileSync(require('node:path').join(__dirname,'../gigaforge/desktop/qml/JubileeReference.js'),'utf8').replace(/^\.pragma library\s*/,''),profile);
assert.equal(profile.sanitizeVisual({aureaComposition:'true'}).aureaComposition,false);
assert.equal(profile.sanitizeVisual({aureaComposition:true}).aureaComposition,true);
const aurea=profile.builtPresets.find(p=>p.name==='Aurea · Living Architecture');
let applied=profile.applyProfile({motion:false,left:283,right:325,semanticChoreography:true},aurea.values);
assert.equal(applied.aureaComposition,true);assert.equal(applied.motion,false);assert.equal(applied.left,283);assert.equal(applied.right,325);
assert.equal(profile.visualSnapshot(applied).aureaComposition,true);
assert.equal(profile.applyProfile(applied,profile.builtPresets.find(p=>p.name==='Noesis · Semantic Aurora').values).aureaComposition,false);
console.log('PASS profile opt-in, validation, legacy return and preserved motion/panel settings');
