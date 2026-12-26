// node tests/mesure.mjs : un ciel, un objet dessiné dessus, du bruit et une luminosité qui change.
import { createRequire } from 'node:module';
import fs from 'node:fs';
const m = { exports: {} }; new Function('module', fs.readFileSync(new URL('../html/mesure.js', import.meta.url), 'utf8'))(m);
const { measureBox } = m.exports, W = 384; let bad = 0;
const image = (gain, move, draw) => { const d = new Uint8ClampedArray(W * W * 4);
  for (let y = 0; y < W; y++) for (let x = 0; x < W; x++) { const cloud = 40 * Math.max(0, Math.sin((x + move) / 40) * Math.cos(y / 30)), o = draw?.(x, y), n = Math.random() * 8 - 4, i = (y * W + x) * 4;
    const c = o || [110 + y / 6 + cloud, 140 + y / 6 + cloud * .8, 190 + y / 9 + cloud * .5]; for (let k = 0; k < 3; k++) d[i + k] = c[k] + gain + n; d[i + 3] = 255; } return d; };
const rect = (x0, y0, x1, y1) => (x, y) => x >= x0 && x < x1 && y >= y0 && y < y1 ? [90, 60, 30] : null;
for (const [name, x0, y0, x1, y1] of [['petit', 281, 100, 309, 124], ['fil', 100, 50, 102, 300], ['grand', 30, 40, 350, 350], ['coupé à gauche', 0, 100, 60, 200]]) for (const gain of [0, 9]) {
  const b = measureBox(image(gain, 1, rect(x0, y0, x1, y1)), image(0, 0), W, W);
  const ok = b && [b.x0 - x0 / W, b.y0 - y0 / W, b.x1 - x1 / W, b.y1 - y1 / W].every((e) => Math.abs(e) < .016);
  if (!ok) bad++; console.log(ok ? 'ok    ' : 'ECHEC ', name, gain, JSON.stringify(b));
}
const none = measureBox(image(6, 1), image(0, 0), W, W); if (none) bad++; console.log(none ? 'ECHEC ' : 'ok    ', 'ciel seul', none);
process.exit(bad ? 1 : 0);
