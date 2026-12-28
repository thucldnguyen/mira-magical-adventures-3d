// Bake the family's existing cartoon poses and CC0 motion data locally.
import fs from 'node:fs';
import path from 'node:path';
import {pathToFileURL} from 'node:url';
const root = path.resolve(process.argv[2]);
const load = file => import(pathToFileURL(path.join(root, file)));
const {measure} = await load('cast/body.js');
const {CAST} = await load('cast/cast.js');
const {performer,POSES} = await load('cast/acting.js');
const {BONES} = await load('cast/rig.js');
const {loadMoves, movesFor} = await load('cast/moves.js');
const {Bone} = await load('node_modules/three/build/three.module.js');
const design = CAST.mira, size = measure(design);
const bones = Object.fromEntries([...BONES, 'elbl','elbr','wril','wrir'].map(b=>[b,new Bone()]));
globalThis.fetch = async file => new Response(fs.readFileSync(path.join(root,'cast',file)));
await loadMoves('');
const moves = movesFor(size,bones,size.P);
// These poses use a wrist coordinate in the slot also used for a numeric
// interpolation weight. Give the free hand a bent, shoulder-relative pose.
for (const name of ['fly','hammerUp']) {
  const left = POSES[name].l;
  if (Array.isArray(left.w)) {
    delete left.w;
    left.s = [0.45,-1.25,0.42];
  }
}
const actor = performer({design,size,bones,moves});
const clips = {};
for (const [key,clip,pose] of [['idle','Idle','move'],['walk','Walking_A','move'],['run','Running_A','move'],['hover','Idle','fly'],['fly','Idle','flyFast'],['cheer','Idle','cheer'],['charge','Idle','hammerUp'],['strike','Idle','hammerHit']]) {
  const length = moves.length(clip);
  const count = Math.round(length*30);
  const frames = [];
  for(let i=0;i<=count;i++){
    actor.perform({t:i*length/count, clips:[{clip}],act:[[0,pose]],hold:'r',live:0});
    frames.push([bones.hips.position.y,...BONES.slice(1).flatMap(b=>bones[b].quaternion.toArray())]);
  }
  if (!frames.flat().every(Number.isFinite)) throw Error(key);
  clips[key] = {length,frames};
}
fs.writeFileSync('motion.json',JSON.stringify({names:BONES.slice(1),clips}));
