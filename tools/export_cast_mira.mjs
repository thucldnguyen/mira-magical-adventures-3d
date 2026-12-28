import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';

const STUDIO_DIR = '/Users/thucnguyen/Documents/Fun/Mira_Mino_Studio-e05-3d';
const OUT_GLB = '/Users/thucnguyen/Documents/GitHub/mira-magical-adventures-3d/assets/models/mira.glb';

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
import { HEADS, wearHead } from '/studio/heads.js';

window.exportMiraHero = async () => {
  const p = await makePerson({ design: CAST.mira, name: 'mira', clay: false, live: false, base: '/cast/' });
  p.wear('hero');
  await wearHead(p, HEADS.mira);
  p.root.updateMatrixWorld(true);

  // Remove invisible meshes (play/dungarees outfits) so the GLB is super clean and lightweight
  const toRemove = [];
  p.root.traverse((obj) => {
    if ((obj.isMesh || obj.isGroup) && !obj.visible) {
      toRemove.push(obj);
    }
  });
  for (const obj of toRemove) {
    if (obj.parent) obj.parent.remove(obj);
  }

  // Convert any MeshToonMaterial / custom material to MeshStandardMaterial preserving color, vertexColors & map
  p.root.traverse((obj) => {
    if (obj.isMesh && obj.material) {
      const m = obj.material;
      if (!m.isMeshStandardMaterial) {
        const sm = new THREE.MeshStandardMaterial({
          color: m.color ? m.color.clone() : new THREE.Color(0xffffff),
          map: m.map || null,
          vertexColors: !!m.vertexColors || !!(obj.geometry && obj.geometry.attributes && obj.geometry.attributes.color),
          roughness: 0.62,
          metalness: 0.05,
          side: m.side,
        });
        obj.material = sm;
      }
    }
  });

  // Collect bone names for verification
  const boneNames = [];
  p.root.traverse((o) => { if (o.isBone) boneNames.push(o.name); });

  const exporter = new GLTFExporter();
  const ab = await new Promise((resolve, reject) => {
    exporter.parse(
      p.root,
      (res) => resolve(res),
      (err) => reject(err),
      { binary: true, onlyVisible: true }
    );
  });

  const u8 = new Uint8Array(ab);
  let s = '';
  for (let i = 0; i < u8.length; i += 32768) {
    s += String.fromCharCode.apply(null, u8.subarray(i, i + 32768));
  }
  return { b64: btoa(s), bytes: u8.length, bones: boneNames };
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
  if (urlPath === '/__export_mira.html') {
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
page.on('console', (m) => console.log('[PAGE]', m.text()));
page.on('pageerror', (e) => console.error('[PAGEERR]', e.message));

try {
  await page.goto(`http://127.0.0.1:${port}/__export_mira.html`);
  await page.waitForFunction('window.ready');
  const result = await page.evaluate(() => window.exportMiraHero());
  const buf = Buffer.from(result.b64, 'base64');
  fs.writeFileSync(OUT_GLB, buf);
  console.log(`EXPORTED REAL RIGGED CAST MIRA: ${(buf.length / 1e6).toFixed(2)} MB, ${result.bones.length} bones`);
  console.log('Bones:', result.bones.slice(0, 20).join(', '));
} finally {
  await browser.close();
  srv.close();
}
