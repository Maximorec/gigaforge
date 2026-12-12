const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const ui = path.join(__dirname, "..", "gigaforge", "desktop", "qml");
const ctx = vm.createContext({});
const source = fs.readFileSync(path.join(ui, "JubileeReference.js"), "utf8");
vm.runInContext(source.replace(/^\.pragma library\s*/, ""), ctx);
assert.ok(ctx.builtPresets.some(p => p.name.startsWith("Harmonia")));
assert.ok(ctx.studioPresets.some(p => p.name.startsWith("Harmonia")));
for (const key of ["semanticChoreography","aureaComposition","smartComposition",
    "sculptedAnatomy","materialDesign","spatialMorph","luxOptics","harmonia"]) {
    assert.ok(ctx.studioKeys.includes(key));
    assert.equal(ctx.factoryVisual()[key], true);
    assert.equal(ctx.sanitizeVisual({[key]: "true"})[key], false);
    assert.equal(ctx.sanitizeVisual({[key]: false})[key], false);
}
assert.equal(ctx.factoryVisual().temporalDesign, false);
assert.equal(ctx.factoryVisual().renderer, "auto");
const reset = ctx.applyProfile({motion:false,theme:"photon",left:283}, ctx.factoryVisual());
assert.equal(reset.motion, false);
assert.equal(reset.theme, "photon");
assert.equal(reset.left, 283);
assert.equal(reset.materialDesign, true);
assert.equal(ctx.applyProfile(reset, ctx.builtPresets.find(p => p.name.startsWith("Lux")).values).harmonia,false);
assert.equal(ctx.applyProfile(reset, ctx.builtPresets.find(p => p.name.startsWith("Forma")).values).sculptedAnatomy,false);
for (const name of ["Jubilee Living", "Jubilee Prism", "Jubilee Focus"]) {
    assert.ok(ctx.studioPresets.some(p => p.name === name));
}
const focus = ctx.studioPresets.find(p => p.name === "Jubilee Focus");
const values = ctx.applyProfile({left: 80, right: 9999, motion: false}, focus.values);
assert.equal(values.left, 180);
assert.equal(values.right, 480);
assert.equal(values.motion, false);
assert.equal(values.profile, "focus");
assert.equal(ctx.sanitizeVisual({renderer: "native"}).renderer, "auto");
const malformed = JSON.parse('{"__proto__":{"bad":true},"speed":1e999,"motion":"false"}');
const sanitized = ctx.sanitizeVisual(malformed);
assert.ok(!sanitized.bad);
assert.equal(sanitized.speed, ctx.defaults.speed);
assert.ok(sanitized.motion);
assert.match(fs.readFileSync(path.join(ui, "JubileeStudio.qml"), "utf8"),
    /JubileeReference\.applyProfile\(visualSettings, preset\.values\)/);
console.log("PASS studio profile validation, accessibility preferences and legacy presets");
