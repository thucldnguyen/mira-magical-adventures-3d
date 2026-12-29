import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';

const STUDIO_DIR = '/Users/thucnguyen/Documents/Fun/Mira_Mino_Studio-e05-3d';
const OUT_DIR = '/Users/thucnguyen/Documents/GitHub/mira-magical-adventures-3d/assets/models';

const require = createRequire(path.join(STUDIO_DIR, 'package.json'));
const { chromium } = require('playwright-core');

const EXPORT_HTML = `<!doctype html>
<script type="importmap">
{
  "imports": {
    "three": "/node_modules/three/build/three.module.js",
    "three/addons/": "/node_modules/three/examples/jsm/"
  }
}
</script>
<script type="module">
import * as THREE from 'three';
import { GLTFExporter } from 'three/addons/exporters/GLTFExporter.js';
import { makePerson } from '/cast/body.js';
import { CAST } from '/cast/cast.js';
import { loadMoves } from '/cast/moves.js';
import { HEADS, wearHead } from '/studio/heads.js';

await loadMoves('/cast/');

function cleanAndConvert(root) {
  root.updateMatrixWorld(true);
  const toRemove = [];
  root.traverse((obj) => {
    if ((obj.isMesh || obj.isGroup) && !obj.visible) toRemove.push(obj);
  });
  for (const obj of toRemove) {
    if (obj.parent) obj.parent.remove(obj);
  }
  root.traverse((obj) => {
    if (obj.isMesh && obj.material) {
      const m = obj.material;
      if (!m.isMeshStandardMaterial) {
        obj.material = new THREE.MeshStandardMaterial({
          color: m.color ? m.color.clone() : new THREE.Color(0xffffff),
          map: m.map || null,
          vertexColors: !!m.vertexColors || !!(obj.geometry && obj.geometry.attributes && obj.geometry.attributes.color),
          roughness: 0.62,
          metalness: 0.05,
          side: m.side,
        });
      }
    }
  });
}

async function exportGLB(root, clips) {
  const exporter = new GLTFExporter();
  const ab = await new Promise((resolve, reject) => {
    exporter.parse(root, resolve, reject, { binary: true, onlyVisible: true, animations: clips });
  });
  const u8 = new Uint8Array(ab);
  let s = '';
  for (let i = 0; i < u8.length; i += 32768) {
    s += String.fromCharCode.apply(null, u8.subarray(i, i + 32768));
  }
  return { b64: btoa(s), bytes: u8.length, clips: clips.map(c => c.name) };
}

window.exportMira = async () => {
  const p = await makePerson({ design: CAST.mira, name: 'mira', clay: false, live: false, base: '/cast/' });
  p.wear('hero');
  p.cape(false); // Strip static unskinned Three.js cloth mesh; Godot attaches a live GPU-animated flowing cape!
  await wearHead(p, HEADS.mira);
  cleanAndConvert(p.root);
  const clipNames = [
    'Idle_A', 'Idle_LookAround_Loop', 'Walking_A', 'Running_A',
    'Jump_Start', 'Jump_Idle', 'Jump_Land',
    'Spellcast_Raise', '1H_Melee_Attack_Chop', 'Cheer', 'Waving', 'Hit_A'
  ];
  const clips = clipNames.map(n => p.moves.clip(n));
  return await exportGLB(p.root, clips);
};

window.exportBunny = async (variant) => {
  // Clone CAST.bunny with distinct fur & overalls colors per rabbit!
  const design = JSON.parse(JSON.stringify(CAST.bunny));
  const useBake = (variant === 'white');
  if (variant === 'mother') {
    design.skin = '#fbf4e8';
    design.head.skin = '#fbf4e8';
    design.head.extras[0].color = '#fbf4e8';
    design.head.extras[1].color = '#fbf4e8';
    design.outfits.play[0][1].color = '#3b9b96';
    design.outfits.play[0][1].cuff = '#7cd4ce';
  } else if (variant === 'white') {
    design.outfits.play[0][1].color = '#e66c9c';
    design.outfits.play[0][1].cuff = '#f8a8c8';
  } else if (variant === 'golden') {
    design.skin = '#f2be6b';
    design.head.skin = '#f2be6b';
    design.head.extras[0].color = '#f2be6b';
    design.head.extras[1].color = '#f2be6b';
    design.outfits.play[0][1].color = '#4fa660';
  } else if (variant === 'gray') {
    design.skin = '#b8bec8';
    design.head.skin = '#b8bec8';
    design.head.extras[0].color = '#b8bec8';
    design.head.extras[1].color = '#b8bec8';
    design.outfits.play[0][1].color = '#528cc4';
    design.outfits.play[0][1].cuff = '#8cbce8';
  }

  // Load baked white bunny fast, then recolor materials by hex match!
  const p = await makePerson({ design: CAST.bunny, name: 'bunny', clay: false, live: false, base: '/cast/' });
  p.wear('play');
  cleanAndConvert(p.root);

  // Apply variant tint cleanly to fur vs overalls materials so every rabbit is instant & distinct!
  const furCol = new THREE.Color(design.skin);
  const overallCol = new THREE.Color(design.outfits.play[0][1].color);
  p.root.traverse((obj) => {
    if (obj.isMesh && obj.material && obj.material.color) {
      const c = obj.material.color;
      // Green overalls in CAST.bunny (#4fa660 -> g > r && g > b)
      if (c.g > c.r * 1.25 && c.g > c.b * 1.15) {
        obj.material = obj.material.clone();
        obj.material.color.copy(overallCol);
      } else if (c.r > 0.85 && c.g > 0.82 && c.b > 0.78 && variant !== 'white') {
        // White fur -> variant fur
        obj.material = obj.material.clone();
        obj.material.color.multiply(furCol);
      }
    }
  });

  const clipNames = ['Idle_A', 'Walking_A', 'Running_A', 'Jump_Full_Short', 'Cheer', 'Waving'];
  const clips = clipNames.map(n => p.moves.clip(n));
  return await exportGLB(p.root, clips);
};

window.ready = true;
</script>`;

const MIME = {
  '.html': 'text/html',
  '.js': 'text/javascript',
  '.mjs': 'text/javascript',
  '.json': 'application/json',
  '.bin': 'application/octet-stream',
};

const srv = http.createServer((req, res) => {
  const urlPath = decodeURIComponent(req.url.split('?')[0]);
  if (urlPath === '/__export_cast.html') {
    res.writeHead(200, { 'content-type': 'text/html' });
    return res.end(EXPORT_HTML);
  }
  const f = path.join(STUDIO_DIR, urlPath);
  if (!f.startsWith(STUDIO_DIR) || !fs.existsSync(f)) {
    res.writeHead(404);
    return res.end('Not found');
  }
  res.writeHead(200, { 'content-type': MIME[path.extname(f)] || 'application/octet-stream' });
  fs.createReadStream(f).pipe(res);
}).listen(0, '127.0.0.1');

await new Promise((r) => srv.once('listening', r));
const port = srv.address().port;

const browser = await chromium.launch({
  ...(process.env.CHROME ? { executablePath: process.env.CHROME } : { channel: 'chrome' }),
  args: ['--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'],
});
const page = await browser.newPage();
page.on('pageerror', (e) => console.error('[PAGEERR]', e.message));

try {
  await page.goto(`http://127.0.0.1:${port}/__export_cast.html`);
  await page.waitForFunction('window.ready');

  console.log('Exporting Mira (canonical head + 60-bone hero rig + 12 KayKit/Quaternius clips)...');
  const miraRes = await page.evaluate(() => window.exportMira());
  fs.writeFileSync(path.join(OUT_DIR, 'mira.glb'), Buffer.from(miraRes.b64, 'base64'));
  console.log(`  mira.glb: ${(miraRes.bytes / 1e6).toFixed(2)} MB | clips: ${miraRes.clips.join(', ')}`);

  for (const [variant, fname] of [
    ['mother', 'mother_rabbit.glb'],
    ['white', 'rabbit_white.glb'],
    ['golden', 'rabbit_golden.glb'],
    ['gray', 'rabbit_gray.glb'],
  ]) {
    console.log(`Exporting cartoon ${fname} with KayKit animations...`);
    const bRes = await page.evaluate((v) => window.exportBunny(v), variant);
    fs.writeFileSync(path.join(OUT_DIR, fname), Buffer.from(bRes.b64, 'base64'));
    console.log(`  ${fname}: ${(bRes.bytes / 1e6).toFixed(2)} MB | clips: ${bRes.clips.join(', ')}`);
  }
} finally {
  await browser.close();
  srv.close();
}
