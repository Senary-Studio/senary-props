// Où est l'objet ? On compare la photo avec le même ciel sans l'objet. a et b : pixels RGBA de même taille.
// Renvoie { x0, y0, x1, y1 } de 0 à 1 (haut à gauche = 0, 0), ou null si rien ne change.
function measureBox(a, b, w, h) {
  // La luminosité du ciel peut changer un peu quand l'objet disparaît : on l'enlève, mesurée sur le bord de l'image.
  const shift = [0, 1, 2].map((c) => {
    const d = [];
    for (let i = 0; i < w; i += 2) for (const y of [2, h - 3]) d.push(a[(y * w + i) * 4 + c] - b[(y * w + i) * 4 + c]);
    for (let i = 0; i < h; i += 2) for (const x of [2, w - 3]) d.push(a[(i * w + x) * 4 + c] - b[(i * w + x) * 4 + c]);
    return d.sort((p, q) => p - q)[d.length >> 1];
  });
  const S = 4, cols = Math.floor(w / S), rows = Math.floor(h / S), on = new Uint8Array(cols * rows);
  for (let r = 0; r < rows; r++) for (let c = 0; c < cols; c++) {   // par carrés de 4 pixels, pour ignorer le bruit
    let n = 0;
    for (let y = r * S; y < r * S + S; y++) for (let x = c * S; x < c * S + S; x++) {
      const i = (y * w + x) * 4;
      if (Math.max(Math.abs(a[i] - b[i] - shift[0]), Math.abs(a[i + 1] - b[i + 1] - shift[1]), Math.abs(a[i + 2] - b[i + 2] - shift[2])) > 16) n++;
    }
    if (n >= 3) on[r * cols + c] = 1;
  }
  let x0 = cols, y0 = rows, x1 = -1, y1 = -1;
  for (let r = 0; r < rows; r++) for (let c = 0; c < cols; c++) if (on[r * cols + c]) {
    let near = 0;
    for (let j = Math.max(0, r - 1); j <= Math.min(rows - 1, r + 1); j++) for (let i = Math.max(0, c - 1); i <= Math.min(cols - 1, c + 1); i++) near += on[j * cols + i];
    if (near < 2) continue;   // un carré tout seul : du bruit
    x0 = Math.min(x0, c); x1 = Math.max(x1, c); y0 = Math.min(y0, r); y1 = Math.max(y1, r);
  }
  return x1 < 0 ? null : { x0: x0 / cols, y0: y0 / rows, x1: (x1 + 1) / cols, y1: (y1 + 1) / rows };
}
if (typeof module !== 'undefined') module.exports = { measureBox };
